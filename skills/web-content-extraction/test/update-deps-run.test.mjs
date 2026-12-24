// End-to-end runs of update-deps.mjs against an offline npm stand-in.
//
// The lock serializes the phase that mutates package.json / package-lock.json
// / node_modules. The registry check (`npm view`) must run without it: the
// updater is started from an async SessionStart hook and can be killed at any
// point, and a kill during a lock-holding `npm view` used to leave the lock
// behind forever.
import { spawn, spawnSync } from 'node:child_process'
import { once } from 'node:events'
import {
  chmodSync,
  copyFileSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs'
import { tmpdir } from 'node:os'
import { delimiter, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'
import { test } from 'node:test'

import {
  describeNpmFailure,
  findDependencyDamage,
  redactSecrets,
} from '../scripts/update-deps.mjs'

const updaterPath = fileURLToPath(new URL('../scripts/update-deps.mjs', import.meta.url))
const TARGETS = ['defuddle', 'jsdom', 'pdfjs-dist', 'undici']

// The npm stand-in is a POSIX shell script executed from the temp directory.
// This suite is also the updater's own test gate on user machines, so where
// that cannot work (Windows, a noexec temp mount) the tests are skipped
// instead of failing the gate.
function standInUnavailable() {
  if (process.platform === 'win32') return 'needs a POSIX shell'
  const dir = mkdtempSync(join(tmpdir(), 'wce-update-probe-'))
  try {
    const probe = join(dir, 'probe')
    writeFileSync(probe, '#!/bin/sh\nexit 0\n')
    chmodSync(probe, 0o755)
    const result = spawnSync(probe, [], { timeout: 10000 })
    return result.status === 0 ? false : 'cannot execute scripts from the temp directory'
  } catch {
    return 'cannot execute scripts from the temp directory'
  } finally {
    rmSync(dir, { recursive: true, force: true })
  }
}
const skip = standInUnavailable()

// Records "<subcommand> <locked|unlocked>" for every call, so each test can
// assert whether the lock directory existed while npm was running.
const FAKE_NPM = `#!/bin/sh
skill="$FAKE_NPM_SKILL"
if [ -d "$skill/logs/.update.lock" ]; then state=locked; else state=unlocked; fi
printf '%s %s\\n' "$1" "$state" >> "$FAKE_NPM_TRACE"
case "$1" in
  view)
    if [ -n "\${FAKE_NPM_VIEW_BLOCK:-}" ]; then exec sleep 60; fi
    if [ -n "\${FAKE_NPM_BUMP_ON_VIEW:-}" ]; then
      printf '{"version":"%s"}\\n' "$FAKE_NPM_LATEST" \\
        > "$skill/node_modules/$2/package.json"
    fi
    if [ -n "\${FAKE_NPM_MARK_ON_VIEW:-}" ]; then
      # Another run's apply phase was interrupted while this check ran.
      mkdir -p "$skill/logs"
      printf '{"pid":1,"specs":[]}' > "$skill/logs/.update-in-progress"
    fi
    printf '%s\\n' "$FAKE_NPM_LATEST"
    ;;
  install)
    if [ -n "\${FAKE_NPM_INSTALL_STDERR:-}" ]; then
      printf '%s\\n' "$FAKE_NPM_INSTALL_STDERR" >&2
    fi
    # Stopped by a signal, as when the session that started the hook ends.
    if [ -n "\${FAKE_NPM_INSTALL_SIGNAL:-}" ]; then kill -TERM $$; sleep 5; fi
    exit "\${FAKE_NPM_INSTALL_RC:-0}"
    ;;
  ci)
    # Like the real one, start by deleting what is installed. A failing run
    # stops there and leaves the package directories without their files.
    for pkg in $FAKE_NPM_TARGETS; do rm -f "$skill/node_modules/$pkg/package.json"; done
    if [ -n "\${FAKE_NPM_CI_STDERR:-}" ]; then
      printf '%s\\n' "$FAKE_NPM_CI_STDERR" >&2
    fi
    if [ "\${FAKE_NPM_CI_RC:-0}" != 0 ]; then exit "$FAKE_NPM_CI_RC"; fi
    if [ -z "\${FAKE_NPM_CI_INCOMPLETE:-}" ]; then
      for pkg in $FAKE_NPM_TARGETS; do
        mkdir -p "$skill/node_modules/$pkg"
        printf '{"version":"%s"}\\n' "\${FAKE_NPM_CI_VERSION:-1.0.0}" \\
          > "$skill/node_modules/$pkg/package.json"
      done
    fi
    ;;
  test)
    exit "\${FAKE_NPM_TEST_RC:-0}"
    ;;
esac
exit 0
`

function makeFixture(t, { installed = '1.0.0' } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'wce-update-run-'))
  t.after(() => rmSync(root, { recursive: true, force: true }))
  // Mirror ~/.claude/skills/<skill>/ so the updater's manifest lookup
  // (two levels above the skill) stays inside the fixture.
  const skill = join(root, 'claude', 'skills', 'web-content-extraction')
  const scripts = join(skill, 'scripts')
  const bin = join(root, 'bin')
  mkdirSync(scripts, { recursive: true })
  mkdirSync(bin)
  const updater = join(scripts, 'update-deps.mjs')
  copyFileSync(updaterPath, updater)
  for (const pkg of TARGETS) {
    const dir = join(skill, 'node_modules', pkg)
    mkdirSync(dir, { recursive: true })
    writeFileSync(join(dir, 'package.json'), `${JSON.stringify({ version: installed })}\n`)
  }
  writeFileSync(join(skill, 'package.json'), '{"name":"fixture"}\n')
  writeFileSync(join(skill, 'package-lock.json'), '{"lockfileVersion":3}\n')
  const npm = join(bin, 'npm')
  writeFileSync(npm, FAKE_NPM)
  chmodSync(npm, 0o755)
  const trace = join(root, 'npm.trace')
  const logs = join(skill, 'logs')
  return {
    skill,
    updater,
    trace,
    logs,
    lock: join(logs, '.update.lock'),
    stamp: join(logs, '.last-update-check'),
    marker: join(logs, '.update-in-progress'),
    env(extra = {}) {
      return {
        ...process.env,
        PATH: [bin, dirname(process.execPath), process.env.PATH].join(delimiter),
        FAKE_NPM_SKILL: skill,
        FAKE_NPM_TRACE: trace,
        FAKE_NPM_LATEST: '1.0.0',
        FAKE_NPM_TARGETS: TARGETS.join(' '),
        ...extra,
      }
    },
    installed(pkg) {
      try {
        return JSON.parse(
          readFileSync(join(skill, 'node_modules', pkg, 'package.json'), 'utf8')).version
      } catch {
        return null
      }
    },
    // What a failed `npm ci` left on the reported machine: the package
    // directories are still there, their package.json files are not.
    breakInstall() {
      for (const pkg of TARGETS) rmSync(join(skill, 'node_modules', pkg, 'package.json'))
    },
    runThrottled(extra) {
      return spawnSync(process.execPath, [updater], {
        encoding: 'utf8',
        env: this.env(extra),
        timeout: RUN_TIMEOUT_MS,
      })
    },
    traceLines() {
      return existsSync(trace)
        ? readFileSync(trace, 'utf8').split('\n').filter(Boolean)
        : []
    },
    log() {
      return readFileSync(join(logs, 'update.log'), 'utf8')
    },
  }
}

// Each run finishes in well under a second when the machine is idle. The
// timeout only guards against a hang: when it fires, the updater's SIGTERM
// handler exits 143 and the test fails, and on a user machine that failure
// rolls back a dependency update that was fine. So it stays far above what a
// heavily loaded host needs, inside the updater's 300s gate for `npm test`.
const RUN_TIMEOUT_MS = 120000

function run(fixture, extraEnv) {
  return spawnSync(process.execPath, [fixture.updater, '--force'], {
    encoding: 'utf8',
    env: fixture.env(extraEnv),
    timeout: RUN_TIMEOUT_MS,
  })
}

test('an up-to-date check never creates the lock', { skip }, (t) => {
  const fixture = makeFixture(t)
  const result = run(fixture)
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), TARGETS.map(() => 'view unlocked'))
  assert.match(fixture.log(), /done: all dependencies up-to-date/)
  assert.equal(existsSync(fixture.stamp), true)
  assert.equal(existsSync(fixture.lock), false)
})

test('SIGKILL during the registry check leaves no lock behind', { skip }, async (t) => {
  const fixture = makeFixture(t)
  // Own process group, so the blocked npm stand-in dies with the updater.
  const child = spawn(process.execPath, [fixture.updater, '--force'], {
    env: fixture.env({ FAKE_NPM_VIEW_BLOCK: '1' }),
    stdio: 'ignore',
    detached: true,
  })
  const exited = once(child, 'exit')
  const killGroup = () => {
    try { process.kill(-child.pid, 'SIGKILL') } catch { /* already gone */ }
  }
  t.after(killGroup)
  const deadline = Date.now() + RUN_TIMEOUT_MS
  while (fixture.traceLines().length === 0) {
    assert.ok(Date.now() < deadline, 'npm view was never started')
    assert.equal(child.exitCode, null, 'updater exited before npm view')
    await new Promise((resolve) => setTimeout(resolve, 20))
  }
  killGroup()
  const [code, signal] = await exited
  assert.equal(code, null)
  assert.equal(signal, 'SIGKILL')
  assert.deepEqual(fixture.traceLines(), ['view unlocked'])
  assert.equal(existsSync(fixture.lock), false)
})

test('the lock covers install and the test gate, and is released', { skip }, (t) => {
  const fixture = makeFixture(t)
  const result = run(fixture, { FAKE_NPM_LATEST: '2.0.0' })
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), [
    ...TARGETS.map(() => 'view unlocked'),
    'install locked',
    'test locked',
  ])
  assert.match(fixture.log(), /DONE updated \(tests pass\)/)
  assert.equal(existsSync(fixture.stamp), true)
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
})

test('a held lock still blocks the apply phase and is never taken over', { skip }, (t) => {
  const fixture = makeFixture(t)
  mkdirSync(fixture.lock, { recursive: true })
  writeFileSync(join(fixture.lock, 'owner'), 'foreign-owner\n')
  const result = run(fixture, { FAKE_NPM_LATEST: '2.0.0' })
  assert.equal(result.status, 0, result.stderr)
  assert.match(fixture.log(), /skip: another update run is active \(lock held\)/)
  assert.equal(fixture.traceLines().some((line) => !line.startsWith('view ')), false)
  assert.equal(readFileSync(join(fixture.lock, 'owner'), 'utf8'), 'foreign-owner\n')
  // The run that owns the lock stamps the outcome; a skipped one must not.
  assert.equal(existsSync(fixture.stamp), false)
})

test('updates applied by another run while checking are not re-applied', { skip }, (t) => {
  const fixture = makeFixture(t)
  const result = run(fixture, { FAKE_NPM_LATEST: '2.0.0', FAKE_NPM_BUMP_ON_VIEW: '1' })
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), TARGETS.map(() => 'view unlocked'))
  assert.match(fixture.log(), /done: all dependencies up-to-date/)
  assert.equal(existsSync(fixture.stamp), true)
  assert.equal(existsSync(fixture.lock), false)
})

test('an interrupted update is re-tested under the lock before checking', { skip }, (t) => {
  const fixture = makeFixture(t)
  mkdirSync(fixture.logs, { recursive: true })
  writeFileSync(fixture.marker, '{"pid":1,"specs":[]}')
  const result = run(fixture)
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), [
    'test locked',
    ...TARGETS.map(() => 'view unlocked'),
  ])
  assert.match(fixture.log(), /interrupted update accepted: tests pass/)
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
})

test('an update interrupted during the check is re-tested before stamping', { skip }, (t) => {
  const fixture = makeFixture(t)
  // No marker when the run starts; another run's apply phase leaves one
  // (installed versions already current) while `npm view` is running.
  const result = run(fixture, { FAKE_NPM_BUMP_ON_VIEW: '1', FAKE_NPM_MARK_ON_VIEW: '1' })
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), [
    ...TARGETS.map(() => 'view unlocked'),
    'test locked',
  ])
  assert.match(fixture.log(), /interrupted update accepted: tests pass/)
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
  assert.equal(existsSync(fixture.stamp), true)
})

test('an update interrupted during the check is not stamped while its lock is held', { skip }, (t) => {
  const fixture = makeFixture(t)
  mkdirSync(fixture.lock, { recursive: true })
  writeFileSync(join(fixture.lock, 'owner'), 'foreign-owner\n')
  const result = run(fixture, { FAKE_NPM_MARK_ON_VIEW: '1' })
  assert.equal(result.status, 0, result.stderr)
  assert.equal(fixture.traceLines().length, TARGETS.length)
  assert.equal(fixture.traceLines().some((line) => !line.startsWith('view ')), false)
  assert.match(fixture.log(), /skip: another update run is active \(lock held\)/)
  // The untested state belongs to the lock holder; a 24h stamp here would
  // hide the marker from every later run.
  assert.equal(existsSync(fixture.stamp), false)
  assert.equal(existsSync(fixture.marker), true)
  assert.equal(readFileSync(join(fixture.lock, 'owner'), 'utf8'), 'foreign-owner\n')
})

test('a failed test gate rolls back under the lock and releases it', { skip }, (t) => {
  const fixture = makeFixture(t)
  const result = run(fixture, { FAKE_NPM_LATEST: '2.0.0', FAKE_NPM_TEST_RC: '1' })
  assert.equal(result.status, 1, result.stderr)
  assert.deepEqual(fixture.traceLines(), [
    ...TARGETS.map(() => 'view unlocked'),
    'install locked',
    'test locked',
    'ci locked',
  ])
  assert.match(fixture.log(), /npm test FAIL after update/)
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
})

test('an interrupted update bypasses the 24h throttle on the next start', { skip }, (t) => {
  // A run that saw no marker can stamp 24h just after another run's apply
  // phase left one and was killed. The next (throttled) start must still
  // re-test it, without running the throttled registry check.
  const fixture = makeFixture(t)
  mkdirSync(fixture.logs, { recursive: true })
  const nextAllowed = String(Date.now() + 24 * 60 * 60 * 1000)
  writeFileSync(fixture.stamp, nextAllowed)
  writeFileSync(fixture.marker, '{"pid":1,"specs":[]}')
  const result = spawnSync(process.execPath, [fixture.updater], {
    encoding: 'utf8',
    env: fixture.env(),
    timeout: RUN_TIMEOUT_MS,
  })
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), ['test locked'])
  assert.match(fixture.log(), /interrupted update accepted: tests pass/)
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
  assert.equal(readFileSync(fixture.stamp, 'utf8'), nextAllowed)
})

test('a throttled start without a marker does nothing', { skip }, (t) => {
  const fixture = makeFixture(t)
  mkdirSync(fixture.logs, { recursive: true })
  writeFileSync(fixture.stamp, String(Date.now() + 24 * 60 * 60 * 1000))
  const result = spawnSync(process.execPath, [fixture.updater], {
    encoding: 'utf8',
    env: fixture.env(),
    timeout: RUN_TIMEOUT_MS,
  })
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), [])
  assert.equal(existsSync(fixture.lock), false)
})

// --- Missing or damaged dependencies -------------------------------------
//
// Reported failure: `npm install` failed, the rollback's `npm ci` failed too
// and left node_modules without its files. The run cleared its marker, and
// every later run logged "not installed, skipping" for each target, then
// "all dependencies up-to-date" and "run outcome: ok" with a 24h stamp.

const HOUR_MS = 60 * 60 * 1000

function stampDelay(fixture) {
  return Number(readFileSync(fixture.stamp, 'utf8')) - Date.now()
}

function expireBackoff(fixture) {
  const past = Date.now() - 1000
  writeFileSync(fixture.stamp, String(past))
  const marker = JSON.parse(readFileSync(fixture.marker, 'utf8'))
  writeFileSync(fixture.marker, JSON.stringify({ ...marker, retryAfter: past }))
}

test('a failed rollback is not recorded as ok and is repaired on a later run', { skip }, (t) => {
  const fixture = makeFixture(t)
  const failed = run(fixture, {
    FAKE_NPM_LATEST: '2.0.0',
    FAKE_NPM_INSTALL_RC: '1',
    FAKE_NPM_INSTALL_STDERR: 'npm error code E401\nnpm error //registry.example/:_authToken=npm_abcdefghijklmnopqrstuvwxyz0123456789',
    FAKE_NPM_CI_RC: '1',
    FAKE_NPM_CI_STDERR: 'npm error code ENOTEMPTY\nnpm error syscall rename',
  })
  assert.equal(failed.status, 1, failed.stderr)
  assert.deepEqual(fixture.traceLines(), [
    ...TARGETS.map(() => 'view unlocked'),
    'install locked',
    'ci locked',
  ])
  for (const pkg of TARGETS) assert.equal(fixture.installed(pkg), null)
  // The reason npm gave is in the log; the credential is not.
  assert.match(fixture.log(), /npm install 失敗: exit 1; stderr: npm error code E401/)
  assert.match(fixture.log(), /rollback npm ci 失敗: exit 1; stderr: npm error code ENOTEMPTY \| npm error syscall rename/)
  assert.doesNotMatch(fixture.log(), /npm_abcdefghijklmnopqrstuvwxyz0123456789/)
  assert.match(fixture.log(), /run outcome: failed/)
  // The marker survives the failed rollback and the retry is an hour away.
  assert.equal(existsSync(fixture.marker), true)
  assert.equal(existsSync(fixture.lock), false)
  assert.ok(stampDelay(fixture) > 0 && stampDelay(fixture) <= HOUR_MS)

  // Inside the backoff a new session start leaves it alone.
  const early = fixture.runThrottled()
  assert.equal(early.status, 0, early.stderr)
  assert.equal(fixture.traceLines().length, TARGETS.length + 2)

  // Once it has passed, the next start reinstalls from the lock and tests.
  expireBackoff(fixture)
  const before = fixture.log().length
  const repaired = fixture.runThrottled()
  assert.equal(repaired.status, 0, repaired.stderr)
  assert.deepEqual(fixture.traceLines().slice(TARGETS.length + 2), [
    'ci locked',
    'test locked',
    ...TARGETS.map(() => 'view unlocked'),
  ])
  const log = fixture.log().slice(before)
  assert.match(log, /repair complete: dependencies reinstalled from package-lock\.json \(tests pass\)/)
  assert.doesNotMatch(log, /not installed/)
  assert.match(log, /run outcome: ok/)
  for (const pkg of TARGETS) assert.equal(fixture.installed(pkg), '1.0.0')
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
})

test('dependencies already damaged with no marker are reinstalled under the lock', { skip }, (t) => {
  // An install the old updater broke: no marker, no backups, files gone.
  const fixture = makeFixture(t)
  fixture.breakInstall()
  const result = run(fixture)
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), [
    'ci locked',
    'test locked',
    ...TARGETS.map(() => 'view unlocked'),
  ])
  assert.match(fixture.log(), /dependencies missing or damaged: node_modules\/defuddle \(package\.json missing or unreadable\)/)
  assert.match(fixture.log(), /repair complete/)
  assert.doesNotMatch(fixture.log(), /not installed/)
  assert.match(fixture.log(), /run outcome: ok/)
  for (const pkg of TARGETS) assert.equal(fixture.installed(pkg), '1.0.0')
  assert.equal(existsSync(fixture.marker), false)
  assert.equal(existsSync(fixture.lock), false)
})

test('a repair that fails is recorded as failed and retried after the backoff', { skip }, (t) => {
  const fixture = makeFixture(t)
  fixture.breakInstall()
  const result = run(fixture, { FAKE_NPM_CI_RC: '1', FAKE_NPM_CI_STDERR: 'npm error network down' })
  assert.equal(result.status, 1, result.stderr)
  assert.deepEqual(fixture.traceLines(), ['ci locked'])
  assert.match(fixture.log(), /repair npm ci 失敗: exit 1; stderr: npm error network down/)
  assert.match(fixture.log(), /run outcome: failed/)
  assert.doesNotMatch(fixture.log(), /all dependencies up-to-date/)
  assert.ok(stampDelay(fixture) > 0 && stampDelay(fixture) <= HOUR_MS)
  assert.equal(existsSync(fixture.marker), true)
  assert.equal(existsSync(fixture.lock), false)

  const early = fixture.runThrottled()
  assert.equal(early.status, 0, early.stderr)
  assert.deepEqual(fixture.traceLines(), ['ci locked'])

  expireBackoff(fixture)
  const retried = fixture.runThrottled()
  assert.equal(retried.status, 0, retried.stderr)
  assert.deepEqual(fixture.traceLines().slice(1, 3), ['ci locked', 'test locked'])
  assert.equal(existsSync(fixture.marker), false)
})

test('a reinstall that the test suite rejects is recorded as failed', { skip }, (t) => {
  const fixture = makeFixture(t)
  fixture.breakInstall()
  const result = run(fixture, { FAKE_NPM_TEST_RC: '1' })
  assert.equal(result.status, 1, result.stderr)
  assert.deepEqual(fixture.traceLines(), ['ci locked', 'test locked'])
  assert.match(fixture.log(), /npm test FAIL after reinstall: exit 1/)
  assert.match(fixture.log(), /run outcome: failed/)
  assert.ok(stampDelay(fixture) <= HOUR_MS)
  assert.equal(existsSync(fixture.marker), true)
})

test('a reinstall that leaves packages missing is recorded as failed', { skip }, (t) => {
  const fixture = makeFixture(t)
  fixture.breakInstall()
  const result = run(fixture, { FAKE_NPM_CI_INCOMPLETE: '1' })
  assert.equal(result.status, 1, result.stderr)
  assert.match(fixture.log(), /dependencies still missing or damaged after reinstall/)
  assert.match(fixture.log(), /run outcome: failed/)
  assert.equal(existsSync(fixture.marker), true)
})

test('damaged dependencies are left to the holder of the lock', { skip }, (t) => {
  const fixture = makeFixture(t)
  fixture.breakInstall()
  mkdirSync(fixture.lock, { recursive: true })
  writeFileSync(join(fixture.lock, 'owner'), 'foreign-owner\n')
  const result = run(fixture)
  assert.equal(result.status, 0, result.stderr)
  assert.deepEqual(fixture.traceLines(), [])
  assert.match(fixture.log(), /skip: another update run is active \(lock held\)/)
  assert.equal(existsSync(fixture.stamp), false)
  assert.equal(readFileSync(join(fixture.lock, 'owner'), 'utf8'), 'foreign-owner\n')
})

test('an install stopped by a signal is left for the next start, not rolled back', { skip }, (t) => {
  // The session ended: npm and this process get the same signal. `npm ci`
  // started now would be killed while it deletes node_modules.
  const fixture = makeFixture(t)
  const stopped = run(fixture, { FAKE_NPM_LATEST: '2.0.0', FAKE_NPM_INSTALL_SIGNAL: '1' })
  assert.equal(stopped.status, 1, stopped.stderr)
  assert.deepEqual(fixture.traceLines(), [
    ...TARGETS.map(() => 'view unlocked'),
    'install locked',
  ])
  assert.match(fixture.log(), /npm install 中断: signal SIGTERM; no stderr output/)
  assert.match(fixture.log(), /run outcome: failed/)
  assert.equal(existsSync(fixture.marker), true)
  assert.equal(existsSync(join(fixture.skill, 'package.json.bak')), true)
  assert.equal(existsSync(fixture.lock), false)

  // No retry time on this marker: the next start handles it at once.
  const next = fixture.runThrottled()
  assert.equal(next.status, 0, next.stderr)
  assert.deepEqual(fixture.traceLines().slice(TARGETS.length + 1), ['test locked'])
  assert.match(fixture.log(), /interrupted update accepted: tests pass/)
  assert.equal(existsSync(fixture.marker), false)
})

test('a version that differs from the lock counts as damage; optional packages do not', (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'wce-update-damage-'))
  t.after(() => rmSync(dir, { recursive: true, force: true }))
  const install = (rel, version) => {
    mkdirSync(join(dir, rel), { recursive: true })
    writeFileSync(join(dir, rel, 'package.json'), JSON.stringify({ version }))
  }
  const packages = { '': { name: 'fixture' } }
  for (const pkg of TARGETS) {
    packages[`node_modules/${pkg}`] = { version: '1.0.0' }
    install(`node_modules/${pkg}`, '1.0.0')
  }
  packages['node_modules/jsdom/node_modules/undici'] = { version: '7.0.0' }
  install('node_modules/jsdom/node_modules/undici', '7.0.0')
  packages['node_modules/not-for-this-platform'] = { version: '1.0.0', optional: true }
  packages['node_modules/dev-only'] = { version: '1.0.0', dev: true }
  writeFileSync(join(dir, 'package-lock.json'), JSON.stringify({ lockfileVersion: 3, packages }))
  assert.deepEqual(findDependencyDamage(dir), [])

  install('node_modules/undici', '0.9.0')
  rmSync(join(dir, 'node_modules/jsdom/node_modules/undici/package.json'))
  assert.deepEqual(findDependencyDamage(dir), [
    'node_modules/undici (installed 0.9.0, lock 1.0.0)',
    'node_modules/jsdom/node_modules/undici (package.json missing or unreadable)',
  ])

  // Without a readable lock the update targets are still checked.
  rmSync(join(dir, 'package-lock.json'))
  assert.deepEqual(findDependencyDamage(dir), [])
  rmSync(join(dir, 'node_modules/defuddle'), { recursive: true })
  assert.deepEqual(findDependencyDamage(dir), [
    'node_modules/defuddle (package.json missing or unreadable)',
  ])
})

test('the installed dependencies of this skill match its lock', () => {
  // Guards the check itself: a false report here would make every run
  // reinstall. This suite is the gate after each reinstall and update.
  assert.deepEqual(findDependencyDamage(), [])
})

test('npm failures are described by status, signal and a redacted stderr excerpt', () => {
  assert.equal(
    describeNpmFailure({ status: 1, signal: null, stderr: 'npm warn old\nnpm error code E404\nnpm error 404 Not Found\n' }),
    'exit 1; stderr: npm error code E404 | npm error 404 Not Found')
  assert.equal(describeNpmFailure({ status: null, signal: 'SIGKILL', stderr: '' }),
    'signal SIGKILL; no stderr output')
  assert.equal(describeNpmFailure({ code: 'ETIMEDOUT', status: null, signal: 'SIGTERM', stderr: '' }),
    'ETIMEDOUT, signal SIGTERM; no stderr output')
  assert.equal(describeNpmFailure({ code: 'ENOENT', message: 'spawnSync npm ENOENT' }),
    'ENOENT; no stderr output')
  // Output that is not npm's own (the test runner) is used as it is.
  assert.equal(describeNpmFailure({ status: 1, stderr: '\u001b[31mboom\u001b[0m\n' }),
    'exit 1; stderr: boom')
  const long = describeNpmFailure({
    status: 1,
    stderr: Array.from({ length: 40 }, (_, i) => `npm error line ${i} ${'x'.repeat(200)}`).join('\n'),
  })
  assert.match(long, / \(\+32 more lines\)$/)
  assert.ok(long.length < 1100, String(long.length))
  assert.doesNotMatch(long, /\n/)
})

test('credentials are removed from logged npm output', () => {
  const secrets = [
    ['npm error //registry.example/:_authToken=npm_abcdefghijklmnopqrstuvwxyz0123456789', 'npm_abcdefghijklmnopqrstuvwxyz0123456789'],
    ['npm error GET https://alice:hunter2pass@registry.example/pkg', 'hunter2pass'],
    ['npm error Authorization: Bearer abc.def-ghi_jkl0123', 'abc.def-ghi_jkl0123'],
    ['npm error header Basic YWxpY2U6aHVudGVyMg==', 'YWxpY2U6aHVudGVyMg=='],
    ['npm error _auth = "c2VjcmV0OnZhbHVl"', 'c2VjcmV0OnZhbHVl'],
    ['npm error NPM_TOKEN=s3cr3t-value-1', 's3cr3t-value-1'],
    ['npm error GET https://registry.example/pkg?access_token=qwertyuiop12', 'qwertyuiop12'],
    ['npm error password: correcthorse', 'correcthorse'],
    ['npm error leaked ghp_abcdefghijklmnopqrstuvwxyz0123456789', 'ghp_abcdefghijklmnopqrstuvwxyz0123456789'],
  ]
  for (const [line, secret] of secrets) {
    const logged = describeNpmFailure({ status: 1, stderr: `${line}\n` })
    assert.equal(logged.includes(secret), false, logged)
    assert.match(logged, /\[REDACTED\]/)
  }
  assert.equal(redactSecrets('npm error code E401'), 'npm error code E401')
  assert.equal(
    redactSecrets('npm error 404 Not Found - GET https://registry.npmjs.org/@scope%2fpkg'),
    'npm error 404 Not Found - GET https://registry.npmjs.org/@scope%2fpkg')
})
