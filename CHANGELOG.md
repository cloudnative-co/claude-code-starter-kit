# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/), and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.81.7] - 2026-12-24

### Fixed
- **`web-content-extraction` の依存が壊れても、自動更新フックが「正常」と記録し続ける問題を修正**: `web-content-update` フック（`scripts/update-deps.mjs`）で `npm install` が失敗し、続くロールバックの `npm ci` も失敗すると、`node_modules` の各パッケージから `package.json` などが欠けたまま残った。フックはこのとき中断の目印（`logs/.update-in-progress`）を消し、控えも消えているため、以後の実行は 4 つの対象すべてを `not installed, skipping` と読み飛ばし、`done: all dependencies up-to-date`・`run outcome: ok` と記録して 24 時間のスロットルを設定していた。この状態は自動では直らず、URL 抽出は `ERR_MODULE_NOT_FOUND` で失敗し続けた（報告された環境では 8 日間）
  - **欠損・破損を検知して入れ直す**: 最新版チェックの前に `node_modules` を `package-lock.json` と照合する。lock が要求するパッケージ（optional / dev / peer を除く）と更新対象（`defuddle` / `jsdom` / `pdfjs-dist` / `undici`）の `package.json` が無い・読めない・版が違う場合は、lock を取得して `npm ci --ignore-scripts` で今の lockfile から入れ直し、`npm test` で確認する。この修正より前に壊れたインストールも、フックが有効なら次のチェック（最長 24 時間後。すぐに直すなら `cd ~/.claude/skills/web-content-extraction && npm run update:deps`）で復旧する
  - **復旧できなかった実行を `ok` と記録しない**: 入れ直しやその後のテストに失敗した実行は `run outcome: failed` と記録し、次の試行は 1 時間後になる。対象が入っていない状態を「最新」と数えることもやめた
  - **ロールバックの失敗後も次回に復旧する**: ロールバックや復旧の `npm ci` が失敗したときは目印を消さずに残し、1 時間後以降の起動で lockfile から入れ直す。この目印には再試行の時刻を持たせたので、失敗が続いても起動のたびに `npm ci` を繰り返すことはない
  - **npm がシグナルで止められたときは、その場でロールバックしない**: `npm install` / `npm test` がシグナルで止まった場合（セッション終了などでフックごと止められたとき）は、控えと目印を残して終了し、次回起動時に再テストする。止められている最中に `npm ci` を始めると、`node_modules` を削除している途中で止まるため
  - **npm の失敗理由をログに残す**: `logs/update.log` に、終了コード・シグナル・タイムアウトなどのエラーコードと、stderr の先頭（`npm error` の行を最大 8 行・1000 文字）を 1 行で記録する。URL に埋め込まれた認証情報、`_authToken` / `_auth` / `password` / `token` などの値、`Authorization` ヘッダー、npm・GitHub のトークンは `[REDACTED]` に置き換える。最新版チェック（`npm view`）の失敗も同じ形で残す
  - **変わらないもの**: MDM 管理下では依存を変更しない。lock による排他（最新版チェックと照合の間は保持しない、既存 lock を奪取しない）、24 時間のスロットル、`--ignore-scripts`、テスト失敗時のロールバックはこれまでどおり
  - **原因について**: 報告された環境のログでは、失敗した `npm install`（約 58 秒）と `npm ci`（約 1 秒）のどちらにも npm のエラー出力がなかった。npm はエラーで終了するとき理由を stderr に出すため、シグナルで止められた可能性があるが、当時のログには終了コードもシグナルも残っておらず確定できない。今回の変更で次からは記録される
  - **検知の限界**: 照合するのは各パッケージの `package.json` の有無と版だけで、パッケージ内のほかのファイルだけが欠けた状態は検出しない（その状態は URL 抽出時のエラーで分かる。`npm ci` で直る）。スロットル期間中は照合しない
  - **テスト**: `test/update-deps-run.test.mjs` に、報告された事故の再現（install 失敗 → ロールバック失敗 → 待機 → 復旧）、目印のない破損状態からの復旧、復旧の失敗（`npm ci` 失敗・テスト失敗・入れ直し後も欠損）、lock 保持中の動作、シグナルによる中断、照合の判定、ログの要約と秘匿を追加した（npm は偽物に差し替え、registry には接続しない）。修正前のスクリプトでは追加した動作テストが失敗する。`test/update-deps-lock.test.mjs` の 2 件は、依存が何も入っていない状態で実行が成功することを前提にしていたため、依存が入っている状態で動かすようにした

## [0.81.6] - 2026-12-24

`web-content-extraction` skill の `domutils` 脆弱性を解消（Dependabot alert #67〜#72）。

### Security
- **`domutils` を脆弱性修正版へ更新（Dependabot #67〜#72）**: 脆弱な `domutils` 3.2.2 は `defuddle` → `linkedom` → `htmlparser2` 10.1.0 経由の推移依存。`domutils` 3 系に修正版はなく、`linkedom` は最新の 0.18.15 でも `htmlparser2@^10.1.0` を要求するため、`package.json` の `overrides`（`linkedom` 配下の `htmlparser2` だけを `^11.0.0` に固定）で `htmlparser2` を 11.0.0 に上げ、lock 内の `domutils` を 4.1.2 だけにした。修正境界は 4.1.0。解消した advisory: GHSA-67qx-9g9r-35qr・GHSA-42h4-gpjh-8xhf（High）、GHSA-qx47-vpjg-465w・GHSA-f3vc-4w2g-4762・GHSA-5pwf-qwq7-cwxj・GHSA-pvqx-4ghw-x6gp（Medium）。いずれも深い入れ子や大量の要素を持つ文書で CPU・メモリ・呼び出しスタックを使い切る問題
  - **本 skill の実行経路には該当しない**: skill は `defuddle/node` に `jsdom` の DOM を渡すため、`linkedom`・`htmlparser2`・`domutils` は読み込まれない（読み込まれるモジュールを記録して確認）。`linkedom` の経路でも `htmlparser2` から使うのは `Parser` だけで、対象の関数は呼ばれない
  - **`htmlparser2` 11 の破壊的変更**: ESM のみになり、Node.js 20.19.0 以上が必要になった。`linkedom` の CJS ビルドからの `require()` は Node.js 22.12 以降の require(esm) で動き、skill の `engines`（`>=22.19.0`）を満たす環境で問題ない。12 系は HTML の解析規則も変わるため、差の小さい 11 系を選んだ。`linkedom` が `htmlparser2` 11 以降を要求する版を出したら、この `overrides` は外す（版の範囲を付けたキー `htmlparser2@^10` なら自動で外れるが、Node.js 22 に同梱される npm 10 では適用されず `npm ci` が失敗するため使わない）

### Fixed
- **`overrides` が変わったキット更新で `npm ci` が失敗しないようにした**: `web-content-update` フックが依存を更新したインストールでは lockfile の `.packages` を保持するが、`overrides` の異なる `package.json` と組み合わせると `npm ci` が `EUSAGE` で失敗する。`overrides` がキットと異なるときは、依存の追加・削除と同じく `package.json` と lockfile を組でキットの内容に戻すようにした（`lib/update.sh`）
  - **既存インストールへの取り込み範囲**: このため今回は、フックが依存を更新したことのあるインストールにも `setup.sh --update` / 自動アップデートで修正が届く。直接依存（`defuddle` / `jsdom` / `pdfjs-dist` / `undici`）は一度キット同梱の版に戻り、フックが有効なら次回の実行で最新版に上がる。以後のキット更新では、これまでどおり端末側の版を保持する
- **中断した依存更新の回復で、キット更新の修正が巻き戻らないようにした**: `web-content-update` フックの依存更新が途中で止まった端末には、更新前の `package.json.bak`・`package-lock.json.bak` と中断の目印（`logs/.update-in-progress`）が残る。この状態でキットを更新すると、次回フックの回復テストが失敗したときに古い `.bak` が復元され、`overrides` が消えて `domutils` 3.2.2 が入り直していた。キットの内容が変わる更新（`setup.sh` の再実行を含む）では、`package.json` と lockfile をキットの内容に戻し、古い控えと目印を同じ lock の中で `logs/superseded-update.<日時>.<英数字>/` に移すようにした（`lib/update.sh`・`lib/deploy.sh`）
  - `overrides` が変わらない更新（v0.81.5 の `parse5` など）でも同じ巻き戻りが起きるため、あわせて直した。このとき、テスト前に中断した依存の版は引き継がない
  - 移した控えは手動復旧用に残り、場所を更新時に表示する。キットの内容が変わらないときは、これまでどおりフックが中断前の状態に回復する
  - 処理はキット側だけで行うため、端末に古いフックが残っていても、フックが無効でも効く
- **MDM runtime bundle の期待 SHA256 ピンを更新**: `package.json` と `package-lock.json` の両方が変わったため、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待ハッシュを、package は `711c13b0…` から `9e976eb4…`、lock は `60a665b9…` から `afdf5660…` へ更新。**MDM 配布環境は新しいバンドルパス（`9e976eb4…-afdf5660…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される）

## [0.81.5] - 2026-12-23

`web-content-extraction` skill の `parse5` 脆弱性を解消（Dependabot alert #66）。

### Security
- **`parse5` を脆弱性修正版へ更新（Dependabot #66）**: `parse5` は `jsdom` 経由の推移依存。`jsdom@29.1.1` の `parse5@^8.0.1` 範囲内で 8.0.1 → 8.1.1 に上げ、`parse5` 配下の入れ子 `entities` が 8.0.0 → 9.0.0 になった（lockfile のみ更新、`package.json` は変更なし）。修正境界は 8.1.1。解消した advisory: GHSA-wp8c-jm64-5g84 / CVE-2026-133245（High — 下位サロゲートが 2 つ続く文字列を渡すと `RangeError: Invalid code point 1114112` を投げる、CWE-248）
  - **本 skill の実行経路に届く**: 取得した本文は UTF-8 として復号するため、不正なバイト列や数値文字参照（`&#xDC00;`）では発生しない。一方 `defuddle` はページ内の JSON-LD（`articleBody` / `text` / `description` など）を `JSON.parse` した値を `innerHTML` で再パースするので、`\udc00\udc00` を含む JSON-LD を置いたページで発生した。影響はそのページの抽出が失敗すること（`success: false`、終了コード 2）に限られる。例外は skill 側で捕捉しており、1 回の実行で 1 ページだけを処理するため、他のページの抽出には影響しない
  - この入力の回帰テストを `test/extract-smoke.test.mjs` に追加した（8.0.1 では失敗、8.1.1 では成功）
  - **既存インストールへの取り込み範囲**: fresh install と、`web-content-update` フックが依存を一度も更新していないインストールは、`setup.sh --update` / 自動アップデートで新しい lockfile に置き換わり、Node.js と npm がある環境では続く `npm ci` で `node_modules` も入れ直される。フックが一度でも依存を更新したインストールでは lockfile の `.packages` が runtime 所有として保持されるため、キットの更新では変わらない。その場合も、フックが有効なら `jsdom` を最新版（31.3.0 は `parse5@^8.1.1` を要求）へ更新するときに `parse5` も上がる。すぐに直す場合やフックを無効にしている場合は、`cd ~/.claude/skills/web-content-extraction && npm update parse5` で手動更新できる（`package.json` は変わらない）。結果は `npm ls parse5` で確認できる
  - **MDM runtime bundle の期待 SHA256 ピンを更新**: `package-lock.json` の更新に伴い、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待 lock ハッシュを `84aca435…` から `60a665b9…` へ更新（`package.json` は不変のため package ハッシュ `711c13b0…` は変わらない）。**MDM 配布環境は新しいバンドルパス（`711c13b0…-60a665b9…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される。v0.81.4 までの依存更新と同じ経路）

## [0.81.4] - 2026-12-15

`web-content-extraction` skill の `css-what` 脆弱性を解消（Dependabot alert #64・#65）。

### Security
- **`css-what` を脆弱性修正版へ更新（Dependabot #64・#65）**: `css-what` は `defuddle` → `linkedom` → `css-select` 経由の推移依存。`linkedom` を 0.18.12 → 0.18.15（`defuddle@0.19.1` の `linkedom@^0.18.12` 範囲内の最新）に上げ、`css-select` 5.2.2 → 7.0.0、`css-what` 6.2.2 → 8.1.0 に更新した（lockfile のみ更新、`package.json` は変更なし）。修正境界は 8.1.0。解消した advisory: GHSA-4x64-245j-54h4（Medium — `stringify()` が名前に含まれる CSS の区切り文字のエスケープを外し、信頼できないセレクタをスタイルシートに出力するアプリでルールの範囲外に影響しうる、CWE-116）、GHSA-9j36-46c5-8qff（Medium — 深くネストしたセレクタの AST を `stringify()` すると呼び出しスタックを使い切り `RangeError` になる、CWE-674）
  - **本 skill の実行経路には該当しない**: どちらの advisory も `css-what` の `stringify()` が対象だが、`css-select` は（5.2.2 / 7.0.0 とも）`parse()` だけを使い `stringify()` を呼ばない。また本 skill は `defuddle/node` に `jsdom` の DOM を渡すため、`linkedom` の経路自体を通らない（`linkedom` は `defuddle` が HTML 文字列を受け取ったときと `defuddle` の CLI だけで使われる）
  - **依存の変化**: `linkedom` 0.18.15 は CSS パーサーを `cssom` 0.5.0 から `cssomnom` 0.1.12（GoogleChromeLabs）に替え、`css-select` 7 系は `boolbase` 2.0.0・`nth-check` 3.0.1 と、入れ子の `domhandler` 6 / `domutils` 4 / `dom-serializer` 3 / `domelementtype` 3 / `entities` 9 を使う。追加・更新したパッケージはすべて `registry.npmjs.org` の tarball で、インストールスクリプトを持つものはない（`npm audit signatures` で 70 件すべての署名を確認）。`css-what` 8 系と `css-select` 7 系は ESM のみだが、`linkedom` の CJS ビルドからの `require()` は Node.js 22.12 以降の require(esm) で動き、skill の `engines`（`>=22.19.0`）を満たす環境で問題ない。`css-what` 8.1.0 の `engines` は Node.js 20.19.0 以上
  - 更新前の lockfile では `npm audit` が `css-what` を報告していたが、0 件になった。skill 自身のテスト（node `--test` 63 件）がローカル（Node.js 26.15.0）で全件通ること、`npm ci` 整合、`scripts/defuddle-file.mjs`（ローカル HTML）と `scripts/defuddle-url.mjs`（example.com）で本文を抽出できること、`linkedom` の経路（`require('linkedom')` でのセレクタ検索と、`defuddle/node` への HTML 文字列入力）が動くことを確認済み（Node.js 22.x / 24.x は CI で確認）。`linkedom` は `update-deps.mjs` の自動更新対象（defuddle / jsdom / pdfjs-dist / undici）に含まれないため、キット同梱の lockfile を手動で更新した
  - **既存インストールへの取り込み範囲**: v0.79.4 と同じ。fresh install と、`web-content-update` フックが依存を一度も更新していないインストールは、`setup.sh --update` / 自動アップデートで新しい lockfile に置き換わり、Node.js と npm がある環境では続く `npm ci` で `node_modules` も入れ直される。フックが一度でも依存を更新したインストールでは lockfile の `.packages` が runtime 所有として保持されるため、キットの更新では変わらない。その場合は `cd ~/.claude/skills/web-content-extraction && npm update linkedom` で手動更新できる（`package.json` は変わらない）。結果は `npm ls css-what` と `npm audit` で確認できる
  - **MDM runtime bundle の期待 SHA256 ピンを更新**: `package-lock.json` の更新に伴い、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待 lock ハッシュを `1a6edc4a…` から `84aca435…` へ更新（`package.json` は不変のため package ハッシュ `711c13b0…` は変わらない）。**MDM 配布環境は新しいバンドルパス（`711c13b0…-84aca435…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される。v0.75.2 / v0.78.1 / v0.78.4 / v0.79.4 と同じ経路）

## [0.81.3] - 2026-12-05

### Fixed
- **端末のない環境で質問が既定の答えに進むとき、質問の行が終わらず次の出力が同じ行に続く問題を修正**: 0.81.1 で `/dev/tty` のエラー表示は消えたが、質問文（改行なし）の後に何も出ないまま既定の答えで進むため、`  [Y]es / [N]o ? [  OK] Backed up ...` のように次の出力がつながっていた。`lib/deploy.sh`（4 か所）、`lib/merge.sh`（3 か所）、`lib/update.sh`（4 か所）、`lib/prerequisites.sh`、`setup.sh` の 13 か所で、既定の答えに進む分岐で改行を 1 つ標準エラーに出すようにした（`lib/plugin-adoption.sh` は 0.80.1 から同じ形）。端末から答えを読めた場合の動作は変わらない。`lib/plugin-adoption.sh` の端末確認は、端末のパスを変数に入れない書き方にした（動作は同じ）
  - **テスト**: `tests/unit/test-interactive-prompts.sh` の 2 件の動作テストで、端末を開けないときに標準エラーが改行で終わることを確かめるようにした。あわせて静的な検査を加えた。出荷するスクリプトで端末から答えを読む `read` は、決まった 3 つの形（1 行、6 行、否定形）のどれかと一致し、既定の答えに進む分岐で改行を出すこと。直前の質問文は標準エラーに出すこと（`>&2` だけのリダイレクト、1 行 1 文、if/else の両分岐）。`/dev/tty` を含むそれ以外の行は許可した 3 行に限ること。git の設定（色付け、`grep.column` など）や `GIT_*_PATHSPECS` に左右されないこと。複数回のレビューで見つかった抜け道（20 通り）は、修正を 1 か所ずつ壊して検査が失敗することを確認した
  - **検査の限界**: 標準入力から読む `read`（`/dev/tty` を書かないもの）、関数でくるんだ質問文、質問文が `read` から 8 行より前にある場合は対象外。決まった形から外れた書き方は、正しくても検査が失敗する（安全側）

## [0.81.2] - 2026-12-05

### Changed
- **README（日本語版・英語版）の `/verify` の説明を、0.80.0 の動作に合わせた**: 0.80.0 で `/verify` は、実行したコマンド、確認できなかった項目とその理由、残るリスクを必ず報告するようになったが、README の説明は「最終チェック（テスト、型チェック等）」「Final verification」のままだった。この報告内容を説明に加えた。ドキュメントだけの変更で、配布ファイルの動作は変わらない

## [0.81.1] - 2026-12-05

### Fixed
- **端末のない環境で `setup.sh` を `--non-interactive` なしで実行すると、質問のたびに `/dev/tty: Device not configured` が表示される問題を修正**: Claude Code の Bash ツールから `setup.sh --update` を実行した場合など、制御端末のないプロセスでは `/dev/tty` を開けない。キットの質問は `read -r x < /dev/tty 2>/dev/null` の形で端末から答えを読み、開けなければ既定の答えで進む。しかし Bash はリダイレクトを左から順に処理するため、`2>/dev/null` が効く前に `/dev/tty` を開こうとして失敗し、シェルのエラーが表示されていた。v0.81.0 を実機に適用したとき、更新の最初の「ドライランでプレビューしますか」（`lib/deploy.sh`）で表示されたことで見つかった。0.80.1 で直した `lib/plugin-adoption.sh` と同じ原因
  - **影響**: 表示だけ。どの質問も既定の答えで進んでおり、動作は変わらない
  - **修正**: `lib/deploy.sh`（4 か所）、`lib/merge.sh`（3 か所）、`lib/update.sh`（4 か所）、`lib/prerequisites.sh`、`setup.sh` の 13 か所で、`2>/dev/null` を入力のリダイレクトより前に置いた。既定の答えと終了コードは変わらない
  - **テスト**: `tests/unit/test-interactive-prompts.sh` に 3 件追加した。開けない入力を与えたときに、ディレクトリの上書き確認と CLAUDE.md の移行確認がエラーを表示せずに既定の答えで進むことを確かめる 2 件と、出荷するスクリプトの端末からの `read` がすべて `2>/dev/null` を先に置いているかを調べる静的な検査 1 件。修正を 1 か所ずつ元に戻すと、該当するテストが失敗することを確認した

## [0.81.0] - 2026-12-05

### Changed
- **`/plan` の出力を、完了条件が先・手順は後の順にした**: 0.80.0 では `agents/planner.md` の出力順だけを変え、`commands/plan.md` は変えていなかった。v0.80.0 を実機に適用して Claude Code 2.1.336 の `claude -p` で `/plan` を実行したところ、組み込みの `/plan`（plan mode）ではなくユーザーレベルの `~/.claude/commands/plan.md` が使われた。そのうえで、plan.md の Output 一覧（Requirements summary → Proposed steps → …）に沿った構成が planner への指示に書き込まれ、planner の出力は手順が先になっていた。つまり 0.80.0 の変更は `/plan` 経由では効いていなかった
  - `commands/plan.md` の Output を「planner の Output の節と順序に従い、別の構成を指示しない」に置き換えた。planner agent がない構成（`INSTALL_AGENTS` と `INSTALL_COMMANDS` は独立した設定）向けに、Done criteria（確認コマンド、または `[human-check]`）→ Non-goals and guardrails → Verification → Files or modules likely affected → Steps（順序が重要な場合だけ）→ Risks, assumptions, and open questions の順で自分で書く、というフォールバックを 1 行置いた。Steps の手順も「完了条件と確認方法を先に決め、実装手順は順序が重要な場合だけ」に揃えた。formal な pass/fail の eval が要る場合は `/eval define` を案内する。description から "step-by-step" を外した
  - README（日本語版・英語版）の `/plan` の説明と、判断記録 `docs/decisions/2026-12-ambition-bottleneck.md` の §4 を更新した
  - **テスト**: `tests/unit/test-agent-workflow-docs.sh` に、plan.md が planner の順序に従う指示とフォールバック行を持つこと、フォールバック行の順序が planner.md の Output と一致すること、"step-by-step" / "Proposed steps" が残っていないことの検査を追加した
  - **未確認**: 対話モードで `~/.claude/commands/plan.md` が組み込みの `/plan` より優先されるかは確認していない（組み込みが優先される場合は、この変更が届かないだけ）
  - **既存インストールへの影響**: `commands/plan.md` を改変していない環境では、次回の update で置き換わる。改変している環境では、非対話の update（自動アップデート、`/update-kit`）ではこのファイルは更新されない。対話の update で Append を選ぶと旧版と新版の指示が 1 つのファイルに混在するので、Diff で確認してから選ぶこと

## [0.80.1] - 2026-12-04

### Fixed
- **Claude Code 2.1.336 で `setup.sh`（新規インストールと update）がプラグインの段階で「Could not refresh installed plugins after marketplace setup」と出して終了コード 1 で終わる問題を修正**: 2.1.336 の `claude plugin list` は、インストール済みの一覧（`Installed plugins:`）の後ろに、インストールではない節を出す。組み込みプラグインがあれば `Built-in plugins:`、条件によっては `Session-only plugins (--plugin-dir / --plugin-url):`（`--plugin-dir` / `--plugin-url` 付きで起動したセッション。Orca など）、`Synced from claude.ai:`、`Skills-directory plugins (.claude/skills/*):` も出る。プラグインが 1 つもインストールされていないときは、`Installed plugins:` も「No plugins installed...」も出さず、これらの節だけを出す。このほか、一覧の前に `Note:` 行を、項目に `Read from:` 欄や複数行の `Error:`（名前を拒否されたマーケットプレイス）を出すことがある。プラグインの導入記録（provenance）に使う一覧の解析（`lib/plugin-provenance.sh` の `_plugin_provenance_list_exact_entries`）は、知らない行が 1 つでもあると一覧全体を不正とみなす作りで、どの形も想定していなかった。このため、プラグインを選んだ新規インストール（standard / full）と、プラグインを選んでいる update がここで止まっていた（minimal など、プラグインを 1 つも選んでいない場合はこの段階に入らないため影響しない）
  - **影響**: 配布ファイル、`settings.json`、`CLAUDE.md`、manifest、設定ファイルの書き込みはこの段階より前に終わるため影響しない。止まった後に行われなかった処理は、プラグインの導入・更新、Codex Plugin の設定（`run_codex_setup`）、Claude Code CLI の最終確認、新規インストール時の自動更新の動作確認、完了メッセージの表示。`/update-kit` と自動更新（`setup.sh --update --non-interactive`）も同じ処理を通る
  - **修正**: 上の 4 つの節を既知の節として読み、中身（項目、欄、単独の警告行・エラー行）は表示用としてインストール済みには数えない（導入記録の対象にしない）。インストール済みの一覧はこれらの節より前にしか置けないものとし、節の見出しは空行の直後でだけ認める。これにより、エラー文の続きの行が見出しに見えても、それ以降のインストール済み項目が隠れることはない。これらの節だけの出力はインストール 0 件として受け入れる。一覧の前の `Note:` 行、項目の `Read from:` 欄と複数行の `Error:`（2 行目以降は空白 11 個の字下げ。続きの行が項目や欄に見える場合は不正とみなす）、`•` / `>` のマーカーも受け入れる。既知でない見出し（これらの節の後ろに現れたものも含む）、同じ節の重複、これらの節の後のインストール済み一覧は一覧全体を不正とみなす。インストール済みの一覧の中の不明な欄・不正な ID も従来どおり不正とみなす（これらの節の中身は表示用なので、欄や ID の形は問わない）
  - **テスト**: `tests/unit/test-setup-refactor.sh` に、2.1.336 の各形の受け入れと拒否の検査を追加した。あわせて、新しい節を含む一覧で `install_selected_plugins` が成功することを 2 つの場面で検査する。update では既存プラグインの更新、0 件からの新規導入では導入と導入記録まで確認する。修正前の解析ではこのうち 3 件が失敗し、実機と同じ警告が出ることを確認した。節の見出しを空行の直後に限る条件を外すと、拒否の検査が失敗することも確認した
- **端末のない環境で update を実行すると、新しいプラグインの確認の途中で `/dev/tty: Device not configured` が表示される問題を修正**: Claude Code の Bash ツールから `/update-kit` を実行した場合など、制御端末のないプロセスでも `/dev/tty` はパーミッション上は読み取り可能に見える。`lib/plugin-adoption.sh` はこの読み取り可否（`-r`）だけで質問を出すかを判断していたため、質問文を出したあとで端末を開けずにシェルのエラーが表示されていた（候補は通知ファイルに残るため、表示以外の実害はなかった）。端末を実際に開けるか（サブシェルで開くので、POSIX モードのシェルでも失敗で終了しない）で判断するようにし、開けない場合は質問を出さずに通知だけを残す。質問中に端末が使えなくなった場合のエラー表示も抑えた。`tests/unit/test-plugin-adoption.sh` に、読み取り可能に見えて開けない入力（UNIX ソケット）での回帰テストを 3 件追加した（質問を出さずに通知だけを残すこと、質問中に開けなくてもエラーを表示しないこと、POSIX モードのシェルでも終了しないこと）

## [0.80.0] - 2026-12-04

Addy Osmani「Your Ambition is your Agent's Bottleneck」（2026-12-02）の考え方のうち、キットで扱える部分を取り込んだ。採否の判断と却下・保留の理由は `docs/decisions/2026-12-ambition-bottleneck.md` にある。新しい hook、`ENABLE_*` キー、settings.json の変更はない。

### Added
- **`/impossible` コマンド（スラッシュコマンド 21 → 22 個）**: エージェントが達成できなかったタスクを、プロジェクトルートの `IMPOSSIBLE.md` に記録する。各エントリは ID（`IMP-001` 形式）、Goal、Model（エージェントの自己申告）、Prompt summary、Context、Failed check、Cause（`underspecified-goal` / `missing-check` / `model-limit` / `unknown`）、Retry when、Status、Retry log を持つ。`/learn` が成功パターンを skill に昇格させるのに対し、こちらは失敗を記録する
  - サブコマンド: `add`（既定、追記）、`review`（`open` と `retried-failed` を一覧し、入力やチェックを改善すれば再挑戦できるものと、記録時とモデルが違うものを再挑戦候補として挙げる）、`resolve <ID>`（ユーザーが申告した再挑戦の結果を記録して Status を更新する）。自動で再挑戦はしない
  - 書き込みの前にユーザーに確認する。秘密情報・顧客データ・作業ディレクトリの絶対パスは書かない。`IMPOSSIBLE.md` をコミットするかはユーザーが決める
  - frontmatter に `disable-model-invocation: true` を付け、ユーザーが起動したときだけ動くようにした（Claude Code の公式ドキュメントでは skill のキーとして記載されている。commands ファイルで効くかは未確認。効かない場合も無視されるだけ）
  - hook は追加していない。キットの自動アップデートやモデル変更とは連携しない（判断の理由は判断記録の §3）
  - 配布されるのは commands を導入する profile（Standard / Full）。Minimal には配布されない
  - **既存インストールへの影響**: 次回の update で `~/.claude/commands/impossible.md` が追加される。同じ名前のファイルを自分で置いている場合は、キットの新規ファイルとして上書きされる
  - `commands/learn.md` に、失敗の記録には `/impossible` を使うよう 1 行追加した

### Changed
- **`/verify` と `verification-loop` skill の報告に根拠と未確認事項を書かせる**: 従来は `commands/verify.md` が skill を「報告形式の正」としながら、skill のテンプレートに Commands run / Skipped / Residual risk の欄がなく、2 つのファイルの報告項目が食い違っていた。報告形式を skill 側に一本化し、次のように変えた
  - 各チェックの結果に根拠（自動チェックは「コマンド → 主要な出力行」、レビューは「読んだファイルと行範囲・所見」）を付ける。`Commands run` / `Not verified (reason)` / `Residual risk` の欄を追加した。差分を一覧しただけではレビューの PASS にしない
  - 状態に `NOT RUN`（理由必須）、`N/A`（理由必須）、`SKIPPED (mode)` を追加し、全体判定を `PASS` / `FAIL` / `INCOMPLETE` の 3 値にした。モードごとに対象のチェックを定めた（quick は Build と型検査、pre-commit は Build / Types / Lint / Tests / Security、full と pre-pr は 6 項目すべて）
  - `READY for PR` は `pre-pr` だけで判定する。全体判定が PASS、ベースブランチとの差分を確認済み、作業ツリーがクリーン、検証したコミットの SHA を記載、のすべてを満たす場合に限る。従来はモードに関係なく `READY/NOT READY for PR` を出していた
  - Security と Diff の確認対象を揃えた。従来の `git diff --stat` は staged の変更を、`git diff HEAD~1 --name-only` は未追跡ファイルを見落とし、直前のコミットの変更も混ざっていた。追跡済みの変更は `git diff HEAD`、未追跡ファイルは `git ls-files --others --exclude-standard` で確認し、pre-commit では `git diff --cached`、pre-pr では `git diff <base>...HEAD` も確認する
  - UI 変更のスクリーンショットは必須にしない。テストランナーやブラウザツールが出力した場合だけリポジトリ相対パスを書き、出力がなければ Not verified に書く
  - `commands/verify.md` は skill を参照し、skill が旧版のままでも実行したコマンド・未確認項目・残るリスクを報告する指示と、skill がない構成（`INSTALL_SKILLS=false`）では全体判定を INCOMPLETE にする指示を残した
  - **既存インストールへの影響**: `commands/verify.md` と `skills/verification-loop/SKILL.md` を改変していない環境では、次回の update で置き換わる。どちらかを改変している環境では、非対話の update（自動アップデート、`/update-kit`）ではそのファイルが更新されない。片方だけが新しくなると全体判定の語彙が旧版のものになりうるので、改変している場合はもう片方との整合を Diff で確認すること
  - **テスト**: `tests/unit/test-agent-workflow-docs.sh` を追加した（この版の 4 項目をまとめて検査する。判定規則・PR の条件・報告形式などの規則行は全文一致で固定し、削除や弱化を検出する）。規則が書かれていることだけを検査しており、モデルが規則どおりに報告するかは検査していない
- **`planner` agent の出力を「完了条件が先、手順は後」の順にした**: 従来の出力は手順が 2 番目、検証が 4 番目で、完了条件の項目はなかった
  - 出力を Done criteria（各項目に確認コマンドを示す。コマンドで確認できない項目は `[human-check]`）→ Non-goals and guardrails → Verification → Files or modules likely affected → Steps（順序や依存がある場合だけ。小さなタスクでは省略）→ Risks, assumptions, and open questions の順にした。確認コマンドは示すだけで、planner が実行できる前提にはしない
  - `commands/plan.md` は変えていない。Claude Code には組み込みの `/plan`（plan mode に入る）があり、ユーザーレベルの `~/.claude/commands/plan.md` が組み込みより優先されるかを確認できなかったため（プリントモードでプロジェクトの `.claude/commands/plan.md` が優先されることは確認した）。planner は `/plan` 以外からも委譲されるので、planner の変更はどちらの場合も効く。そのため `/plan` の出力項目の一覧（`commands/plan.md`）と planner の出力順は一致していない
  - **既存インストールへの影響**: `agents/planner.md` は全 profile に配布される。改変している環境では、非対話の update では更新されない。対話の update で Append を選ぶと旧版と新版の指示が 1 つのファイルに混在するので、Diff で確認してから選ぶこと
- **`prompt-patterns` skill に「Goal-and-Check Brief」を追加**: エージェントに手順ではなく、目標（Goal）、ガードレール（Guardrails）、完了条件（Done）、確認コマンド（Check）、相談すべき条件（Escalate when）を渡すプロンプトの型。手順の順序そのものにリスクがある作業（移行、データ変更）は従来の Phase-wise Gated Plan を使う、と使い分けを書いた。skill の本文への追記なので、常時読み込まれる description / when_to_use は変わらない。`prompt-patterns/SKILL.md` を改変している環境では、非対話の update ではこの追記は反映されない

## [0.79.5] - 2026-12-04

### Fixed
- **Codex を API キーで認証するときの OpenAI キー確認（smoke test）が、特定のモデル（`gpt-4o-mini`）に依存していた問題を修正**: `_smoke_test_openai_key`（`lib/codex-setup.sh`）は、`/v1/models` の GET でキーの認証を確かめたあと、Codex が使う `/v1/responses` を呼べるか（モデル一覧は読めても Responses を呼べない制限付きキーでないか）を、`{"model":"gpt-4o-mini","input":"test"}` を POST して確認していた。Responses 側は 401 / 403 だけを失敗とみなす。OpenAI は `gpt-4o-mini-2024-07-18` を 2027-01-14 に停止する予定で、推奨後継は `gpt-6-luna`（[deprecations](https://developers.openai.com/api/docs/deprecations)）。停止後にこのリクエストが 401 / 403 で拒否されると、正しいキーでも確認に失敗する。ただし停止したモデルへのリクエストにどのステータスが返るかは公式に記載がない。一方、後継モデルに置き換えると、そのモデルを使えないプロジェクトで 403 が返り、正しいキーを失敗と判定するおそれがある。さらに、この確認のたびに課金対象の推論が 1 回実行されていた
  - **修正**: Responses への POST の本文を `{}`（モデルを指定しない空のリクエスト）にした。「401 / 403 なら Responses を呼べない、それ以外なら呼べる」という従来の判定は変えていない。モデルを指定しないので、モデルの停止やプロジェクトごとのモデル制限の影響を受けず、推論も要求しない。OpenAI は本文の検証より先にキーの権限（スコープ）を確認する。2026-12-04 に実際のキーで確かめた結果、Responses の権限を外した制限付きキー（List models は Read、Model capabilities は None）は `{}` に対して 401（`Missing scopes: api.responses.write`）を受け取り、全権限のキーと読み取り専用のキー（Read only。読み取り専用でも Responses で応答を生成できることを確認した）は 400 を受け取った。`/v1/models` の確認、キーを `curl --config -`（stdin）で渡す方式、10 秒のタイムアウトは変更していない
  - **再試行で同じキーが再利用される問題も修正**: smoke test に失敗したあと「再試行」を選ぶと、`_ensure_openai_key_for_codex` が呼ばれていた。この関数は、既存のキーが `/v1/models` を通過すればそのまま返すため、Responses だけを拒否されたキーでは再試行しても同じキーで同じ失敗を繰り返していた（「後で設定」を選べば抜けられる）。再試行では `_prompt_openai_key` を直接呼び、必ず新しいキーの入力を求めるようにした
  - **既存インストールへの影響**: 設定ファイルや保存済みのキーは変更しない。次回の `setup.sh --update`（`/update-kit`、自動アップデート、`install.sh` の再実行）で、新しい `lib/codex-setup.sh` が使われる。この確認が実行されるのは、Codex Plugin のセットアップで API キー認証を選んだときだけ
  - **回帰テスト**: `tests/unit/test-codex-setup.sh` に 9 件のテストを追加した。`curl` を差し替え、本文が `{}` でモデル名を含まないこと、`/v1/models` が 200 かつ Responses が 400 なら成功、Responses の 401 / 403 と `/v1/models` の 401 は失敗、キーが argv ではなく stdin で渡ること、キーが空なら API を呼ばずに失敗すること、再試行では新しいキーの入力を求め既存キーを再利用しないこと、再試行を断ると入力を求めずに失敗を返すこと、を確認する。修正前のコードでは 9 件中 3 件が失敗する（本文が `{}` であること、モデル名を含まないこと、再試行で新しいキーを求めること）

## [0.79.4] - 2026-12-04

`web-content-extraction` skill の `undici` 脆弱性を解消（Dependabot alert #48〜#63）。

### Security
- **`undici` を脆弱性修正版へ更新（Dependabot #48〜#63）**: 直接依存を 8.11.2 → 8.14.0（`package.json` の `^8.10.0` 範囲内の最新）、`jsdom@29.1.1` 経由の推移依存を 7.30.0 → 7.30.3（`jsdom` の `undici@^7.25.0` 範囲内の最新）に更新（lockfile のみ更新、`package.json` は変更なし）。修正境界は 8.12.2 / 7.30.1。対象のアラート 16 件（8.x 系 8 件、7.x 系 8 件）が指す advisory 8 種を解消する
  - **本 skill の実行経路に該当する 2 種**（いずれも直接依存の `undici` の `fetch` 経由。旧版では、悪意あるサイトや改ざんされたサイトを 1 回取得するだけで、取得を実行している CLI プロセスが異常終了しえた）: GHSA-qrxm-fqhp-jwvm（High — TLS 1.2 のサーバーが接続確立後に再ネゴシエーションして、ホスト名が一致しない別の証明書を提示すると、undici のエラー処理内の assert が捕捉されない例外になりプロセスが終了する DoS。本 skill は `scripts/defuddle-url.mjs` で任意の公開 URL へ HTTPS 接続し、advisory の回避策である TLS 1.3 固定も設定していない）、GHSA-xjj6-f33q-929c（High — `Content-Encoding` を 6 個以上並べた応答で `fetch()` 内部に未処理のエラーが発生し、呼び出し側が reject を捕捉していてもプロセスが終了する DoS。本 skill は `redirect: 'manual'` で `fetch` を呼ぶため、応答の展開処理を必ず通る）
  - **本 skill の実行経路に該当しない 6 種**: GHSA-2m5v-pch6-74hx（High — `Agent` の `tls` オプションに渡した `checkServerIdentity` などの関数が捨てられ、独自の TLS 検証が迂回される。本 skill は `Agent` に `connect.lookup`（SSRF 対策の DNS 検査）だけを渡し、`tls` オプションは使っていない。advisory も `connect` 経由のオプションは影響を受けないとしている）、GHSA-4w7w-5xrc-9h26（High — redirect と cache interceptor の併用によるキャッシュ汚染と利用者間の漏えい）、GHSA-55wc-3pg8-jfw6（Medium — decompress interceptor の未処理例外による DoS）、GHSA-f72v-6w45-q472（Medium — Subresource Integrity のアルゴリズム名の大文字を無視することによる integrity 検証の迂回）、GHSA-4qv8-2p9j-2685（Medium — EventSource パーサーのメモリ無制限による DoS）、GHSA-9fm3-97px-rjf6（Medium — WebSocket クライアントの PONG 送信が無制限にたまることによる DoS）。本 skill は interceptor・SRI（`integrity`）・EventSource・WebSocket を使っておらず、`jsdom` はサブリソース取得とスクリプト実行を有効にせずに使っているため、`jsdom` 経由の `undici` もこれらの経路を通らない
  - **挙動の変更**: 8.12.0〜8.14.0 のリリースノートに破壊的変更（BREAKING）の記載はない。本 skill の取得結果に影響しうる変更として、8.12.0 で `Content-Encoding: compress` / `x-compress` の展開をやめた（この形式で圧縮された応答は展開されずに渡る。現在のサイトで使われることはまれ）。8.14.0 の `engines` は Node.js 22.19.0 以上で、skill の `package.json` の `engines`（`>=22.19.0`）、CI（22.x / 24.x）、MDM が固定する Node.js v24.18.0 のいずれも満たす
  - 更新前の lockfile では `npm audit` が `undici` を報告していたが、0 件になった。skill 自身のテスト（node `--test` 63 件）がローカル（Node.js 26.12.1）で全件通ることと、`npm ci` 整合を確認済み（Node.js 22.x / 24.x は CI で確認）。`undici` は `update-deps.mjs` の自動更新対象だが、それを起動する `web-content-update` フックは Full プロファイルのみ既定有効（Standard 以下は opt-in、MDM 管理下は常に無効）なので、キット同梱の lockfile は advisory 対応として手動で更新した
  - **既存インストールへの取り込み範囲**: fresh install と、`web-content-update` フックが依存を一度も更新していない（deploy 時の lockfile が snapshot と一致する）インストールは、`setup.sh --update` / 自動アップデートで新しい lockfile に置き換わり、Node.js と npm がある環境では続けて実行される `npm ci` で `node_modules` も入れ直される。フックが一度でも依存を更新したインストールでは lockfile の `.packages` が runtime 所有として保持される（`lib/update.sh` の package pair merge）ため、キットの更新では変わらない。その場合は `cd ~/.claude/skills/web-content-extraction && npm update undici` で手動更新できる（直接依存と `jsdom` 経由の両方が更新される。いずれも既存の範囲内なので `package.json` は変わらず、以後のアップデートでも保持される）。結果は `npm ls undici` と `npm audit` で確認できる。MDM 管理下は runtime bundle の再配布で更新されるため、利用者側での手動更新は不要
  - **MDM runtime bundle の期待 SHA256 ピンを更新**: `package-lock.json` の更新に伴い、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待 lock ハッシュを v0.78.4 の値 `09fe234e…` から `1a6edc4a…` へ更新（`package.json` は不変のため package ハッシュ `711c13b0…` は変わらない）。**MDM 配布環境は新しいバンドルパス（`711c13b0…-1a6edc4a…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される。v0.75.2 / v0.78.1 / v0.78.4 と同じ経路）

## [0.79.3] - 2026-12-04

### Fixed
- **CI の ShellCheck がシェルスクリプトを変更するすべての PR で失敗する問題を修正**: `.github/workflows/shellcheck.yml` の `ludeeus/action-shellcheck` は ShellCheck の最新安定版を毎回取得する。その最新版（手元の 0.12.0 で同じ結果を再現）で追加・強化された検査により、既存コードで 48 件の警告（SC2337 が 46 件、SC2093 が 2 件）が出て、2026-10-08 以降に `.sh` を変更する PR がすべて失敗していた。48 件を直し、`git ls-files -z '*.sh' | xargs -0 -n 1 shellcheck -S warning` の警告を 0 件にした
- **`grep -q` がパイプの途中で終了したときに、一致したのに「一致しない」と判定しうる問題を修正（SC2337、46 件）**: すべてのスクリプトは `set -o pipefail` で動く。`printf '%s' "$value" | grep -q ...` の形では、`grep -q` が一致した時点で入力を読み終える前に終了すると、書き込み側が SIGPIPE で終了し、`pipefail` によりパイプ全体が失敗扱いになる。入力が大きい場合に起きうる（数百 KB の入力で再現。実際の入力である codesign の出力・UID・git ref・URL は数 KB 以下のため、通常は起きない）。起きた場合は、署名済みのバイナリを「署名が検証できない」と判定するなど、安全側の誤判定になる
  - **修正**: grep に渡すデータが変数の場合は `grep ... < <(printf '%s' "$value")` の形にした。grep に渡すバイト列（`printf '%s'` か `printf '%s\n'` か）、grep のパスとオプション、`&&` / `||` / `if` の構造は変えていない。対象は、Claude Code CLI・Node.js・Ghostty の codesign 検証（`setup.sh`、`lib/prerequisites.sh`、`mdm/install-mdm.sh`、`mdm/detect-mdm.sh`）、MDM の UID・git ref・Homebrew pkg の URL と署名の検証（`mdm/install-mdm.sh`）、`uninstall.sh` の Codex MCP 検出、`features/tmux-hooks/scripts/check-bash.sh` の dev server 判定
  - **書き込み側がコマンドの場合**: `_has_legacy_mcp`（`lib/codex-setup.sh`）と `_bash_profile_sources_bashrc`（`lib/prerequisites.sh`）は、パイプの左側が `claude mcp list` / `grep -Ev` というコマンドで、`pipefail` によりその失敗も「偽」になっていた。出力を変数に取り込んでから照合する形にし、コマンドが失敗したら偽を返す挙動を明示的に保った
  - **パイプを残した箇所**: `_prereq_tree_acl_safe`（`lib/prerequisites.sh`）は、パイプの直後に `PIPESTATUS` を読み、`ls` が成功して grep が一致しなかった場合だけを真とする。SIGPIPE が起きるのは一致した場合だけで、その場合は結果がもともと偽になるため、競合は結果に影響しない。理由をコメントに書いて `# shellcheck disable=SC2337` を付けた
- **Bash 4 以上への再実行（re-exec）に失敗したとき、案内を出さずに終了していた問題を修正（SC2093）**: macOS の Bash 3.2 で `setup.sh` を実行すると、`check_bash4`（`lib/prerequisites.sh`）は Bash 4 以上を見つけて `exec` で `setup.sh` を再実行する。`exec` の後ろには失敗時のエラー処理があったが、非対話シェルは `exec` に失敗するとその場で終了するため、このエラー処理に到達せず、`setup.sh` の「Bash 4+ is required ...」と手動インストールの案内も表示されなかった（Bash 自身のエラーメッセージだけが出て、終了コード 126 / 127 で終わる）。再実行の処理を `_reexec_setup_under_bash` にまとめ、`exec` の間だけ `execfail` を有効にし `set -e` を外すようにした（`set -e` が有効だと、`execfail` を設定していても `exec` の失敗でシェルが終了することを Bash 3.2 と 5.x で確認した）。失敗すると「Failed to re-exec under ...」を表示して 1 を返し、`setup.sh` の案内が表示される。`exec` に成功した場合は、新しいプロセスにこれらの設定は引き継がれない
- **回帰テスト**: `tests/unit/test-prerequisites.sh` に 2 件追加した。`/bin/bash`（3.2）と Bash 4 以上のそれぞれで、`set -euo pipefail` の子シェルから存在しないパスへの再実行を試み、1 が返ってエラーが表示されること、`execfail` が元に戻り `set -e` が復元されることを確認する（修正前の `exec` の書き方では、子シェルが再実行の失敗時点で終了する）。SC2337 の修正はリポジトリ全体の ShellCheck（CI）で拘束される
- **CI の Ubuntu で unit テストが失敗する問題を修正（テストのみ）**: GitHub Actions の `ubuntu-latest` が Ubuntu 26.04 になり、main を含むすべての実行で `tests/unit/test-mdm-detect.sh` の「launcher accepts a canonical root-owned physical chain」が失敗し、MDM テストの件数不足（620 件、下限 864 件）で unit-tests ジョブが失敗していた。このテストは「root 所有のディレクトリだけをたどる実ファイル」の例として `/usr/bin/true` を使っていたが、Ubuntu 26.04 ではこのパスを uutils（Rust 実装の coreutils）のパッケージ `coreutils-from-uutils` が提供し、判定で拒否されるようになった（マルチコールバイナリへのシンボリックリンクと推定。同じ実行で `/tmp` を実際の `stat` で検証するテストは通っており、`stat` の差ではない）。`/usr/bin/true`、`/bin/bash`、`/usr/bin/bash` のうち、自身の物理パス上にある通常ファイルを例に選ぶようにした（macOS ではこれまでどおり `/usr/bin/true`）。候補がなければ失敗する。MDM のスクリプトは変えていない
- **MDM**: `mdm/install-mdm.sh` と `mdm/detect-mdm.sh` を変更したため、MDM 配布環境はこのリリースの `mdm/install-mdm.sh` + `mdm/render-expected.py` を trust bundle として配布し直す（通常のリリース更新と同じ手順）。`KIT_MDM_EXPECTED_POLICY_SHA256` は変わらない（policy は profile・言語・エディタ・必須コンポーネントから描画され、スクリプトの内容を含まない）。配備されるファイルのうち内容が変わるのは `~/.claude/hooks/tmux-hooks/check-bash.sh` だけ

## [0.79.2] - 2026-10-08

### Fixed
- **キット導入後、Claude Code の起動時に `Permission deny rule (...settings.json): Write(./.env) is not matched by file permission checks — only Edit(path) rules are. ...` という警告が 7 行表示される問題を修正**: `config/permissions.json` の `permissions.deny` に `Write(path)` 形式のルールが 7 件（`Write(./.env)` / `Write(./.env.*)` / `Write(./**/.env)` / `Write(./**/.env.*)` / `Write(/secrets/**)` / `Write(~/.zshrc)` / `Write(~/.bashrc)`）含まれていた。Claude Code はファイルの権限チェックに `Edit(path)` ルールだけを使い（`Edit` ルールはファイルを編集するすべての組み込みツールに適用される）、`Write(path)` ルールは一致させない。2.1.210 以降はこの形式のルールごとに起動時の警告を表示する
  - **修正**: 7 件の `Write(path)` ルールを `config/permissions.json` から削除した。同じパスの `Edit(path)` ルールは以前から併記されているため、拒否されるファイル操作は変わらない（削除したルールはもともと一致していなかった）。`allow` と他の deny ルールは変更していない
  - **既存インストールへの影響**: 次回の `setup.sh --update`（`/update-kit`、自動アップデート、`install.sh` の再実行）で、`settings.json` の `permissions.deny` から上の 7 件が取り除かれる。`permissions.deny` を手で編集していた環境では、非対話更新の 3-way merge が「キットが削除した項目」を利用者側の値として残すため、更新時にこの 7 つの文字列に完全一致するルールだけを取り除く `_strip_ineffective_permission_rules` を `lib/update.sh` に追加した。対話・非対話のどちらの更新でも、3-way merge の実行有無にかかわらず毎回実行する。利用者が追加したルール（7 件以外の `Write(path)` ルールを含む）、ルールの並び順、`allow` / `ask` などほかのキーは変更せず、該当するルールがない `settings.json` は書き換えない
  - **対象外のケース**: manifest を持たず既存の `settings.json` だけがある状態への新規インストールは更新処理を通らない（bootstrap merge だけを行う）ため、その `settings.json` に 7 件のルールが残っていれば警告も残る。該当する場合は `permissions.deny` から上の 7 件を手で削除する
  - **MDM**: `mdm/render-expected.py` は `config/permissions.json` から `settings.json` を描画するため、配備される `settings.json` から 7 件のルールがなくなる（MDM の更新は `settings.json` 全体を置き換える）。`KIT_MDM_EXPECTED_POLICY_SHA256` は変わらない（Minimal / Standard / Full × 日本語の 3 通りで、変更前後の `policy.json` の SHA-256 が一致することを確認）。renderer と installer は変更していないため、install bundle の再配布は不要
  - **回帰テスト**: アサーションを 12 件追加した。`tests/unit/test-hook-fixtures.sh` に、`config/settings-base.json` / `config/permissions.json` / `features/*/hooks*.json` の `permissions` に `Write(path)` / `NotebookEdit(path)` / `Glob(path)` 形式のルールがないことの静的検査を 1 件、`tests/unit/test-retired-hooks.sh` に掃除関数の単体テストを 6 件（7 件の削除と並び順の保持、キットが出荷していない `Write` ルールと deny 以外のリストを変えないこと、該当がなければ書き換えないこと、`permissions.deny` がない・形が想定外の設定で壊れないこと、不正な JSON で失敗して書き換えないこと、掃除対象が v0.79.1 の 7 件に固定されていること）、`tests/unit/test-update-refactor.sh` に更新の設定フェーズ（`_update_phase_settings`）のテストを 5 件（呼び出しの検査 1 件と、実際のビルドを使って通す 4 件：`permissions.deny` を編集した環境の非対話更新、bootstrap merge、未編集の環境、7 件を持たない環境は書き換えないこと）。修正前のコードでは 12 件中 10 件が失敗する（静的検査は 7 件を検出する。成功する 2 件は、不正な JSON で失敗することと、7 件を持たない環境を書き換えないことの確認）

## [0.79.1] - 2026-10-07

### Fixed
- **`/update-kit` と `setup.sh --update` が Step 2/5（CLAUDE.md）の後に何も表示せず終了コード 75 で止まる問題を修正**: `web-content-extraction` skill の依存 lock（`~/.claude/skills/web-content-extraction/logs/.update.lock`）が残っていると、kit の更新は lock を取得できずに終了コード 75 で終了していた。v0.73.0 で「既存の lock は時刻にかかわらず奪取しない（fail-closed）」に変えた際に、取得できなかったときの表示と回復手段を用意していなかったため、(1) 終了した理由が何も表示されない、(2) lock を確認するのが Step 2 の後なので、`~/.claude` 全体のバックアップ（`~/.claude.backup.<timestamp>`）の作成と `settings.json` / `CLAUDE.md` の書き換えが先に実行され、残りの kit ファイル・snapshot・manifest は旧いまま残る、(3) lock を手で消すまで、実行するたびに同じ箇所で止まってバックアップが 1 つ増える、という状態になっていた。自動アップデート（`auto-update` フック）も同じ `setup.sh --update --non-interactive` を実行するため、同じ箇所で失敗する。対象は skills を導入している非 MDM 環境（Standard / Full など）。lock が残るのは、lock を保持した処理が解放前に強制終了された場合である。`web-content-update` フック（Full のみ既定有効）の依存 updater は、最新版チェック（`npm view`）の間も lock を保持していたため、チェック中に強制終了（`SIGKILL`）されるだけで lock が残った
  - **書き込み前に lock を確認**: `setup.sh` は、update ではバックアップの前、fresh / 再セットアップではデプロイを始める前に lock を確認する。ここで止まる場合は kit のファイルを変更せず、バックアップも作らない
  - **止まった理由を表示**: lock を取得または解放できずに止まるときは、lock のパス、owner、作成時刻、owner の PID とそのプロセスが存在するか、状態に応じた復旧コマンドを表示する（日本語 / 英語）。書き込み前の確認を通過した後、Step 2 の後で別の処理に lock を取られた場合は、`settings.json` / `CLAUDE.md` が処理済みであることも表示する。kit ファイルの更新が終わった後の `npm ci` で lock を取れなかった場合は、kit ファイルは更新済みで、依存のインストールと、その後の manifest の書き込み・設定の保存・plugin のセットアップが実行されていないことを表示し、表示どおりの終了コード（75 / 74）で終了する（従来はここだけ終了コード 1 だった）。解放に失敗した場合（74）も、manifest の書き込み・設定の保存・plugin のセットアップの前で止まっていることを表示する。どの場合も、lock を解消してから同じコマンドを再実行すれば残りが適用される。skill ディレクトリ・`logs`・lock のパスが symlink やディレクトリ以外の場合は、lock が保持されているとは扱わず、そのパスを表示して `rm` / `rmdir` の案内はしない（symlink 経由で削除させないため）
  - **owner のいない lock を自動回収**: owner が kit の書く形式（依存 updater の `<PID>:<UUID>`、setup の `starter-kit-update-<PID>-…`）で、その PID のプロセスが存在せず、owner ファイルが 60 分以上前のものである場合に限り、書き込み前の確認の中で lock を取り除いてから処理を続ける。回収は専用の mutex（`logs/.update.lock.reclaim`）の下で owner を照合し直し、rename で隔離したものをもう一度照合してから削除する。隔離したものが照合した owner と違えば元の場所に戻して中止する。戻すときは `mkdir` で元の名前を確保してから中身を移し、確保できなければ（その間に別の処理が lock を取った場合）隔離先をそのまま残してパスを表示する。lock を取得する処理（setup と `update-deps.mjs`）は、owner を書いた後にこの mutex があれば、正規パスの owner が自分の token の場合に限り lock を取り下げて（回収で隔離された後に別の処理が取得した lock は消さない）、取得失敗として扱う。取り下げは、回収が終わって mutex が無くなるまで最大 3 秒待ってから行う（回収の途中で owner の照合と rename の間に lock が差し替わり、別の取得者の lock を隔離することを防ぐ）。3 秒待っても mutex が残っている場合は、回収処理が終了したとは判断できないため取り下げず、自分の lock をそのまま残して取得失敗とする（残った lock は owner のプロセスが終了した後、通常の残った lock として表示・回収の対象になる）。また、`mkdir` の後の owner の書き込みは既存の owner ファイルを上書きしない（setup は noclobber、`update-deps.mjs` は `wx`）。その間に回収で隔離され、別の取得者が正規パスを取っていた場合に、その取得者の owner を書き換えて二重に取得することを防ぐ。mutex が無かった場合も、lock の正規パスの owner が自分の token のままかを確認し直し、違えば取得失敗として扱う（回収処理全体が owner の書き込みと mutex の確認の間に完了し、隔離した lock を戻せなかった場合に備える）。これにより、回収中に別の取得が成立して二重に書き込める状態にはならない。mutex だけが残っている（回収処理が途中で強制終了された）場合は、lock が無くても取得できないため、書き込み前の確認でその旨を表示して止まる。lock を取得する処理そのものは、従来どおり既存の lock を奪取しない。それ以外の形式の owner、プロセスの存否を判定できない PID、owner 以外のエントリを含む lock、symlink や通常ファイルは回収しない。Git Bash（MSYS）と MDM 管理下でも回収しない
  - **実行中の owner は待つ**: owner のプロセスが実行中なら最大 60 秒待ち、その間に解放されなければ上の表示をして止まる
  - **依存 updater が lock を持つ範囲を縮小**: `update-deps.mjs` は最新版チェックの間は lock を持たず、更新を適用する間（`npm install` / `npm test` / ロールバック）だけ取得する。取得後にインストール済みバージョンを読み直し、他の実行が適用済みなら何もしない。チェック中に強制終了されても lock は残らない。中断された更新（`logs/.update-in-progress`）の再テストは従来どおり lock を取得して行う。チェックの間に別の実行の更新が中断されて `logs/.update-in-progress` が残った場合は、更新候補が無くても lock を取得して再テスト（失敗ならロールバック）してから終了し、lock を取れなければ stamp を書かずに終了する。インストール済みの版が最新に見えるだけで 24 時間の stamp を書くと、未テストの依存が次のチェックまでそのまま残るため。また、`logs/.update-in-progress` があれば 24 時間の stamp の期間中でも起動時に lock を取得して再テストする（最新版チェックは stamp どおり行わない）。チェックの直後に別の実行がこのマーカーを残して強制終了され、24 時間の stamp が書かれた場合でも、次の起動で復旧される
  - **dry-run で警告**: `--dry-run`（`/update-kit-dry-run`）は一時ディレクトリで模擬するため、lock が残っていても検出できなかった。実際の `~/.claude` の lock を読み取りだけで確認し、保持されていれば、実際の実行で自動回収されるのか止まるのかを警告する（終了コードは 0 のまま）
  - **v0.73.0 からの変更点**: v0.73.0 は、経過時間だけを根拠にした自動奪取を廃止し、`SIGKILL` / 電源断で残った lock は「実行中の owner がいないことを確認して明示的に削除する」としていた。今回は、その確認（owner の PID のプロセスが存在しないこと）を kit が自分でできる場合に限って自動化した。経過時間だけでは回収しない点は変わらない。残る制約として、PID は同じ PID 名前空間の中でしか照合できないため、コンテナとホストで `~/.claude` を共有している環境では、別の名前空間で 60 分を超えて実行中の owner の lock を回収し得る。setup が書く owner の PID は、親シェルではなく lock を保持して書き込みを実行するサブシェルのものにした（親だけが強制終了されても、書き込み中の lock は回収されない）。ただし、lock を保持するプロセスだけが強制終了され、その子プロセス（`npm ci` など）が 60 分を超えて動き続けている場合は、回収し得る。このとき `package.json` / `package-lock.json` / `node_modules` への書き込みが重なり得る（`npm ci` で復旧できる）
  - **既存インストールへの影響**: lock が残って止まっていた環境は、この版の `setup.sh --update`（`/update-kit`、自動アップデート、`install.sh` の再実行）が実行された時点で、上の条件を満たしていれば lock が回収されて更新が完了する。満たしていなければ理由と復旧コマンドが表示される。失敗のたびに作られた `~/.claude.backup.<timestamp>` は自動では削除されない。`~/.claude/.starter-kit-last-backup` が指すもの以外で不要なものは、中身を確認して手動で削除する。また、止まっていた間の失敗した実行が `CLAUDE.md` の kit セクションをすでに新しい内容へ書き換えていた場合、snapshot は旧いままになる。回復後の update は、現在の kit セクションが新しい kit の kit セクションと同一なら利用者の編集とは扱わず、内容を変えずに snapshot だけを更新する（「CLAUDE.md kit section already matches this version; snapshot refreshed」と表示）。kit セクションが本当に編集されている場合は従来どおり「CLAUDE.md kit section has updates, but your local edits were kept」と表示して現在の内容を保持する。`settings.json` は 3-way merge で従来どおり回復する。この条件は `tests/unit/test-update-refactor.sh` に 2 件のアサーションで拘束した（修正前はどちらも失敗する）
  - **手動で復旧する場合**: 依存更新（`update-deps.mjs`）・kit の setup・`npm ci` が動いていないことを確認してから `rm -f ~/.claude/skills/web-content-extraction/logs/.update.lock/owner && rmdir ~/.claude/skills/web-content-extraction/logs/.update.lock` を実行し、更新を再実行する。回収の途中で強制終了されて `logs/.update.lock.reclaim` が残っていると自動回収は行われないため、同じ確認をしてから `rmdir` で取り除く
  - **今回含まないもの**: 自動アップデートが失敗したことを次のセッションで通知する仕組みは、この変更に含まない
  - **回帰テスト**: `tests/unit/test-wce-update-lock.sh` にアサーションを 42 件追加した（lock の分類、回収する条件としない条件と 60 分の境界、回収中の差し替えと戻せない場合、mutex がある間の取得見送り、owner の書き込みと mutex の確認の間に隔離された場合の取得失敗、取り下げ時に別の取得者の lock を消さないこと、取り下げが回収の終了を待ってから rename すること、待っても mutex が残る場合は rename せずに取得失敗とすること、owner の書き込みが別の取得者の owner を上書きしないこと、owner の PID が lock を保持するプロセスのものであること、同時回収の直列化、実行中 owner の待機、止まった理由の表示と終了後の案内、`npm ci` 段階の終了コード、update / fresh の書き込み前確認、dry-run の警告）。`skills/web-content-extraction/test/update-deps-run.test.mjs` を新設し（11 件）、偽の npm で updater を実行して、npm が呼ばれた時点で lock があったか、stamp の期間中に中断マーカーが再テストされるかを記録する。`test/update-deps-lock.test.mjs` に mutex がある間の取得見送りと、owner の書き込みと mutex の確認の間に隔離された場合の取得失敗、取り下げ時に別の取得者の lock を消さないこと、取り下げが回収の終了を待ってから rename すること、待っても mutex が残る場合は rename せずに取得失敗とすることの 5 件を追加した。`tests/run-scenarios.sh` に 3 シナリオを追加した。修正前のコードでは、unit の 42 件中 38 件、node の 16 件中 14 件、シナリオ 3 件すべてが失敗する（シナリオは終了コード 75、`~/.claude` の書き換え、バックアップの増加を検出する）

## [0.79.0] - 2026-10-07

Claude Code 2.1.89 未満向けの旧 hook 形状（legacy hook 経路）を退役し、サポート最小 Claude Code を 2.1.89 と宣言する（#136）。

### Changed
- **サポート最小 Claude Code を 2.1.89 に引き上げ（#136）**: auto-update と pr-creation-log の hook を、導入時の CLI バージョンに関係なく常に 1 つの形状で生成するようにした（auto-update は `SessionStart` + `SessionEnd` の `async` 実行、pr-creation-log は `if: "Bash(gh pr create *)"` + `async`）。v0.39.0 / v0.41.0 で入れた 2.1.89 未満向けのフォールバック（auto-update は `SessionStart` のみ + 24h cache、pr-creation-log は `if` を使わずスクリプト側でコマンドを再判定する形）は、v0.70.0（#120）で宣言した退役条件（2.1.89 のリリースから 6 か月後以降の最初の minor）が成立したため廃止した。`setup.sh` / `setup.sh --update` は `settings.json` の生成時に `claude --version` を起動しなくなった
  - **2.1.89 以上で導入済みの環境**: 生成される `settings.json` は v0.78.2 と同一で、差分は出ない（Standard / Full × 日本語 / 英語の 4 通りで、v0.78.2 が 2.1.89 向けに生成する内容とバイト単位で一致することを確認）。更新で内容が変わるのは `~/.claude/hooks/auto-update/auto-update.sh` と `~/.claude/hooks/pr-creation-log/log-pr.sh` の 2 本
  - **旧形状で導入されていた環境**（導入時の CLI が 2.1.89 未満だった、または `claude --version` の出力を解析できなかった環境）: 次回の `setup.sh --update` / 自動アップデートで、旧形状の hook エントリが現行のエントリへ自動的に置き換わる（下の Fixed を参照）。`settings.json` を手で編集する必要はない
  - **旧形状で導入し、auto-update / pr-creation-log の hook エントリを `settings.json` から手で削除していた環境**: 削除していたエントリが、現行のエントリとして再登録される（非対話更新で確認）。非対話更新の 3-way merge は、キットが内容を変えた hooks 配列を、新しいキットの配列を土台にして組み立てる（そこへ利用者が追加したエントリを足す）。利用者が削除したキットのエントリを結果から除く規則はない。旧形状から現行形状への切り替えでは、キットが生成する `SessionStart` / `SessionEnd` / `PostToolUse` の配列がいずれも変わるため、削除していたエントリが戻る。auto-update は `SessionStart` と `SessionEnd` の両方が登録され、自動更新が再び有効になる。v0.78.x 以前でも CLI を 2.1.89 以上へ上げた後のキット更新で同じことが起きていたが、今回は CLI が古いままだった環境にも及ぶ。hook を止める場合は、エントリを削除するのではなく機能を無効にする（ウィザードのフック選択。`ENABLE_AUTO_UPDATE` / `ENABLE_PR_CREATION_LOG` が `false` の環境では再登録されない）。エントリの削除が保たれるのは、キットがその配列を変更しない更新に限られる（判定は `SessionStart` / `SessionEnd` / `PostToolUse` の配列ごと）。後続のリリースでキットが同じ配列を変更すると、再登録後に削除し直した環境でも、もともと現行形状で導入していた環境でも、その配列から削除していたエントリは非対話更新で再び登録される。3-way merge のこの挙動は v0.78.2 と同じで、今回は変更していない
  - **2.1.89 未満の CLI を使い続ける場合**: 動作は保証しない。hook の `async` / `if` を旧 CLI がどう扱うかは実機で確認していない。キットは CLI のバージョンを検査せず、警告も出さないため、CLI のバージョンを固定している場合は `claude --version` で確認し、`claude update` で 2.1.89 以上へ更新する。README.md / README.en.md の前提条件と auto-update の互換性の記述も同じ内容に改めた
  - **pr-creation-log の絞り込みは hook の `if` に一本化**: `log-pr.sh` は `tool_input.command` を再判定しなくなった
  - **テスト**: 退役後の不変条件として単体テスト 7 件を追加した（`hooks.legacy.json` が同梱されていないこと、同梱スクリプトに退役したバージョン判定への参照が残っていないこと、hook スクリプトが `claude` を起動しないこと、`build_settings_file` の出力が CLI のバージョン〔2.1.89 / 2.1.88 / 解析不能〕で変わらず `claude` を起動しないこと、pr-creation-log が旧 CLI でも同じ形になること、`AUTO_UPDATE_LEGACY` と 24h cache が更新確認を抑止しないこと、稼働確認の `SessionEnd` 要求が CLI に依存しないこと）。テストファイルを 1 つずつ実行した場合、修正前のコードではこのうち 6 件が失敗する。シナリオ `auto-update-legacy-claude-fallback` は、旧 CLI でも同じ hook になることを確認する `auto-update-old-claude-same-hooks` に置き換えた。旧形状を前提にしていた単体テスト 7 件は削除した
- **auto-update の稼働確認は、CLI バージョンによらず `SessionStart` と `SessionEnd` の両方の登録を要求する**: 従来は、2.1.89 未満の CLI を検出した場合と CLI のバージョンを解析できない場合に、`SessionEnd` が未登録でも「有効」と表示していた
- **MDM: 配備する pr-creation-log hook が通常インストールと同じ形状になる**: MDM 管理下の `settings.json` は、`ENABLE_PR_CREATION_LOG` が有効な場合（Standard / Full の既定）に pr-creation-log が `if` + `async` の形になる。従来は 2.1.89 未満との互換性を優先し、`if` / `async` を持たない旧形状へ固定していた（auto-update は MDM では常に無効のため対象外）。MDM の更新は `settings.json` 全体をキット生成版で置き換えるため、既存の管理端末は Fixed に記載した移行処理によらず、次回の remediation で新しい形状になる
  - **install bundle の再配布が必要**: `mdm/render-expected.py` と `mdm/install-mdm.sh` を変更した。v0.78.x 以前から v0.79.0 以降の SHA へ更新する MDM 配布環境は、同じリリースの `install-mdm.sh` と `render-expected.py` を再配布する必要がある（bundle 側と checkout 側の `render-expected.py` の SHA-256 が一致しないと remediation は失敗する）
  - renderer 引数と feature policy が同じなら `KIT_MDM_EXPECTED_POLICY_SHA256` は変わらない（Standard / Full × 日本語 / 英語と Minimal × 英語の 5 通りで、変更前後の `policy.json` がバイト単位で一致することを確認）
  - renderer が出力する `manifest.json` から `async_hooks` キーを削除し、installer 側の検証も合わせた（`schema_version` は 1 のまま）。`KIT_MDM_PREREQ_MODE=fail` や `KIT_MDM_INSTALL_CLAUDE_CLI=false` で Claude CLI を別途配布・固定している場合は 2.1.89 以上を配布する。`docs/mdm/README.md` に同じ内容を追記した
  - `tests/unit/test-mdm-expected.sh` を現行形状へ切り替え、描画した `settings.json` の pr-creation-log が `if` + `async` であることの検査を 1 件追加した

### Removed
- `features/auto-update/hooks.legacy.json` と `features/pr-creation-log/hooks.legacy.json`
- `auto-update.sh` の `AUTO_UPDATE_LEGACY` / `LEGACY_CACHE_FILE` / `LEGACY_CACHE_TTL` と 24h cache の処理（`_auto_update_legacy_cache_fresh` / `_auto_update_touch_legacy_cache`）。`AUTO_UPDATE_LEGACY=1` を付けて起動しても無視され、`~/.claude/.starter-kit-update-cache` は読み書きされない
- `log-pr.sh` の `PR_CREATION_LOG_LEGACY` 分岐
- `lib/deploy.sh` の CLI バージョン判定（`_claude_cli_semver` / `_claude_supports_async_hooks` / `_versioned_hooks_fragment` / `_version_ge` とその呼び出し）、`lib/update.sh` の `require_session_end` 分岐
- MDM の内部値 `KIT_MDM_ASYNC_HOOKS`
- **残したもの**: `~/.claude/.starter-kit-update-cache` を掃除する処理（`setup.sh --update` 時の削除、`uninstall.sh` のフォールバック一覧、`lib/dryrun.sh` のコピー対象、`lib/deploy.sh` の `cleanup_paths`）は、旧環境に残ったファイルを片付けるために当面残す。1〜2 リリース後にまとめて削除する

### Fixed
- **旧形状の hook エントリが残った環境で、同じ hook が二重に登録される、または旧形状のまま残る問題を修正**: 旧形状と現行形状は hook のコマンド文字列が異なる（旧形状は `AUTO_UPDATE_LEGACY=1 ...` / `PR_CREATION_LOG_LEGACY=1 ...` の接頭辞を持つ）ため、v0.77.0 で導入した「コマンド集合による同一性」では対にならない。その結果、SessionStart / PostToolUse の配列に自分の hook を足している環境の非対話更新では、旧形状のエントリが「キットが削除した項目」として残り、現行のエントリと並んで二重登録になっていた。snapshot を持たない環境の bootstrap 更新では、旧形状のエントリが現行のエントリに置き換わらずに残っていた。どちらも v0.78.x 以前から、CLI を 2.1.89 未満から 2.1.89 以上へ上げた後のキット更新で起きていた
  - 更新時に旧形状のエントリを現行のエントリへ書き換える `_migrate_legacy_hook_entries` を `lib/update.sh` に追加した。同じ配列に現行のコマンドが登録済みなら旧形状の hook を取り除き、未登録ならその場でキット現行の hook に置き換える（該当機能を無効にしていて、キットが生成する設定にその hook がない場合は取り除く）。対話・非対話のどちらの更新でも、3-way merge の実行有無にかかわらず毎回実行する
  - 対象は、キット自身が生成した 2 つのコマンド文字列に完全一致する hook だけ。利用者が追加した hook、ほかのエントリとその並び順、手で書き換えた類似コマンドは変更しない。旧形状のエントリがない `settings.json` は書き換えない
  - **移行されないケース**: 旧形状のコマンドを手で書き換えていた場合や、`settings.json` を生成したときと `$HOME` が変わっている場合は対象外で、エントリはそのまま残る。残った auto-update のエントリは `async` を持たず、24h cache も効かなくなるため、セッション開始のたびに更新確認を行う。残った pr-creation-log のエントリは `if` と `async` を持たず、スクリプト側の再判定もなくなったため、Bash 実行のたびに `log-pr.sh` が起動し、出力に PR の URL が含まれていれば PR 作成以外のコマンドでも `[Hook] PR created` を表示する。該当する場合は、そのエントリをキットが生成する現行の形（`features/auto-update/hooks.json` / `features/pr-creation-log/hooks.json`）へ手で書き換える
  - manifest を持たず既存の `settings.json` だけがある状態への新規インストールは、この移行を通らない（この経路は bootstrap merge だけを行う）。既存の退役 hook 掃除と同じ扱いで、今回は対象外。旧形状のエントリが残った場合の挙動と対処は、上の「移行されないケース」と同じ
  - **回帰テスト**: 移行関数の単体テスト 10 件を `tests/unit/test-retired-hooks.sh` に、更新の設定フェーズ（`_update_phase_settings`）のテスト 6 件（呼び出し順の検査 1 件と、実際のビルドを使って通す 5 件）を `tests/unit/test-update-refactor.sh` に、`setup.sh --update --non-interactive` を通すシナリオ `update-migrates-legacy-hooks` を追加した。修正前のコードでは、移行関数のテストが 10 件すべて、設定フェーズのテストが 4 件、シナリオが失敗する（設定フェーズの残り 2 件は、利用者が触っていない旧形状の環境と、すでに現行形状の環境が従来どおり扱われることの確認）

## [0.78.4] - 2026-10-07

`web-content-extraction` skill の `undici` / `source-map-js` 脆弱性を解消（Dependabot alert #27〜#47）。

### Security
- **`undici` を脆弱性修正版へ更新（Dependabot #27〜#47）**: 直接依存を 8.10.0 → 8.11.2（`package.json` の `^8.10.0` 範囲内）、`jsdom@29.1.1` 経由の推移依存を 7.29.0 → 7.30.0（`jsdom` の `undici@^7.25.0` 範囲内）に更新（lockfile のみ更新、`package.json` は変更なし）。修正境界は 8.10.2 / 7.29.1。対象のアラート 21 件（8.x 系 11 件、7.x 系 10 件）が指す advisory 11 種を解消: GHSA-rfgv-xxqx-mfg5（High — 要求していない WebSocket subprotocol を返されるとプロセスが異常終了する DoS）、GHSA-w293-vg96-wgc3（High — `BalancedPool` が関数値の `connect` / `tls` オプションを落とし、独自の TLS 証明書検証が迂回される）、GHSA-vp8m-p9jh-q5pm（High — `interceptors.cache()` / `interceptors.deduplicate()` のキーに宛先 origin が入らないことによるクロスオリジンのキャッシュ汚染、影響範囲 `>=8.10.0 <8.10.2`）、GHSA-3xpg-4rpp-hhhm（Medium — `interceptors.decompress()` の展開後サイズが無制限であることによる DoS）、GHSA-pmjh-fq2x-6v4x（Medium — `RetryHandler` がレスポンス body を未完了のまま残すことによる DoS）、GHSA-2jfj-6hjv-fm6j（Medium — shared cache が `Set-Cookie` を保存・再送することによる利用者間の Cookie 漏えい）、GHSA-rx4f-c7p8-82vq（Medium — `WebSocketStream` の異常切断による DoS）、GHSA-3wwx-pv8p-q78v（Medium — WebSocket permessage-deflate 展開時の未処理エラーによる DoS）、GHSA-8436-99hf-9mmv（Low — cache interceptor が unsafe メソッドのレスポンスを保存・再生する）、GHSA-r53p-7pc4-xj5r（Low — retry interceptor 経由の下流レスポンス分割）、GHSA-2gqq-gqf2-x968（Low — dump interceptor が chunked の超過レスポンスを切り詰めて返す）。本 skill が `undici` から使うのは `Agent` と `fetch` だけで（`scripts/defuddle-url.mjs`）、これらの advisory が対象とする interceptor・`RetryHandler`・WebSocket / `WebSocketStream`・`BalancedPool` は呼び出しておらず、`jsdom` もサブリソース取得とスクリプト実行を有効にせずに使っている。このため実行経路そのものには該当しないと判断しているが（`undici` / `jsdom` 内部の呼び出し経路までは追っていない）、攻撃者由来の任意 URL を取得する HTTP 層なので修正版へ上げる
- **`source-map-js` を脆弱性修正版へ更新**: `jsdom@29.1.1` → `css-tree@3.2.1` 経由の推移依存を 1.2.1 → 1.2.2 に更新（`css-tree` の `^1.2.1` 範囲内で lockfile のみ更新）。GHSA-68fv-2mgg-jv7q（High — indexed source map の section offset が検証されず、巨大な値でイベントループを長時間ブロックされる DoS、影響範囲 `>=1.0.0 <1.2.2`）を解消。この advisory の Dependabot アラートは本エントリの作成時点で発行されていないが、同じ lockfile に対して `npm audit` が報告するため、lockfile 更新と MDM runtime bundle の再配布を 1 回で済ませられるよう同じリリースに含めた
- 更新前の lockfile では `npm audit` が high 2 件（`undici`、`source-map-js`）を報告していたが、0 件になった。skill 自身のテスト（node `--test` 47 件）が Node.js 24.18.0 と 22.23.2 で全件通ることと、`npm ci` 整合を確認済み。`undici` は `update-deps.mjs` の自動更新対象（defuddle / jsdom / pdfjs-dist / undici）だが、それを起動する `web-content-update` フックは Full プロファイルのみ既定有効（Standard 以下は opt-in、MDM 管理下は常に無効）なので、キット同梱の lockfile は advisory 対応として手動で更新した。`source-map-js` は推移依存で `update-deps.mjs` の対象に含まれない
- **既存インストールへの取り込み範囲**: fresh install と、`web-content-update` フックが依存を一度も更新していない（deploy 時の lockfile が snapshot と一致する）インストールは、`setup.sh --update` / 自動アップデートで新しい lockfile に置き換わり、Node.js と npm がある環境では続けて実行される `npm ci` で `node_modules` も入れ直される。フックが一度でも依存を更新したインストールでは lockfile の `.packages` が runtime 所有として保持される（`lib/update.sh` の package pair merge）ため、キットの更新では変わらない。その場合は `cd ~/.claude/skills/web-content-extraction && npm update undici source-map-js` で手動更新できる（いずれも既存の範囲内なので `package.json` は変わらず、以後のアップデートでも保持される）。結果は `npm ls undici source-map-js` と `npm audit` で確認できる。フックが有効な環境でも `source-map-js` はフックの更新では 1.2.1 のまま残るため、同じ手動更新が必要になる（フックと同じ `npm install` を最新版の defuddle 0.19.4 / jsdom 30.1.2 / pdfjs-dist 6.4.299 / undici 8.11.2 で再現して確認）。MDM 管理下は runtime bundle の再配布で更新されるため、利用者側での手動更新は不要
- **MDM runtime bundle の期待 SHA256 ピンを更新**: `package-lock.json` の更新に伴い、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待 lock ハッシュを v0.78.1 の値から `09fe234e…` へ更新（`package.json` は不変のため package ハッシュ `711c13b0…` は変わらない）。**MDM 配布環境は新しいバンドルパス（`711c13b0…-09fe234e…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される。v0.75.2 / v0.78.1 と同じ経路）


## [0.78.3] - 2026-10-07

### Fixed
- **`uninstall.sh` が存在しない `claude uninstall` サブコマンドを呼んでいた問題を修正（#175）**: 「Claude Code CLI もアンインストールしますか？」に y と答えると、ネイティブ版（`~/.local/bin/claude` がある場合）、インストール方法を判別できない場合、Git Bash で `%LOCALAPPDATA%\Programs\claude` が無い場合に `claude uninstall` を実行していた。Claude Code 2.1.291 の `claude --help` のコマンド一覧に `uninstall` はなく、Usage は `claude [options] [command] [prompt]` なので、この語は削除コマンドではなくプロンプトとして渡る形になる（実 CLI で `claude uninstall` を実行した結果は確認していない）。ネイティブ版の分岐は、この呼び出しが失敗すると `~/.local/bin/claude` だけを削除して「アンインストールしました」と表示しており、ダウンロード済みの各バージョンが入った `~/.local/share/claude` が残っていた
  - `claude uninstall` の呼び出しをすべてやめ、公式のアンインストール手順に合わせた。ネイティブ版は `~/.local/bin/claude` と `~/.local/share/claude` を削除する。対象は既定の配置だと確認できた場合に限る（macOS / Linux / WSL では、ランチャーが `~/.local/share/claude/versions/` 内を指す symlink で、`~/.local/bin` と `~/.local/share/claude` がどちらも symlink を経由しない実ディレクトリであること）。削除の直前に同じ確認をやり直し、ランチャーの削除と再帰削除は、ホームディレクトリ由来の固定パスに対してだけ、確認済みの親ディレクトリの中から行う。npm 版は従来どおり `npm uninstall -g @anthropic-ai/claude-code`、Homebrew 版は `brew uninstall --cask` を使い、これまで確認対象に入っていなかった `claude-code@latest` cask も検出する
  - カスタムランチャー（`~/.local/bin/claude` が通常ファイルや別の場所を指す symlink）、`~/.local/bin`・`~/.local/share/claude` やその親が symlink の配置、`XDG_DATA_HOME` などで既定以外の場所へ移した配置は、このスクリプトからは削除しない。その場合も npm と Homebrew には CLI が入っているかを確認し、見つかればそれぞれのアンインストールコマンドを実行する（npm の prefix を `~/.local` にしていて npm 版のリンクが `~/.local/bin/claude` にある環境や、Homebrew cask と古い自作スクリプトが併存する環境が該当する）。どちらにも見つからない場合と、インストール方法を判別できない場合は、公式ドキュメントの URL と方法別の削除コマンドを表示する。削除に成功したあとも `claude` コマンドが見つかる場合は、別のインストールが残っている可能性を警告する。確認プロンプトの待機中に `claude` コマンドが見つからなくなった場合は、インストールされていないと表示して残りの処理を続ける
  - Git Bash では、公式手順に記載のない `%LOCALAPPDATA%\Programs\claude` の再帰削除をやめ、`%USERPROFILE%\.local\bin\claude.exe` と `%USERPROFILE%\.local\share\claude` を対象にした。旧配置にある CLI は自動削除されず、手動の手順が表示される。Git Bash の分岐は実機では未検証で、テストは `_IS_MSYS` を立てた擬似環境での確認にとどまる
  - 設定とセッション履歴（`~/.claude`、`~/.claude.json`）は従来どおり CLI の削除では触らず、削除後にその旨を表示する。確認プロンプトの数と順序、未入力（EOF）を「残す」として扱う点は変えていない
  - **回帰テスト**: `tests/unit/test-uninstall.sh` に、使い捨ての HOME とスタブの `claude` / `npm` / `brew` で CLI 削除プロンプト以降の経路を確かめる検証を 20 件追加した（ネイティブ版の既定配置、カスタムランチャー、symlink のデータディレクトリ、symlink の親ディレクトリ、symlink の `~/.local/bin`、既定以外の場所への配置、判別不能、npm、Homebrew cask 2 種、`~/.local/bin/claude` に既定配置以外のランチャーがある状態の npm 版と Homebrew cask、npm・Homebrew・ネイティブ版それぞれの削除失敗が完了ではなく失敗として表示されること、n と EOF での辞退、プロンプト待機中に `claude` が削除された場合、削除関数が空・相対・HOME 外のパスと、検出後に symlink へ差し替えられた `~/.local/bin` を拒否すること、Git Bash 分岐の擬似環境）。修正前のコードでは 20 件中 18 件が失敗する（辞退の 2 件は従来から通る）。`tests/unit/test-codex-setup.sh` には、同梱スクリプトがコマンド位置で呼ぶ `claude <語>` / `_claude_cli <語>` の第 1 階層が、現在使っている `plugin` / `mcp` 以外でないことの静的検査を追加した。修正前のコードでは `uninstall.sh` の 3 箇所を検出する
  - **既存インストールへの影響**: 以前に y を選んでランチャーだけが削除された環境には `~/.local/share/claude` が残っている場合がある。不要なら `rm -rf ~/.local/share/claude` で削除できる。今後ネイティブ版で y を選ぶと、これまで残っていた `~/.local/share/claude`（ダウンロード済みの全バージョン）も削除される


## [0.78.2] - 2026-10-06

### Fixed
- **macOS の対話インストールでプラグインマーケットプレイスの追加とプラグインのインストールが失敗する問題を修正**: `install.sh` は `curl | bash` でもウィザードが入力を受け取れるように `setup.sh` の stdin を `/dev/tty` へ付け替えて起動する。ネイティブ版 Claude Code CLI（Bun でビルドされたバイナリ）はこの stdin を kqueue で監視しようとするが、macOS の kqueue は `/dev/tty` という別名デバイスを受け付けないため、`claude plugin marketplace add` / `claude plugin list` / `claude plugin install` が `error: EINVAL: invalid argument, kqueue` で異常終了していた。その結果、新規 Mac では `claude-plugins-official`（Full プロファイルでは `anthropic-agent-skills` も）の追加失敗に続いて「Could not refresh installed plugins after marketplace setup」が表示され、既定プラグインが 1 つも入らなかった。この失敗で `install_selected_plugins` が非 0 を返すため、後続の Codex Plugin セットアップ（有効時）と Claude CLI の最終確認も実行されずに終了していた。stdin が `/dev/null` の場合や、`/dev/tty` ではなく実際の pty デバイスの場合は発生しないため、`bash setup.sh` を直接実行した場合や非対話インストールでは再現しない
  - キットから実行する `claude plugin` / `claude mcp` / `claude --version` の呼び出し（`setup.sh` のプラグイン導入、`lib/codex-setup.sh` の Codex プラグイン導入とレガシー MCP 削除、`lib/deploy.sh` のバージョン取得、`uninstall.sh` の Codex 後片付け）を、すべて stdin を `/dev/null` にして実行するよう変更した。`setup.sh` と `lib/codex-setup.sh` の呼び出しは新設の `_claude_cli()` を経由させ、`lib/deploy.sh` のバージョン取得と、自己完結が必要な `uninstall.sh` はリダイレクトを直接書いている。これらのサブコマンドは入力を読まないため挙動は変わらない。`uninstall.sh` の確認プロンプトは従来どおり利用者の入力を読む
  - **回帰テスト**: `tests/unit/test-codex-setup.sh` に、`_claude_cli` が呼び出し元の stdin を引き継がないことの検証と、同梱スクリプト内の `claude plugin|mcp|--version` 呼び出しが `_claude_cli` か `</dev/null` を経由していることの静的検査を追加した。修正前のコードでは静的検査が 13 箇所を検出する
  - **既存インストールへの影響**: 一度失敗した環境は、更新後に `install.sh` を再実行する（更新モードで全プラグインの再導入を試みる）か、Claude Code 内で `/plugin marketplace add anthropics/claude-plugins-official` などを実行すれば復旧できる

## [0.78.1] - 2026-09-08

`web-content-extraction` skill の `@xmldom/xmldom` 脆弱性を解消（Dependabot alert #26）。

### Security
- **`@xmldom/xmldom` を脆弱性修正版へ更新（Dependabot #26）**: `defuddle@0.19.1` → `mathml-to-latex@1.8.0`（defuddle の optionalDependencies）経由の推移依存を 0.9.10 → 0.9.12 に更新（`mathml-to-latex` の `^0.9.10` 範囲内で lockfile のみ更新、`package.json` は変更なし）。GHSA-6gmq-8vp8-gcm6（Medium — `requireWellFormed` シリアライズ時に不正な `EntityReference.nodeName` を経由した XML フラグメント注入、影響範囲 `>=0.9.0 <=0.9.11`）を解消。本 skill が到達するのは `mathml-to-latex` が MathML の解析に使う `DOMParser` だけで、この advisory の対象である `XMLSerializer` は呼ばれないため実行経路そのものには該当しない。一方、同じ 0.9.12 には `DOMParser.parseFromString` から到達できる parser 側の DoS 修正（GHSA-965w-775f-mr7g: namespace 宣言の二次的メモリ増、GHSA-8344-3jmq-59r6: 重複属性 dedup の O(M²)、RAWTEXT 終了タグ欠落時の出力増幅など。upstream release notes 記載の repository advisory 計 11 件で、GitHub の global advisory DB にはまだ未登録）が含まれており、攻撃者由来の任意 Web ページの MathML を解析する本 skill の経路にはこちらが直接関係する
- `npm audit` を 0 件にし、skill 自身のテスト（node `--test` 47 件）と `npm ci` 整合を確認済み。`@xmldom/xmldom` は `update-deps.mjs` の直接対象ではなく `defuddle` 更新時に推移的にしか追従しないため、キット同梱の lockfile は advisory 対応として手動で更新した
- **既存インストールへの取り込み範囲**: fresh install と、`web-content-update` フックが一度も走っていない（deploy 時の lockfile が snapshot と一致する）インストールは `setup.sh --update` / 自動アップデートで 0.9.12 になる。フックが一度でも走ったインストールでは lockfile の `.packages` が runtime 所有として保持される（`lib/update.sh` の package pair merge）ため、更新後も 0.9.10 のまま残る。その場合は `cd ~/.claude/skills/web-content-extraction && npm update @xmldom/xmldom` で手動更新できる（`mathml-to-latex` の `^0.9.10` 範囲内なので `package.json` は変わらず、以後のアップデートでも保持される）。MDM 管理下は runtime bundle の再配布で更新される
- **MDM runtime bundle の期待 SHA256 ピンを更新**: `package-lock.json` の更新に伴い、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待 lock ハッシュを `e235f673…` → `ddace3fb…` へ更新（`package.json` は不変のため package ハッシュ `711c13b0…` は変わらない）。**MDM 配布環境は新しいバンドルパス（`711c13b0…-ddace3fb…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される。v0.75.2 と同じ経路）

## [0.78.0] - 2026-09-07

### Added
- **Bash 優先指示の解除フック `native-file-tools` を追加（Standard / Full 既定有効）**: Claude Code 2.1.261 は auto / bypassPermissions モードのセッションに「ファイルの読み書きは Read/Edit/Write ではなく cat / sed / heredoc で行え」という指示を注入する（バイナリ内の未文書化 feature flag `CLAUDE_CODE_THRIFTY_SONIC`。Fable 5.1 系モデルでは強制有効、Opus 5 は GrowthBook のコホート配信、それ以外のモデルは既定で無効だが、サーバー配信の clientData やモデル別 capability からも強制され得る条件式になっている）。この状態ではモデルが Read/Edit/Write をほぼ使わないため、キットの `PostToolUse` `Edit|Write`（prettier-hooks / biome-hooks）、`PreToolUse` `Write`（doc-blocker）、`PostToolUse` `Write`（doc-size-guard）が発火せず、`paths:` 付き Rules とサブディレクトリの CLAUDE.md も読み込まれず、native checkpoint / rewind の追跡対象にもならない。新フックは `settings.json` の `env` に `CLAUDE_CODE_THRIFTY_SONIC="0"` を入れて指示の注入を解除する
  - **実 CLI で再現・修正確認済み**: Claude Code 2.1.261 / claude-fable-5-1 / `--permission-mode auto` / `--setting-sources project`（利用者のグローバル設定・プラグイン・MCP を読み込まない隔離）で、同一の合成リポジトリと課題を新規セッションで比較した。フラグ未指定では 3 セッション中 3 セッションがツール呼び出しを Bash のみで済ませ、Biome 整形なし・doc-blocker の確認なし・doc-size-guard の警告なし・`InstructionsLoaded` イベントは session_start の 2 件のみ（paths Rules / nested CLAUDE.md の遅延ロードなし）。`env.CLAUDE_CODE_THRIFTY_SONIC="0"` では 3 セッション中 3 セッションが Read / Write を使い、Biome 整形・doc-blocker の `ask`・doc-size-guard の警告・`path_glob_match` / `nested_traversal` のロードがすべて観測された。トランスクリプトに永続化される `auto_mode` attachment の `bashFirst` 値（true / 消失）でも指示の有無を直接確認した。キットが生成した `settings.json` をそのまま使った検証でも同じ結果を得た
  - **保証範囲と残る制約**: 復元されるのは通常のツール選択であって、Bash の使用が禁止されるわけではない。利用者が「Bash で編集して」と指示した対照ケースでは、フラグを入れても Bash のみで編集され、フック・paths Rules は従来どおり発火しない。auto / bypassPermissions 以外のモードでは元々この指示は注入されない（バイナリの条件式が他モードで即座に空を返す。`acceptEdits` は `"1"` を入れても注入されないことを実測で確認、`default` / `plan` は条件式からの判断で実測はしていない）。doc-blocker / doc-size-guard が Edit に反応しない点は従来からの制限で、今回の対象外
  - **配布形態**: `agent-teams` / `no-flicker` と同じ env-only feature（`features/native-file-tools/hooks.json`）。`ENABLE_NATIVE_FILE_TOOLS` をレジストリ・profiles・wizard（フック選択の `native-tools` トークン、確認画面、非対話デフォルト）・MDM の許可キーに登録した。Standard / Full は既定 `true`、Minimal は `false`。既存インストールは `setup.sh --update` / 自動アップデートでプロファイル既定を受け取り、custom プロファイルは agent-teams と同じく `true` で補完する。`~/.claude-starter-kit.conf` に明示的に書かれた値は上書きしない。Claude Code 側でフラグが撤去された場合はフラグメントからキーを外すだけでよく、次回アップデートの 3-way merge がこのキーを変更していない利用者の `settings.json` から除去する（#120 の effortLevel 撤去と同じ kit-removed 経路。自分で値を変更していた利用者の値は従来どおり保持され、残っても未知の env は Claude Code に無視される）
  - **回帰テスト**: `tests/unit/test-native-file-tools.sh`（Standard / Full の生成 `settings.json` に env キーが入ること、Minimal と明示 `false` では入らないこと、更新経路でのプロファイル既定補完と明示値の保持、`--hooks` トークン）。修正前のコードでは 17 件中 15 件が失敗する
  - **実 CLI 検証ハーネスを同梱（CI 非連動）**: `tests/manual/bash-first-steer/` に合成 fixture 生成・ケース実行・集計スクリプトと期待結果表を置いた。モデルを実際に呼ぶため通常 CI には組み込まない。キット生成の `settings.json` をそのまま検証するモードでは、実環境の `~/.claude/hooks/` を動かしてしまう `SessionStart` / `SessionEnd` フック（auto-update・web-content-update・機能レコメンド）を含むファイルを拒否する

### Changed
- **README のセキュリティ機能・native rewind の説明を実測に合わせて修正**: security-guidance の「編集時」パターン警告は Edit / Write ツール経由の変更にだけ働き、Bash 経由の変更はターン終了時の git diff レビューとコミット時レビューで拾うことを明記した（導入版 2.0.7 の `hooks.json` / `security_reminder_hook.py` で確認）。コンパクト前スナップショットの説明と `commands/checkpoint.md` に、native rewind はファイル編集ツール（Edit / Write / NotebookEdit）による変更しか復元しない（公式ドキュメント「Checkpointing」の Limitations）ことを追記した
- 後発キーのデフォルト補完（agent-teams / native-file-tools）を `wizard/registry.sh` の `_fill_late_feature_defaults` に集約し、更新経路（`_restore_config_from_manifest`）・非対話 fresh install（`_fill_noninteractive_defaults`）・対話ウィザードの保存設定再利用（`fill_missing_profile_defaults`）から呼ぶようにした

### Fixed
- **custom プロファイルで `setup.sh` を直接再実行し保存設定を再利用すると、agent-teams（と今回の native-file-tools）の env が配布されない問題を修正**: 対話ウィザードの「保存された設定を再利用する」分岐は `fill_missing_profile_defaults` でプロファイル conf を読むだけで、conf を持たない custom プロファイルでは後発キーが空のままになり、`_feature_deploy_enabled` が無効扱いして env フラグメントを出力していなかった（#138 の修正は `setup.sh --update` 経路のみを対象にしていた）。`install.sh` 経由の再実行は常に `--update` が付くため影響せず、README が案内する「リポジトリ更新後に `./setup.sh` を再実行」の手順でのみ発生する。`fill_missing_profile_defaults` からも `_fill_late_feature_defaults` を呼ぶようにし、回帰テストを追加した。保存済みの明示的な `false` は引き続き保持される

## [0.77.1] - 2026-08-31

### Fixed
- **binding を持たない manifest で SessionStart の通知が無音になる問題を修正（#166）**: `check-pending.sh` の `_load_manifest_binding` は、runtime binding の有無を `jq -cse` の結果で判定していた。「binding なし」を表すセンチネルは `null` だが、`jq -e` は最後の出力が `null` のとき終了コード 1 を返す。このため binding を持たない manifest は常に「不正な manifest」と分類され、`_MANIFEST_BINDING_STATE` が `legacy` ではなく `invalid` になっていた。下流の `_resolve_kit_repo` が失敗して `KIT_REPO` が解決されず、カタログを読めないまま hook が exit 0 で終了するため、**新機能・新プラグインの通知が何の表示もなく抑止されていた**
  - 対象は `~/.claude/.starter-kit-manifest.json` が存在し、かつ `kit_repo` / `config_file` を持たないインストール。`write_manifest` は MDM 環境で `policy_sha256` 形式を出力するため MDM 管理下の環境が該当し、binding 導入前の古い manifest も同様。`~/.claude-starter-kit.conf` に有効な `KIT_REPO` があっても、既定のチェックアウトが存在しても使われなかった
  - `-e` を外して修正した。`null` は正常なセンチネルであって失敗ではない。部分的な binding と壊れた manifest は引き続き `error()` 経由で非ゼロ終了するため、**fail-closed の挙動は変わらない**。同じフィルタを持つ `wizard/runtime-binding.sh` は元から `-e` なしで、そちらが意図した形だった
  - 回帰テストを 3 件追加した（MDM 形式 manifest / 旧 v1 manifest で通知が出ること、壊れた manifest では引き続き出ないこと）。既存のテストは manifest を作らない経路と完全な binding・部分的な binding しか通っておらず、「manifest はあるが binding が無い」ケースが未検査だった

## [0.77.0] - 2026-08-31

### Fixed
- **非対話更新で kit の hook エントリが重複しなくなった（#163）**: `_merge_arrays_3way` は配列要素を**完全一致**で比較していた。キット側がエントリを変更すると（`matcher` の変更、`async` / `asyncTimeout` の追加）、live 側の旧世代が snapshot のどの要素とも一致しなくなり「ユーザーが追加した要素」に分類され、`$n + $ua` の**無条件連結**でキットの新エントリと並べて残されていた。結果として同じ hook が二重に登録される（コマンド自体の改名は identity ごと変わる別クラスで、従来どおり `_strip_retired_hook_entries` が対象コマンドを掃除する）
  - **一度発生すると解消しなかった**: `_update_phase_snapshot` は settings.json の snapshot に「マージ結果ではなくキットが生成した版」を保存する（利用者の変更を黙って上書きしないための意図的な設計）。stale エントリは snapshot に入らないため、以降の更新でも毎回「ユーザー追加」と分類され続けていた
  - **判定を identity ベースにした**: hook エントリは `hooks[].command` の集合を論理的な登録単位とみなす。この identity が snapshot と新キットの両方に存在する要素は「キットが変更した既存エントリ」であり、ユーザー追加ではないと判断してキット版を採用する。kit-removed 側にも同じ判定を適用し、identity が新キットに残っている snapshot 要素（＝キットが「変更」したエントリ）を「キットが削除したエントリ」として復活させない。identity が snapshot に無い要素（利用者独自の hook）は従来どおり保持され、identity が新キットからも消えた要素は従来どおり kit-removed として扱われる
  - **既存の壊れた環境は次回の更新で自動的に解消される**。手作業での `settings.json` 編集は不要。3-way マージは snapshot・現行・新キットがすべて異なるときにしか走らないため、マージだけでは「キットが該当配列を次に変更する更新」まで重複が残る。これを埋めるため、更新のたびにマージ後の settings.json をキット生成版と突き合わせ、キットの現行エントリと並んで残っている旧世代（同じ command 集合で内容が異なり、かつキット現行版が同じ配列に存在するもの）を取り除く `_strip_superseded_kit_hook_generations` を追加した。対話・非対話のどちらの更新経路でも実行される
  - 重複が**発生**するのは `_MERGE_INTERACTIVE` が false の経路（auto-update hook 経由の更新、`--non-interactive`、`install.sh` の `--update`）のみ。`/update-kit` と対話的な再実行は配列まるごと置換の経路を通るため該当しない
- **配列マージがキットの並び順を保持するようになった**: 重複排除に使っていた `unique` は配列を**ソート**する。`.hooks.PreToolUse` は配列順に実行され、`lib/features.sh` は safety-net が先頭であることを要求している（`lib/deploy.sh` がビルド時に FATAL で検査）。しかしこの検査はビルド時の `_FEATURE_ORDER` のみを見ており、更新時のマージは通らない。実測で、コマンド文字列が `cc-safety-net` より辞書順で前に来るユーザー hook（例: `!` 始まり）が index 0 を奪うことを確認した。順序を保つ重複排除に置き換えた

### Changed
- **`permissions.allow` / `deny` などの文字列配列の並び順が変わる**: 上記の重複排除の変更により、非対話更新後の配列はアルファベット順ではなく「キットの順序 → ユーザー追加分」の順になる。要素の集合は変わらず、権限判定の挙動にも影響はないが、更新後の `settings.json` の差分としては見える
- **キット所有の hook エントリを利用者が直接編集していた場合、キットが該当エントリを変更する更新の時点でキット版に戻るようになった**: 従来は新旧が両方残って同じ hook が二重に登録されていた。単一の登録として扱う以上どちらかを選ぶ必要があり、キット管理下のエントリはキット版を正とする。キット版を残したまま同じコマンド（`hooks[].command` の集合が一致するエントリ）を別の matcher で**追加登録**していた場合は、更新のたびに世代掃除の対象となりキット版 1 件に統合される。利用者独自のコマンドを持つ hook は影響を受けない

## [0.76.2] - 2026-08-31

### Fixed
- **新規プラグインの追加確認が、質問を表示しないまま入力待ちで止まる問題を修正**: 対話更新でカタログに追加されたプラグインを 1 件ずつ確認する `_offer_new_plugins_interactive` が、`read -r -p "..." reply < /dev/tty 2>/dev/null` の形で質問していた。`read -p` はプロンプトを stderr に書くため、端末を開けなかった場合に備えて付けていた `2>/dev/null` が質問文そのものを破棄していた。画面にはプラグイン一覧だけが出て入力待ちで停止するため停止しているように見え、先に進めるために押した Enter は空回答として `DISMISSED_PLUGINS` に記録される。既定は No で、一度断った項目は再提示されない設計のため、質問を一度も見ないまま該当プラグインが恒久的に拒否されていた。キットの他の対話プロンプト（`lib/deploy.sh` / `lib/merge.sh`）と同じ形に揃え、`printf ... >&2` で質問を出力してから `-p` なしの `read` を実行するようにした
  - **既に拒否記録が残っている環境の復旧**: `~/.claude-starter-kit.conf` の `DISMISSED_PLUGINS` と `KNOWN_PLUGINS` の両方から該当エントリを削除すると、次回の対話更新で再度提示される。`_compute_new_plugins` は SELECTED / DISMISSED / KNOWN のいずれかに含まれる項目を除外するため、`DISMISSED_PLUGINS` だけを消しても再提示されない。Claude Code 内で `/plugin install <name>@<marketplace>` を直接実行する方法も従来どおり使える
- **プラグイン一覧に `\033[1m` が制御文字列のまま表示される問題を修正**: 同じ関数がプラグイン名を `printf "  %s%s%s%s\n" "${BOLD:-}" ...` と出力していた。`BOLD` / `NC` はエスケープシーケンスをバックスラッシュ表記の文字列として保持しており、printf が解釈するのは書式文字列に含まれる場合だけなので、`%s` の引数として渡すと画面にそのまま出る。色出力が有効な端末で発生する（`lib/colors.sh` は stdout が端末のときのみ色を設定するため、リダイレクト時は空文字列になり影響しない）。`lib/colors.sh` の他の出力と同じく書式文字列側に置くよう変更した
- 上記 2 点の回帰テストを `tests/unit/test-plugin-adoption.sh` に追加した。修正前のコードでは 2 件とも失敗する

## [0.76.1] - 2026-08-31

### Fixed
- **auto-update の hook が登録済みでも「自動更新は無効です」と誤警告される問題を修正（#161）**: 稼働確認 `_check_auto_update_health` が `jq -e '.hooks.SessionStart[]?.hooks[]?.command | contains("auto-update")'` で判定していた。このフィルタは hook 1 件につき 1 出力を出し、`jq -e` は**最後の出力**だけで終了コードを決めるため、`auto-update` より後ろに別の SessionStart hook が登録されていると最後が `false` になり未登録と判定されていた。`_FEATURE_ORDER` は `feature-recommendation` を末尾に置き、`_feature_deploy_enabled` は非 MDM では `ENABLE_FEATURE_RECOMMENDATION` の値によらず常に配備するため、Standard / Full の通常環境ではこの誤警告を回避する設定が存在しなかった。`any(GEN; COND)` で単一の真偽値に畳み込む形に変更した（`_strip_retired_hook_entries` と同じイディオム）。機能自体は正常に動作しており、変わるのは表示のみ
  - **`setup.sh --update` だけでなく新規インストールでも発生していた**: 呼び出し箇所は `lib/update.sh`（更新完了時）と `setup.sh`（`setup_finalize`）の 2 つ。イシュー本文は更新時のみと記載していたが、Standard / Full の新規インストール完了時にも同じ誤警告が出ていた。`--dry-run` は `_update_report` が早期 return するため影響しない
  - **SessionEnd 側の同型の不具合もあわせて修正**: 隣接する SessionEnd 判定も同じ形だった。現状 SessionEnd hook を登録する feature は auto-update だけなので顕在化していなかったが、2 つ目が追加された時点で同じ誤判定になる
  - **`command` を持たない hook エントリで誤判定していた点も修正**: `null | contains(...)` は jq をエラー終了（exit 5）させ、終了コードを捨てている以上「未登録」と区別できなかった。`type == "string"` ガードを追加した
- **判定できなかった状態を「有効」と報告しなくなった**: jq が無い場合のフォールバックは `grep -q '"SessionStart"'` と `grep -q "auto-update"` をファイル全体に対して独立に評価しており、SessionEnd にしか auto-update が無い場合でも両方登録済みと判定していた（#161 の誤警告とは逆方向の誤り）。jq は前提ツールでこの分岐は実質到達しないため、フォールバックを削除し、判定不能時は警告も「有効です」の表示も行わないようにした。settings.json が読めない・壊れている場合も同様に扱う
- `_check_auto_update_health` の回帰テスト 8 件を `tests/unit/test-auto-update.sh` に追加した。修正前のコードでは 4 件が失敗する

## [0.76.0] - 2026-08-24

### Added
- **日本語業務文書の品質基準スキル `cloudnative-writing-baseline` を同梱**: 日本語の業務文書（提案書・報告・議事録・メール・Slack 投稿・要約のほか、PR 説明・Issue コメント・CHANGELOG・README などの開発文書）を作成・修正・要約・レビューするときに、事実を作らない・確度を変えない・事実と推論を混同しない・元情報の意味を変えない、という意味品質の下限を守らせる規範スキル。`INSTALL_SKILLS=true`（Standard / Full）で `~/.claude/skills/cloudnative-writing-baseline/SKILL.md` として配布され、本文（約 280 行）を自動で読み込むかは description / when_to_use をもとに Claude が判断し、`/cloudnative-writing-baseline` で明示的にも呼び出せる。常時ロードされるのはスキル一覧に載る description + when_to_use（合計約 260 字）で、`rules/` や CLAUDE.md には手を入れていない
  - **校正ツールではない**: 誤字脱字・表記ゆれ・敬語の正誤や、一文一行・太字・脚注などの組版規則は設計上の対象外。媒体固有・用途固有のスキルと併用する前提で、書式・文体はそれらを優先する
  - **出自とライセンス**: CloudNative Inc. が社内運用していた同名スキル v1.0.0（社内新規作成・外部 Skill の収録なし）を権利者として MIT で公開したもの。本文は社内版と byte 同一で、frontmatter のみ変更した（`license: MIT`、description から社名を除去、キット CI が要求する `when_to_use` を追加）。社内版の README / CHANGELOG（社内利用前提の記述）は同梱しない。以後はこのリポジトリを正とし、社内配布物はここから生成する
  - **既存ユーザーへの影響**: `setup.sh --update` で新規ファイルとして配置される。同じパスに手動で設置済みのファイルがある場合、snapshot 基準がないため初回アップデートでキット版に置き換わる（2 回目以降は通常の 3-way マージ）。English 環境にも同梱されるが、description / when_to_use を日本語の業務文書に限定しているため英語の文書では通常発火しない（言語で機械的に制御する仕組みはない）
  - README.md / README.en.md にスキルの説明を追加し、スキル数を 12 → 13 に更新

## [0.75.3] - 2026-08-21

### Fixed
- **`web-content-update` の機能説明から欠けていた `undici` を追加**: `features/web-content-update/feature.json` の `description` が自動更新対象を `(defuddle/jsdom/pdfjs-dist)` と説明したままだった。`undici` は v0.73.0 で `update-deps.mjs` の `TARGETS` に追加され、同バージョンで README.md / README.en.md / SKILL.md は更新されたが、この 1 ファイルだけ取り残されていた。この文字列は feature recommendation の SessionStart 通知（`check-pending.sh` が `displayName` / `description` を読む）でユーザーに提示されるため、opt-in を検討する時点で実際の更新対象を誤って伝えていた。動作の変更はなく、説明文のみの修正

## [0.75.2] - 2026-08-20

`web-content-extraction` skill の `undici` / `pdfjs-dist` 脆弱性を解消（Wiz `main` ブランチスキャン #147）。

### Security
- **`undici` を脆弱性修正版へ更新（#147）**: 直接依存を `^8.7.0` → `^8.10.0`（解決 8.7.0 → 8.10.0）、`jsdom` 経由の推移依存を 7.28.0 → 7.29.0（`jsdom@29.1.1` の `undici@^7.25.0` 範囲内）に更新。修正境界はいずれも 8.9.0 / 7.29.0。解消した advisory: GHSA-4cwx-7wf7-3272（High — 縮退した `private` キャッシュディレクティブによるユーザー間情報漏えい / パース時クラッシュ）、GHSA-8xcm-r25x-g524（retry interceptor 経由の下流レスポンスの脱同期 — 別リクエストのレスポンスが返りうる、CWE-444）、GHSA-m8rv-5g2x-5cg5（blob 様 body の `type` プロパティ経由 CRLF インジェクション）、GHSA-jr45-8vmc-qm54（Cache-Control ディレクティブの `=` 周り空白によるユーザー間情報漏えい）、GHSA-v3r7-h72x-cjcm（未サニタイズ `domain` / 未パース `setCookie` による Cookie 属性インジェクション）
- **`pdfjs-dist` を脆弱性修正版へ更新（#147）**: `^6.0.227` → `^6.2.108`（解決 6.0.227 → 6.2.108）。GHSA-hq66-cqwq-w95j（High — 悪意ある PDF を開いた際の任意 JavaScript 実行、影響範囲 `>=5.6.83 <6.2.108`）を解消。本 skill は viewer / `enableScripting` を使わず `getDocument()` + `getTextContent()` のみ（`isEvalSupported: false`）で抽出するため本 advisory の実行経路そのものには該当しないが、攻撃者由来の任意 PDF をパースする以上パーサ層は最新に保つ
- 上記により `npm audit` を 0 件にした。両パッケージとも v0.73.0 以降は `update-deps.mjs` の自動更新対象（defuddle / jsdom / pdfjs-dist / undici）だが、それを起動する `web-content-update` フックは Full プロファイルのみ既定有効（Standard 以下は opt-in、MDM 管理下は常に無効）なので、キット同梱の lockfile は advisory 対応として手動で先行更新した。skill 自身のテスト（node `--test` 47 件）と `npm ci` 整合を確認済み

### Changed
- **MDM runtime bundle の期待 SHA256 ピンを更新**: `package.json` / `package-lock.json` の更新に伴い、`lib/deploy.sh`・`mdm/detect-mdm.sh`・`mdm/install-mdm.sh`・`docs/mdm/README.md`・関連テストの期待ハッシュとバンドルパスを新しいダイジェストへ更新。**MDM 配布環境は新しいバンドルパス（`711c13b0…-e235f673…`）で root-owned runtime bundle を再ビルド・再配布する必要がある**（旧バンドルは検証で拒否される）

## [0.75.1] - 2026-07-26

### Fixed
- **アンインストール時に security-guidance のローカルデータを選択削除できるように修正**: キットが導入する `security-guidance` は、Python 仮想環境（`agent-sdk-venv` / `agent-sdk-libs`）、セッション state、ログ、bootstrap sentinel を既定で `~/.claude/security/` に作成する。アンインストール時にサイズと削除確認を表示し、承諾された場合だけこれら既知の plugin-owned leaf を削除する。プラグイン本体は残るため既定は「残す」で、`read` が EOF になる自動実行でも削除しない。無条件削除の `cleanup_paths` には含めない。
  - **共有ディレクトリ全体を削除しない**: `~/.claude/security/` 配下でも、既知の名前に一致しないファイル・ディレクトリ・symlink・特殊 inode は保持する。選択削除後の `security` 自体は空の場合だけ取り除く。`SECURITY_WARNINGS_STATE_DIR` / `CLAUDE_CONFIG_DIR` で既定場所以外へ移されたデータは対象外。
  - **削除権限を durable な導入元記録へ限定**: 厳格なローカル provenance marker 内で導入 intent と postcondition 検証済み state を分離し、trusted な導入前一覧で exact user-scope ID の不在を確認してから install が成功し、導入前の全 ID/scope entry を保持したまま対象 user-scope ID が追加された場合だけ削除権限にする。依存 plugin 等の追加 entry は許容するが、provenance には対象 ID だけを記録する。未検証の intent は権限にせず、アンインストールは exact な `security-guidance@claude-plugins-official` が確定済みまたは最終 commit 待ちの verified state にある場合だけ削除を提示する。fresh / update の別や旧 manifest の profile・plugin 一覧にかかわらず、導入前から存在したプラグインは暗黙に取り込まず、そのローカルデータには削除を提示しない。検証後の最終 marker commit が一時的に失敗した場合は、後続 setup が再 install せず commit だけを再試行する。
  - **確認待ちをまたぐ inode 交換を拒否**: `~/.claude`、`security`、再帰削除する2つの SDK ディレクトリを物理 path と device/inode に束縛し、承諾後に再検証する。symlink 化や同じ文字列 path への別ディレクトリ差替えを検知した場合は削除せず、provenance marker と manifest を残して再試行可能にする。アンインストール終盤の marker と manifest の退役も一体化し、manifest の削除前に失敗した場合は marker を復元して両方を次回再試行用に保持する。

## [0.75.0] - 2026-07-26

### Added
- **アップデートでカタログに追加されたプラグインを取り込めるようにした**: これまで `setup.sh --update`（`/update-kit`・ワンライナー再実行を含む）は `SELECTED_PLUGINS` をマニフェストからそのまま復元するだけで、`config/plugins.json` に後から追加されたプラグインが既存インストールへ一切届かなかった。この復元は「ユーザーが明示的に外した選択を上書きしない」ための意図的な仕様なので、その原則を保ったまま**プロファイル既定の新規追加分だけを提示する**機構を追加した。対話的なアップデートでは 1 件ずつ確認（既定は「いいえ」）し、承諾したものだけを導入する。非対話（auto-update フック・CI）や端末が読めない場合は**何も導入せず SessionStart の通知のみ**を残す。dry-run は外部操作を行わず、シミュレーション結果を終了時に破棄する。
  - **記録はユーザーが実際に答えられたときだけ前進する**: `ENABLE_AUTO_UPDATE` は standard / full で既定有効であり、その auto-update フックは `setup.sh --update --non-interactive` を実行する。ここで既知カタログを前進させると提示がバックグラウンドで消費され、後から手動アップデートしても差分が空になり二度と尋ねられない。非対話では記録を進めないことで、次の対話的アップデートで必ず提示されるようにしている。
  - **一度きりの追い付き**: 本機構より前に導入された環境には `KNOWN_PLUGINS` が存在しない。この不在を「追い付きが必要」の目印として扱い、プロファイル既定のうち未導入のものを一度だけ提示する。これが、既に配布済みだったプラグイン（`claude-security` など）が既存ユーザーへ届く唯一の経路になる。辞退した内容は `DISMISSED_PLUGINS` に記録され、同じ問いが繰り返されることはない。
  - **比較の単位はカタログ全体ではなくプロファイル既定集合**: 既存プラグインの `profiles` に新しいプロファイルが追加された場合も、そのプロファイルにとっては新規として検出される。エントリの表記は `_compute_selected_plugins` と同じ規則で修飾するため（名前衝突時・非公式マーケットプレイス時は `name@marketplace`）、`document-skills` のような既存の修飾済みエントリが毎回「新規」と誤検出されることはない。
  - **状態はマニフェストではなく `~/.claude-starter-kit.conf` に置く**: MDM はマニフェストを「キー完全一致集合 + バイト単位の完全一致 + SHA256」の 3 層で検証しており、キーを 1 つ追加するだけで MDM のインストール自体がハード失敗する。`save_config` は `if ! _deploy_mdm_managed` の内側でしか呼ばれないため、conf に置くことで MDM のマニフェストは完全に不変のままとなる。
  - SessionStart の通知は既存の `.starter-kit-pending-features.json` に `plugins` キーとして相乗りする（新規ファイルを作らないので後始末の経路は増えない）。通常環境では feature recommendation を無効にしていても共有 reader だけを配備し、機能候補は生成せずプラグイン候補だけを通知できる。MDM は従来どおり明示フラグに従う。

### Fixed
- **`/update-kit` がプラグインの新規提示に対応（マージブロッカー）**: 通知が案内する `/update-kit` は `.features` しか処理しておらず、プラグインだけが残った pending では提示されないまま `pending-features.json` を削除しうる経路があった（Claude Code の Bash ツールには制御端末が無く `setup.sh` 側は対話提示できないため、この経路が唯一の対話導線になる）。`commands/update-kit.md` を `.plugins` の提示・`SELECTED_PLUGINS`／`DISMISSED_PLUGINS` 更新・`/reload-plugins` 案内に対応させ、ファイル削除は features / plugins の**双方が空のときだけ**に修正した。（レビュー指摘 F7）
- **プロンプト途中で端末が切れても回答済みを再通知しない**: 複数プラグインの提示中に EOF が起きると、既に回答済みのものまで含めて元の一覧を通知に書き戻していた。EOF 時に未回答集合を再計算するようにした（回答は既に `SELECTED_PLUGINS`／`DISMISSED_PLUGINS` に記録済み）。（F8）
- **名前衝突が起きても既知プラグインを再提示しない**: 公式マーケットプレイスのみだった名前が別マーケットプレイスにも現れて衝突すると、既定表記が `name@claude-plugins-official` に変わり、`KNOWN_PLUGINS` に bare 名で記録済みのものが「新規」と誤検出されていた。比較を正規化（公式は bare 名に畳む）して解消した。（F9）
- **新規インストールの初回アップデートで既定プラグインを誤提示しない**: fresh/reconfigure で `KNOWN_PLUGINS` を初期化していなかったため、fresh ウィザードで既定プラグインを明示的に外すと、初回アップデートで「機構導入前の旧環境」と誤判定して再提示していた。fresh の確定時にその時点のプロファイル既定集合を `KNOWN_PLUGINS` として記録するようにした。（F10）
- **feature recommendation を無効にしてもプラグイン通知を失わない**: 通常環境では共有 SessionStart reader を配備し、機能候補の生成だけを無効のまま保つことで、非対話 update が残したプラグイン候補を通知できるようにした。MDM の配備面は従来どおり明示フラグに従う。（F11）
- **導入時にマーケットプレイスの指定を落とさない**: `claude plugin install` は特定マーケットプレイスを選ぶのに `name@marketplace` 記法しか持たない（bare 名だと先に登録されたマーケットプレイスが黙って優先される）。hint／導入済み判定／install の argv／dry-run ログのすべてで完全修飾名を保持するようにし、`_claude_plugin_list_has`（`lib/codex-setup.sh` と `uninstall.sh` の両コピー）を marketplace 対応にした。bare 名は従来どおり動作する。（F12）
- **dry-run のプラグイン表示を実経路と一致させた**: fresh/reconfigure では導入済み一覧の取得に成功した場合だけその結果を信頼し、既に導入済みのプラグインを外部操作として表示しない。取得失敗時は部分出力を捨てて未導入扱いとし、update は従来どおり選択済み全件の更新を表示する。まだ同意されていない新規候補は pending 通知だけを示し、install の `[WOULD RUN]` には含めない。
- **旧設定からのプラグイン承諾で既存選択を失わない**: `/update-kit` で `SELECTED_PLUGINS` 行が無い旧 conf を扱う場合は、現在の manifest に記録された選択を初期値として新しい行を作り、承諾した候補だけを追加する。既存選択を空集合で上書きしたり、承諾が再実行へ渡らなかったりしないことを update scenario で固定した。

### Security
- **SessionStart の通知はキットのカタログに載っているものしか表示しない**: `check-pending.sh` の標準出力は SessionStart フックとして Claude Code のセッションコンテキストへ投入されるが、その入力である `.starter-kit-pending-features.json` は `~/.claude` 配下のただのファイルだった。名前を検証せずに表示していたため、このファイルを書ける経路があれば任意の文字列をモデルの目の前に置ける（プロンプトインジェクションの面）。機能名は registry との一致で、プラグイン名は原子的に検証した `config/plugins.json` のエントリとの完全一致で照合し、解決しないものは黙って捨てるようにした。pending は通常ファイル・非 symlink・単一 JSON 文書・厳密 schema の場合だけ読み、件数表示も絞り込み後の集合を数える。カタログが読めない場合は fail-closed（何も表示しない）。チェックアウト位置は、セットアップ時に `KIT_REPO` として保存した実パスを優先し、既定配置は後方互換の fallback として使う。
- **`/update-kit` も pending のエントリをカタログ照合してから conf に書く**: `commands/update-kit.md` の手順は pending のプラグイン名をそのまま `SELECTED_PLUGINS` へ書き、その値が `claude plugin install`（＝サードパーティコードの導入）へ渡る。カタログに一致しないエントリは提示せず conf にも書かないこと、末尾でユーザーに一度だけ報告することを明文化した。機能側も同様に `feature.json` が無ければスキップする。
- **プラグイン CSV の分割でグロブ展開しないようにした**: `lib/plugin-adoption.sh` の CSV 分割はクォート無しの配列代入だったためパス名展開の対象で、`SELECTED_PLUGINS` に `*` が入っていると作業ディレクトリのファイル名へ展開され、プラグイン名ではなくファイル名同士を比較していた。`SELECTED_PLUGINS` はこの経路で唯一キットが検証しない入力（マニフェストから jq で無検証に復元され、conf のサニタイズは書き込み時のみ）なので、4 箇所すべてを `IFS=',' read -r -a` へ置き換えた。実害はコード実行ではなく集合比較の誤り（提示の取りこぼし・重複提示）。

### Notes
- 新しい設定キー `KNOWN_PLUGINS` / `DISMISSED_PLUGINS` は `_CONFIG_EMPTY_ALLOWED_KEYS` に**入れていない**。空値が書き出されないことで「conf にキーが無い＝追い付き未実施」という意味が保たれる。ここに追加すると初回の非対話アップデートで `KNOWN_PLUGINS=""` が書かれ、既存環境の一度きりの提示が静かに失われる（回帰テストで固定）。
- MDM 配布経路は従来どおり影響を受けない。MDM 管理モードでは `SELECTED_PLUGINS` が空に強制され、`UPDATE_MODE` も false のため検出自体に到達しない。
## [0.74.0] - 2026-07-26

### Added
- **Full プロファイルに `claude-security` プラグインを追加（プラグイン 14 個 → 15 個）**: Anthropic 公式のマルチエージェント深掘り脆弱性スキャン。`/claude-security` の手動起動でリポジトリ全体・ブランチ差分・単一コミットをスキャンし、候補ごとに 3 つの独立した反証エージェント（到達可能性 / 影響 / 緩和策）が投票して 2/3 以上で採用されたものだけをレポートする。検証の集計と confidence の上限はモデルではなくプラグイン側の Python スクリプトが計算する。確定した指摘はパッチファイルとして生成でき、適用は常に利用者の操作に委ねられる。既に Standard / Full で配布している `security-guidance`（編集・コミット時に自動発火）とは層が異なり、公式ドキュメントでも別レイヤーとして整理されているため併存させる。Standard に入れない理由は、オーケストレータが Opus・最高 effort 固定で並列エージェント数も多く実行コストが大きいこと、および「常時コンテキスト負荷の大きいものは Full 限定」という既存方針（#90）との整合。
- **README にセキュリティ機能の使い分けと `claude-security` の運用注意を追記**: 常時ガードレール（rules/permissions/safety-net）／自動レビュー（security-guidance）／単発レビュー（Claude Code 組み込みの `/security-review`）／深掘りスキャン（claude-security）の 4 層と、それぞれの動き方・対象プロファイルを表で整理した。あわせて、手動起動のみで常駐しないこと、Claude Code `v2.1.154` 以上と有料プラン（Pro は `/config` で Dynamic workflows の有効化）が必要でキットは版もプランも検証しないこと、`python3` 3.9.6 以上が必要でキットの前提ツール確認の対象外であること、スキャン結果 `CLAUDE-SECURITY-<タイムスタンプ>/` がスキャン対象リポジトリ直下に出力され `uninstall.sh` の削除対象外（`~/.claude` の外）であること、実行前にトークン消費の確認が入り依頼文に明示的なコスト受諾がない限り非対話では何も生成せず停止すること（受諾があれば非対話でも開始されうる。CI 利用は保証外・非推奨）、候補 400 件・検証パネル 45 件という上限と結果の非決定性があるため SAST や依存関係スキャンの代替ではないこと、起動のたびに auto mode を勧める固定文言が出ること、スキャンが現在の Claude Code セッションと権限の中で実行され独立した隔離境界を持たず、パッチ検証では scratch clone 内で build/test を実行し得るため信頼済みリポジトリだけを対象にすること、未知のコードは資格情報を除いたコピーを sandbox 内で開くこと、キットの deny ルールは機密保持境界ではないことを明記した。

### Notes
- **0.74.0 単体では既存インストールへの追加は手動**: この版の時点では、既に Full で導入済みの環境は `/plugin install claude-security@claude-plugins-official` と `/reload-plugins`（または再起動）が必要だった。続く 0.75.0 では、対話 update が既定「いいえ」で個別に確認し、非対話 update は導入せず pending 通知を残す adoption 機構を追加した。`/update-kit` で「今後追加しない」を記録でき、手動 install は任意の代替として引き続き利用できる。
- **MDM 配布経路への影響なし**: MDM 管理モードでは `SELECTED_PLUGINS` が空に強制され `install_selected_plugins()` がスキップされる。`mdm/render-expected.py` は `config/plugins.json` を読まず、期待状態・`policy.json`・`required_components` のいずれにもプラグインは現れない。カタログにエントリを追加した checkout と追加していない checkout で期待状態のレンダリング結果が完全一致することを実測で確認済み。
## [0.73.0] - 2026-07-19

MDM（Jamf / Intune / Workspace ONE / Ivanti 等）から macOS 13.5 以上の管理端末へ Claude Code CLI とキットをゼロタッチ配布するサイレントインストール機能を追加。Xcode Command Line Tools は MDM baseline として事前配布する構成が既定。Windows MDM は本リリースの対象外。

### Added
- **macOS MDM install bundle**: `mdm/install-mdm.sh` と trusted static renderer `mdm/render-expected.py` を追加。production remediation は clean privileged Bash、root、`KIT_MDM_GIT_REF` の小文字40桁 commit SHA、`KIT_MDM_EXPECTED_POLICY_SHA256` の小文字64桁 policy SHA-256 を必須とし、固定 URL から root-private authoritative checkout を作成する。`dscl` の `NFSHomeDirectory` は最初から canonical physical path であることを必須とし、別名表記や symlink 祖先を含む home は `exit 20`。MDM 層は本体の `setup.sh` を対象ユーザーで再利用し、同じ SHA の再実行でも drift を期待状態へ冪等に修復する。root は checkout コードを実行しない
- **期待状態・policy・runtime components への収束**: renderer が固定 SHA と MDM 設定から present files の内容/mode、absent paths、必須 runtime components、canonical `policy.json` を生成する。production remediation / dry-run は MDM で事前生成した expected policy SHA-256 を必須入力とし、欠落・形式不正を対象ユーザー解決や receipt 書込みより前に `exit 50` で拒否する。root が live / snapshot、runtime、policy digest を照合した場合だけ成功とする。保持用 checkout は `<home>/.claude-starter-kit` に固定し、同一親の stage で fixed-SHA checkout を clean に完成させ、管理 marker / HEAD の検証後に原子的に切り替える。checkout 固有の意味検証は identity、marker、exact detached HEAD に限定し、tree 全体は `kit` component digest で後続 drift を検知する。live 配備の期待状態は manifest / snapshot から独立に attestation する
- **MDM 管理設定と dry-run**: remediation は対象ユーザーの manifest / 保存済み config を policy input や update-mode 判定に使わず、MDM 値による authoritative fresh reconciliation へ固定する。`settings.json` 全体とキット配布ファイルを expected state へ収束し、`CLAUDE.md` の user section と別のユーザーファイルは保持する。dry-run は root managed history の retired-file inventory を同じ削除基準で preview するが、managed files / history / receipt / compliance 状態は変更せず監査ログだけを残す
- **`mdm/detect-mdm.sh`（検知スクリプト）**: Git を起動せず、root receipt、exact 41-byte detached HEAD、manifest、managed history、対象ユーザー owner/mode/ACL/link count、deployment/runtime digest を検証する。production は root-only かつ `--expected-commit FULL_SHA` と `--expected-policy-sha256 SHA256` の両方を必須とし、同じ commit の policy drift も検知する。`--user` / `--min-version` に対応し、暗黙コンソールユーザー不在は `not-applicable`（exit 3）、非 root は `indeterminate`（exit 4）として non-compliant と区別する
- **機械可読な運用契約**: 固定終了コード、タイムスタンプ付きログ、`manifest_sha256` / `deployment_sha256` / `policy_sha256`、対象 UID / GeneratedUID、拡張 `required_components`、runtime component manifest の path/hash を含む atomic な root-owned schema v3 JSON レシートを追加。receipt / component manifest は mode `0600`・link count 1 の fresh inode とし、component manifest は identity / policy に束縛する。成功レシートは renderer の期待状態、policy、live runtime components、postcondition の完全照合後だけ発行する
- **安全な再実行契約**: system 領域の host-global 排他 lock を全 mutating remediation に適用し、競合は状態を変更せず `exit 21`。`lockf` の有無・fd形式対応に応じた安全な fallback を持ち、降格 child の寿命まで lock を保持する。schema v2 root managed history は postcondition 成功済みの present path だけを削除権限として対象ユーザー名 / UID / GeneratedUID / home へ束縛し、失敗時は不変。MDM 専用 `~/.claude.mdm-backup.*` は最新1世代だけ保持する
- **運用ガイドとテスト/CI**: `docs/mdm/README.md` に secret-free authority-only proxy、Jamf の予約引数を除いた launcher、Intune / Workspace ONE / Ivanti / 汎用 MDM の bundle 配布・policy-aware 検知手順、実機未検証事項を記載。root/user 境界、信頼チェーン、fresh reconciliation / dry-run、renderer、receipt v3、runtime components、detector、PR 当初目的の受け入れ試験を macOS system Bash 3.2 / Linux CI へ追加

### Fixed
- **MDM fresh/update の本番停止と部分成功を修正**: MDM profile 適用時の空 registry separator を安全に無視し、update の内部失敗を `errexit` 無効化で握り潰さない実行形へ戻した。manifest は全モードで一時ファイルへ生成し、入力生成・JSON 生成・atomic 確定の失敗時に既存 manifest を保持する
- **Bash の条件付き呼び出しで内部失敗が成功扱いになる問題を修正**: deploy / merge / snapshot / update の helper が copy・JSON生成・retired cleanup・hook配置等の失敗を明示伝搬するよう統一。不正な既存 manifest は MDM policy input や `--update` 判定に使わず authoritative fresh reconciliation で回復する
- **小さい pipe 上限で Bash 5 の setup / update が停止する問題を修正**: Python の埋め込みコードは stdin heredoc ではなく `-c` 引数で渡し、動的な JSON・キー一覧・plugin 一覧・CSV は reader と writer が並行する入力へ統一した。macOS の小さい hard pipe 上限でも fresh / update / merge / fonts / native CLI / runtime component 検証が停止せず完了する
- **macOS account と CLT fallback の互換性を修正**: 大文字・数字先頭・dot / `@` 区切りの対象ユーザー名を installer/config/detector で一貫して受理し、path-like な区切りは拒否する。明示値や console user の大小文字・alias は search-policy UID から得た canonical short nameへ再束縛し、同じ UID / GeneratedUID / home を確認して receipt namespace を統一する。空白を含む canonical home と `UniqueID` は実 `dscl` 形式から単一値として厳格に解析し、producer の非0終了も拒否する。local / search-policy / home owner の UID を束縛し、失敗した `scutil` の部分出力は採用しない。`softwareupdate -l` の現行 `Label:` 形式と旧形式を正規化して最新 CLT label を渡す
- **CLT Python の実行境界を固定**: `/usr/bin/python3` の `xcode-select` shim や書換可能な full Xcode を信頼せず、固定 CLT source / link / 数値version実体の metadata と Apple requirement / Sealed Resources v2 を検証する。root 実行の remediation / dry-run と root detector は framework copy を全実行期間 root-owned mode `0700` の private workspace に保持し、明示的な non-root dry-run だけは非権威・receipt 不変の current-user-owned mode `0700` ephemeral copy を使う。private copy は owner / mode / ACL / symlink / hardlink 境界、同じ Apple 署名、isolated self-test を通過させ、private full mtree seal を後続フェーズの rebound まで照合する。self-test、full-seal baseline、failure-only source の束縛がすべて成功するまで runtime tuple を公開せず、初期化失敗後に未承認 copy を receipt / cleanup helper が実行できないようにする。通常の root helper は private copy を `-I -B -S` で起動し、対象ユーザーへ降格する3つの user-owned filesystem 操作と private seal 失敗後の failure-only rollback だけは、署名・envelope・metadata・identity を毎回再検証した fixed source を使う。`codesign` は Apple 署名済み upstream artifact の検証専用で、キットによる再署名や Developer ID 証明書・秘密鍵は不要
- **managed parent と copy rollback を固定**: 期待 manifest が必要とする present / absent-only の親ディレクトリを同じ owner / mode / ACL / effective-access 契約で検査し、不安全な既存 mode だけを transaction 内で `0700` へ修復する。commit 前の失敗や signal では root-private journal から元 mode を exact 復元する。既存 `~/.claude` の候補 copy は path / type / bytes / symlink target / mode / UID / GID / link count / flags / xattr / ACL を source 前後と照合し、欠落や同時変更を公開前に拒否する
- **対象ユーザーへの降格実行と lifecycle を修正**: local/search の UID / GeneratedUID tuple を束縛し、`sudo -u "#<uid>"`、検証済み home の CWD、実 `UserShell`、clean PATH で setup を実行する。launcher は永続 installer / renderer と一時 snapshot を分離し、snapshot 作成前に固定 temporary base の physical chain、root owner、exact sticky mode `1777`、ACL なしを検証する。HUP / INT / TERM は child process group へ転送して一時物だけを回収し 129 / 130 / 143 で停止し、coordinator が終了しても child の寿命まで remediation lock を保持する
- **MDM 後段失敗の部分適用を修正**: `~/.claude`、保持用 checkout、managed history、component manifest に加え、必須 component の exact user-owned external state（Node / Biome / Safety Net / Claude CLI activation、Biome / Safety Net の専用 version tree、prepare 時の Claude CLI active target、管理対象 20 TTF、Ghostty config）を outer transaction で束ねた。postcondition / receipt 書込み失敗、timeout、HUP / INT / TERM では直前の inode または初回の不在状態へ復元し、競合した leaf は上書きせず診断用に保持して fail-closed とする。Claude CLI の失敗時は旧 active link / target を復元し、実行中に作成された別 version target は削除権限を事前に束縛できないため inactive cache として残す。schema / semantics を完全検証した成功 receipt の atomic 公開を commit point とし、旧 backup は commit 後だけ cleanup する。cleanup が一度失敗しても固定 journal / root-private carrier で再試行し、公開済み成功状態を巻き戻したり成功終了コードを失ったりしない
- **Intel Mac と Linux CI の互換性を修正**: Intel では存在しない `hw.optional.arm64` OID を空値として扱い、`uname -m` と束縛して native Apple Silicon / Rosetta / Intel を `arm64` / `x64` へ厳格に解決する。Ghostty / fonts の macOS system API テストは非 Darwin CI だけ明示 skip し、非 MDM の既存 Windows テスト経路は維持する
- **前提ツールと native CLI の収束を修正**: `KIT_MDM_PREREQ_MODE=fail` はネットワーク・package導入・root runtime の build / repair を行わず、固定 baseline の読み取り専用検査で不足を失敗にする。MDM の Node runtime は Homebrew / user-local Node を受理せず、root-private な固定 v24.18.0 tree と対象ユーザーの exact activation symlink を要求する。初回 preseed では root tree だけを事前配置でき、setup が通信なしで activation symlink を作成する。MDM の Claude CLI 必須時は PATH 上の npm/Homebrew CLI で導入済み判定せず、署名検証対象の native layout へ収束する。通常の非 MDM 実行は MDM 専用値の影響を受けない
- **必須 runtime component の silent partial success を修正**: policy が要求する Biome、Safety Net、Web Content Extraction runtime、Ghostty、fonts の導入失敗を成功として扱わず、package/file/tree の metadata と bytes を含む digest を component manifest へ固定し、postcondition / detector で live artifact から再検証する。Biome 2.5.4 は architecture 固有 native artifact、Safety Net 1.0.6 は固定 JS と private Node wrapper を versioned private tree へ配置する。Web Content Extraction は package / lock SHA、Node/npm version、architecture を path/marker へ固定した root-owned bundle を private Node/npm で構築し、ユーザー側はその `node_modules` への exact symlink だけを持つ。Node は v24.18.0 の公式 archive を architecture 別 SHA と Apple Developer ID へ固定し、root-private full tree、bundled npm 11.16.0、activation symlink を検証する。fonts は IBM Plex Mono 16 TTF + HackGen NF 4 TTF の exact inventory / digest / internal metadata へ固定する。`auto` は pinned artifact へ収束し、`fail` は通信や artifact build / repair をせず同じ predeployed baseline を検査し、必要な対象ユーザー activation だけを収束する
- **Web Content Extraction の pre-MDM backup 消失を修正**: 既存 `node_modules` を inode ごと退避した `.node-modules.pre-mdm.*` を fresh/update/remediation の配布 inventory 外に固定し、uninstall の cleanup authority を skill tree 全体から disposable な `node_modules` / `logs` へ縮小する。旧 manifest の broad path も選択 cleanup として解釈し、symlinked parent は辿らず、backup は利用者が明示削除するまで保持する
- **Web Content Extraction の通常更新をpair transaction化**: auto-managed な `package.json` / `package-lock.json` は最後のkit snapshotからdirect dependency集合の追加・削除を判定し、構造変更時はcanonical pairへ収束する。同じ集合のruntime version/lock graphだけを保持してkit-owned metadataを修復し、両ファイルのschema・root dependency値を相互検証する。runtime updater・kit update・通常の`npm ci`を同じ所有token付きlockで直列化し、第2rename・signal・rollback失敗でも不整合な片側更新を成功扱いせず、復旧に必要なbackupを保持する。fresh / full setup は backup 前から skills copy、retired cleanup、snapshot、`npm ci` までを同じ lock で囲み、generic copy から pair を除外して2-file transactionだけで修復する。fresh snapshot には runtime 更新済み live pair ではなく canonical kit pair を保存し、次回 update で runtime versionを巻き戻さない。mtimeだけに基づくstale lock自動奪取は複数writer成立のraceを招くため廃止し、通常signalでは自動解除、`SIGKILL`/電源断の残留は実行中owner不在を確認した明示削除へfail-closed化する
- **uninstall の削除境界と再試行性を修正**: tracked file、legacy cleanup、WCE runtime、空hook directoryの全経路でsymlink ancestorを辿らず、`CLAUDE_DIR` root自体がsymlinkの場合は変更前に拒否する。削除失敗時はmanifestを保持して非0終了し、次回の安全な再試行に必要なauthorityを失わない
- **置換済み hook の二重実行を修正**: update の3-way mergeで残り得る旧 inline Safety Net / Web Content updater command だけを、現在の対象ユーザー home に byte-exact に束縛して除去する。新しい wrapper と、別の home / path にある利用者独自 hook は保持する
- **Web Content Extraction の依存更新対象を文書化**: 自動更新対象に加わった `undici` を日英 README と CHANGELOG に反映する
- **detector の再修復可能性と version 判定を修正**: 保持用 checkout を対象 home の固定パスへ束縛し、対象 UID・mode・ACL、管理 marker、detached HEAD を installer と同じ bounded-snapshot 契約で検証する。path 中の `+` は ACL marker と誤認せず、xattr と併存して continuation 行だけに現れる ACL も拒否する。marker は末尾改行を含む固定 bytes と照合する。SemVer 2.0 の prerelease を同じ core の final より低く扱い、exact tag でない `git describe` の距離/hash は build metadata へ正規化して順位から除外する
- **byte-exact / special-file の trust 判定を修正**: symlink target の末尾改行を command substitution で失わず、managed text の NUL・最終改行欠如を拒否する。CLI と祖先 directory は対象 owner の実行/search bitを要求し、manifest の hardlink/ACL、directory/FIFO の receipt/config target、失敗した Git identity/status 取得を fail-closed にする。runtime artifact は issuer / detector 共通の dirfd-bound canonical walker で type、path、mode、owner、link count、BSD flags、xattr、file bytesを束縛し、ACL、hardlink、writable entry、tree外/dangling symlink、raceを拒否する。保持用 checkout は clean full-SHA 時の事前 hashとsetup後の最終 `kit` hashを一致させる
- **managed history と recovery を修正**: legacy・identity不一致の履歴を再作成アカウントの削除権限に使わず、UID / GeneratedUID 束縛済み schemaへ移行する。history hardlinkによる恒久的な再修復不能を回復可能にし、backup copy / marker / rotation の途中失敗でも既存 backup と復旧情報を保持する
- **MDM 信頼境界テストを実経路へ強化**: production `errexit`、launcher owner/mode/symlink/ACL、config/home owner、production override 隔離、実 `deploy_hook_scripts` と renderer の byte/inventory/mode parity を回帰テスト化。root Linux の source-only test は `/private/tmp` に依存せず `/tmp` を使う
- **Node.js の最低版と更新fallbackを同期**: 全 profile の前提チェックと日英 README を Node.js `22.19+` に統一する。macOS で古い Node が PATH に残り Homebrew 更新が使えない場合も、コマンドの存在だけで成功扱いせず nvm fallbackへ進み、最低版を満たせなければ setup を失敗として報告する
- **MDM external operationをbounded化**: Git・API query・package download/install・renderer/validation・Web Content Extractionの`npm ci`・`setup.sh`・CLT fallbackへ固定deadlineを設定する。timeout時はprocess group全体をTERM→KILLし、一時物・lock・旧状態のrollbackを完了して再試行可能な失敗として報告する

### Security
- root のコード信頼境界を install bundle に限定。checkout は root-private な data / target-user execution source として分離し、root は静的 renderer 以外の checkout コードを実行しない。`BASH_ENV`、imported functions、user PATH、Git 設定を production へ伝搬させない。bundle / config は owner、mode、symlink、ACL と open した実体の一致を検証する。log は root-owned の安全なパスで排他作成した fd へ書き、receipt は同様のパスへ atomic に置き換える。managed files は owner、mode、ACL、link count、内容を bounded snapshot で検証する。proxy は資格情報を含まない authority-only URL に制限する

### Changed
- `setup.sh`: `KIT_MDM_MANAGED=true` かつ `KIT_MDM_INSTALL_CLAUDE_CLI=false` のときだけ Claude CLI 導入をスキップし、必須時は native Claude CLI layout を要求する最小強化。非 MDM 実行では MDM 専用値を無視して従来どおり導入する
- **MDM の自己更新経路を固定 OFF**: auto-update、web updater、通常の marketplace plugin、Codex Plugin は profile / 保存済み設定にかかわらず無効化し、対応する boolean の `true` や `SELECTED_PLUGINS` 指定は設定エラーにする。Ghostty / fonts だけを明示 opt-in とする
- **MDM Ghostty opt-in を事前配布契約へ変更**: 非 admin の対象ユーザーから `/Applications` へ Homebrew cask を導入すると password prompt が必要になるため、MDM では `auto` / `fail` とも署名済み `/Applications/Ghostty.app` の事前配布を必須とする。setup は Homebrew を起動せず Developer ID 検証とユーザー設定だけを行う

## [0.72.2] - 2026-07-17

総合レビュー（Phase 0〜7）に基づくセキュリティ・信頼性・鮮度の修正。新規機能・破壊的変更なし。各修正は Codex（gpt-5.6-sol）クロスレビューを通過。

### Security
- **`defuddle` を 0.19.1 に更新（stored XSS 修正）**: extractor が攻撃者制御可能な DOM 属性値を未エスケープで HTML 文字列に補間していた stored XSS（上流 PR #326）を解消。`web-content-extraction` skill は攻撃者由来の任意 Web ページを処理するため優先度が高い。あわせて `undici` を 8.5.0 → 8.7.0 に更新（2026-06 の advisory 修正境界からの余裕確保）。skill テスト 40 件・`npm audit` 0 件を確認
- **Codex CLI 導入の sudo `npm install` に `--ignore-scripts` を付与**: 侵害パッケージの postinstall が root 権限で実行されるリスクを排除（他の npm グローバル導入と統一）
- **`OPENAI_API_KEY` を書き込む RC ファイルに `chmod 600` を強制**: group/other-readable な環境での API キー漏洩を防止

### Fixed
- **インストーラ/アンインストーラが `grep` 無ヒット × `pipefail` で無言即死する問題を修正**: `lib/detect.sh`（`ID=` 行のない `/etc/os-release`）と `uninstall.sh`（`LANGUAGE=` 行のない破損 conf）で `set -euo pipefail` 下にパイプ全体が exit 1 となり処理が中断していた。`features/pr-creation-log/scripts/log-pr.sh` の同型も修正
- **プラグイン検出が現行 Claude CLI（v2.1.211）の `❯` マーカーに未対応で既存プラグインを検出できない問題を修正**: `_claude_plugin_list_has()` がマーカーを `-`/`*`/`+` 限定で判定していたため false negative となり、導入済みプラグインを毎回再導入試行していた。マーカー判定を一般化
- **`uninstall.sh` の Codex 検出を厳密化**: 単純な部分一致から構造化判定に変更し、失効した `claude mcp list -s user` オプション（現行 CLI に存在しない）による legacy MCP 検出の無効化も修正
- **doc-blocker / doc-size-guard フックが全 Write 呼び出しで `tool_input` 全量を stdout へ echo back していた問題を修正**: hook 出力簡潔性の規約に反しトークンを浪費していた。非トリガー時は無出力に

### Changed
- **`cc-safety-net`（Safety Net）の説明を正確化**: 「破壊的コマンドをブロックする」という断定表現を、上流ツールの実際の保証範囲（偶発的操作を抑止する footgun ガードであり、意図的な回避やプロンプトインジェクション対策ではない）に沿って修正（feature.json / README / CLAUDE.md / i18n / ウィザード文言）
- **GitHub Actions を更新**: `actions/cache` を v6.1.0、`actions/setup-node` を v7.0.0 に（いずれも drop-in・破壊的変更なしを action.yml 差分で確認）

## [0.72.1] - 2026-06-26

`web-content-extraction` skill の `undici` 脆弱性を解消（Wiz `main` ブランチスキャン #134）。

### Security
- **`undici` を脆弱性修正版へ更新（#134）**: 直接依存を `^8.4.1` → `^8.5.0`（解決 8.4.1 → 8.5.0）、`jsdom` 経由の推移依存を 7.27.2 → 7.28.0（`jsdom@29.1.1` の `undici@^7.25.0` 範囲内）に更新。TLS 証明書検証バイパス（SOCKS5 ProxyAgent）・Set-Cookie 経由の HTTP ヘッダーインジェクション・keep-alive ソケット再利用によるレスポンスキュー汚染・WebSocket DoS 等の advisory を解消し、`npm audit` を 0 件にした。`undici` は自動更新（`update-deps.mjs`）の対象外（手動レビュー必須の HTTP 層）のため手動で更新。skill 自身のテスト（node `--test` 40 件）と `npm ci` 整合を確認済み

## [0.72.0] - 2026-06-12

個人設定の置き場所ガイダンスと監査コマンドを追加（v0.71.1 の `user-*` 予約規約の活用面）。

### Added
- **`/audit-config` コマンドを新設**: ユーザー所有の設定（CLAUDE.md ユーザーセクション・`rules/user-*.md`・プロジェクト CLAUDE.md）を「現行モデルに必要か」の観点で監査する。判定レンズは babysitting / over-prescription / stale-premise / context-tax の 4 分類。削りすぎ防止を組み込み済み: モデルが推測できない個人選好は削除対象にしない、context-tax 判定は settings / harness の実確認を伴う場合のみ、出力は提案のみで適用はユーザー承認後（コマンド数 20 → 21）
- **README に個人設定の推奨配置を明記（ja/en）**: 個人の常時ロード指示は CLAUDE.md ユーザーセクションより `~/.claude/rules/user-*.md` 推奨（kit が配布しない予約名のため update と完全分離、ファイル単位で管理可能。コンテキストコストは同一であることも明記）
- **update 時の非ブロック tip**: CLAUDE.md ユーザーセクションに実コンテンツ（スキャフォールド以外）がある場合のみ、update の CLAUDE.md 処理直後に `rules/user-*.md` への移設案内を info 1 行で表示（プロンプトなし・nag なし）。検出ヘルパー `_claude_md_user_section_has_content` のユニットテスト付き

## [0.71.1] - 2026-06-12

### Added
- **`user-*` 名前空間の予約を規約化**: kit は `rules/user-*.md` 等の `user-*` 名のファイルを配布しないことを CLAUDE.md の Key Conventions に明文化し、CI テストで強制。ユーザーが個人の常時ロードルールを `~/.claude/rules/user-*.md` に置いても、将来の kit 更新で同名配布による無確認上書き（`_update_file()` は snapshot のない kit 新規ファイルを確認なしでコピーする）が起きないことを保証する

## [0.71.0] - 2026-06-12

v0.57.0〜v0.70.0 の累積差分に対する multi-agent 通しレビュー（8 次元 + 14 Issue 受け入れ照合 + 敵対的検証）のフォローアップ（#138）。

### Fixed
- **custom プロファイルの update で agent-teams env が無言で削除される問題を修正（#138）**: update 経路は非対話デフォルト補完を通らず、custom プロファイルには conf ファイルが無いため、`ENABLE_AGENT_TEAMS` が空のまま fragment 不注入 → 3-way merge でキー削除となっていた。`_restore_config_from_manifest` に後発キーのデフォルト補完を追加
- **doc-blocker の拡張子ゲートを case-insensitive 化（#138）**: `SUMMARY.MD` / `NOTES.TXT` のような大文字拡張子が ask 確認をバイパスしていた（slop 名判定は nocasematch 済みだったが外側の拡張子ゲートが case-sensitive だった）
- **`_strip_retired_hook_entries` のマッチを `/.claude/hooks/<feature>/` にアンカー強化（#138）**: 廃止 feature と同名のディレクトリ配下にあるユーザー自作 hook（例: `~/dotfiles/hooks/memory-persistence/`)を誤って除去し得た非アンカー substring マッチを修正（回帰テスト付き）

### Added
- **agent-teams をウィザード・`--hooks` CSV で切替可能に（#138、#120 の受け入れギャップ解消）**: `HOOK_KEYS` / `HOOK_TOKENS`（トークン `agent-teams`）/ `HOOK_LABELS` に登録し、custom プロファイルや `--hooks` 指定でオフにできるようにした。README の `--hooks` 例にも追加（`--hooks` は明示列挙のため、リストに含めない場合は無効化される点に注意）
- agent teams GA 時の env フラグ除去トラッキング Issue #139 を起票（#120 の受け入れギャップ解消）
- **テスト追加**: effortLevel ピン解除の merge 挙動 2 ケース（未変更→キー削除 / 上書き済み→値保持）、spec-kit partial の `INSTALL_COMMANDS` ゲート回帰テスト、retired 4 feature の一括 strip + ユーザー同名ディレクトリ保護のテスト（unit 計 348）

### Changed
- **CLAUDE.md 注入の体裁改善（#138）**: 無効 feature のマーカー行を空行で残す replace モードから行ごと削除する delete モードに変更（minimal プロファイルの連続空行を解消）。各 partial 先頭に区切り空行を追加し、partial 同士の密着を解消
- **ドキュメント残骸の掃除（#138）**: README ja のプロファイル比較表（メモリ行・旧フック数）・フック節見出し「15個」→「11個」・エディタ注記の廃止 hook 言及、README en のプロファイル表 Memory 列、profiles/standard.conf ヘッダコメント、リポジトリ CLAUDE.md（Inline hooks 例・Doc Size Guard 記述）、docs/GUIDES/hooks-reference.md の Compaction 節、lib/deploy.sh の spec-kit 注入ブロックの誤コメント

## [0.70.0] - 2026-06-12

LLM 性能監査（#121）の最終弾（#120）。配布設定の世代依存ピンを整理した。これで監査計画 P1-P4 の全 14 Issue（#107〜#120）が完了。

### Changed
- **CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS を feature 化（#120）**: settings-base.json への無条件・無文書の埋め込みをやめ、`agent-teams` feature（`ENABLE_AGENT_TEAMS`、全プロファイル既定 true）に切り出し。既存ユーザーの動作は変わらないが、ウィザードでオフにでき、docs/wizard-config-mapping に文書化された。Claude Code 側で agent teams が GA になった際はフラグメントからキーを削除するだけで全ユーザーから除去できる（#75 の kit-remove 経路）
- **settings-base.json の `effortLevel: "high"` 固定を削除（#120）**: 現行 CLI はモデル世代ごとに launch effort を管理しており、デフォルトと同値の静的ピンは将来の製品デフォルト変更を黙って打ち消すだけだった。未変更ユーザーは update の 3-way merge でキーが削除され、明示的に変更済みのユーザーの値は保持される（#75 で修正済みの経路）

### Removed
- **auto-update.sh の `MIN_ASYNC_VERSION` デッド変数を削除（#120）**: v0.55.0 でビルド時判定へ移行した際の残骸（定義 + detach 時の env 伝播の 2 箇所を同時削除）

### Added
- legacy hook 経路（Claude Code < 2.1.89 対応）の退役マイルストーンを宣言し、削除対象を列挙したトラッキング Issue #136 を起票（2026-10 以降の最初の minor で削除予定）

## [0.69.0] - 2026-06-12

LLM 性能監査（#121）P4 の第 3 弾（#119）。CLAUDE.md 注入部（base + partials）の最終縮小。Fable 5 分類器対策（#76 / v0.54.0）と同方向の常時注入削減で、最大構成の合成 kit セクションは約 34% 縮小（ja: 2360 → 1557 bytes）。

### Removed
- **「長いセッションでは /clear を活用」行を削除（#119）**: auto-compact 未成熟期のユーザー向けベストプラクティス由来。/clear はユーザーコマンドでモデルは実行できず、常時注入の指示として情報量ゼロ
- **codex-plugin partial のタスク種別ルーティングを削除（#119）**: 「大きめのコード生成・複数ファイル変更・テスト作成・リファクタリング・原因調査は Codex へ」という旧世代の能力差前提の委譲示唆を、「クロスモデルの独立視点（/codex:review, /codex:adversarial-review）+ ユーザー明示依頼時の /codex:rescue」に縮小。打ち消し用だった「単純な作業は Claude が直接行う」も削除

### Changed
- **Conventional Commits を条件付き化（#119）**: 全プロジェクト一律強制から「リポジトリの既存規約を優先、規約がなければ Conventional Commits」に書換（rules/git-workflow.md と整合）
- **Spec Kit ブロックを feature 化（#119）**: base 直書きで全プロファイルに常時注入されていた 4 行を `{{FEATURE:spec-kit}}` + `INSTALL_COMMANDS` ゲートの partial（1 行）に変更。minimal プロファイルでは注入されなくなり、マーカー共存規則・constitution 優先順位の詳細は commands/spec-kit-init.md に集約
- **web-content-extraction partial を縮小（#119）**: harness が標準注入する skill description・コマンド一覧と重複していたコマンド列挙・SKILL.md 参照の 2 行を削除し、生 HTML を直接読まないポリシー 1 行のみに

## [0.68.0] - 2026-06-12

LLM 性能監査（#121）P4 の第 2 弾（#118）。agents/ を現行世代に合わせて現代化した。

### Changed
- **doc-updater の model を haiku → sonnet（#118）**: 「現行コードと矛盾する古い記述の除去」というコード理解依存の要求仕様と最弱モデル固定が不整合だった。「高頻度ロールに opus を固定しない」コスト設計は維持
- **e2e-runner の API レシピと CI 例を方針化（#118）**: 旧モデルの API ハルシネーション対策だった `context.tracing.start()` / video 設定の手動レシピを「playwright.config の config レベル設定（trace on retry / video on failure）優先」の規約に置換。CI Example セクションは「--with-deps でブラウザ導入・失敗時 artifact 回収・最新 action と Active LTS を確認・既存 workflows に合わせる」の 1 行ガイダンスに縮小（固定 YAML は復活させない）
- **security-reviewer の OWASP 年次固定を解除（#118）**: 「OWASP Top 10 2021」明示と全 10 項目の列挙（現行モデルには既知のコンテキスト税）を「current OWASP Top 10 をベースラインに」へ置換。キット固有のシェル文脈チェック（secrets / file access / command execution 等）は維持
- **build-error-resolver の起動条件を絞り込み（#118）**: 「あらゆる失敗時」から「既存・未知のビルド失敗の隔離調査用。自セッションの変更で壊したエラーはメインコンテキストで直す」に変更。意図的な API 変更との衝突を防ぐ但し書きも追加
- tdd-guide の起動条件ゲート（finding 6）は v0.66.0（#116）で対応済み

## [0.67.0] - 2026-06-12

LLM 性能監査（#121）P4 の第 1 弾（#117）。常時注入される rules/ から現行モデルに情報量のない行を削除した（10 → 8 ファイル）。

### Removed
- **rules/patterns.md / rules/hooks.md を廃止（#117）**: patterns.md は「既存パターン踏襲」（harness 標準と重複）と「詳細例は skills へ」（ルール作者向けメタ指示の誤配置）を削除し、有効な 2 行（抽象化の閾値・構造化パーサ優先）を coding-style.md へ統合。hooks.md は hook 作成時しか意味を持たないリファレンスの常時注入だったため、要点をリポジトリ CLAUDE.md の Hook Fragment Assembly 節へ移設（SessionStart/SessionEnd の用途限定行はキット自身の利用実態と矛盾するため削除）。既存配備分は update の retired 掃除で除去
- **行単位の削除（#117）**: anti-patterns.md「Load only task-relevant files…」（小コンテキスト時代の遺物）、agents.md の 8 領域列挙と並列実行・スコープ最小化行（agents/*.md の description と harness 標準の再記述）、coding-style.md の immutability 選好（JS テンプレ由来の越境。TS/JS スコープでは skills/coding-standards がカバー）とデフォルト挙動の再掲 3 行、permissions-guide.md の回帰テスト義務（キット開発規約のグローバル漏出 — リポジトリ CLAUDE.md へ移設）

### Changed
- **rules/agents.md を委譲閾値基準に書換（#117）**: 「Delegate to a subagent only when the task is large enough to amortize the overhead, or benefits from isolation or parallelism」+ 出力照合の 2 行に縮小（反証検証で「残す」と判定された L6 は維持）

## [0.66.0] - 2026-06-12

LLM 性能監査（#121）P3 の最終弾（#116）。skills の一律強制を縮小し内容の鮮度を更新した。

### Changed
- **tdd-workflow（#116）**: 「全作業（バグ修正・リファクタ含む）に TDD + 80% カバレッジを一律強制」を「TDD の明示要求時、またはカバレッジ要件のある新機能開発」に限定。日常的なバグ修正・リファクタは「変更した挙動に focused なテスト」（rules/testing.md と整合）。絶対表現（ALWAYS / not optional）をワークフロー内デフォルトに緩和、80% は「プロジェクト基準に合わせた目安」へ。npm 固定コマンドをスタック別例示化、E2E は Web UI 限定と明記、references は JS/TS 向けと注記
- **verification-loop（#116）**: 6 観点とレポート様式は維持しつつ、固定コマンド + `| tail -20` 等の出力打ち切り指定を例示に降格・削除。Phase 5 の `grep "sk-"` 式 secret 検査を「gitleaks/trufflehog → security-review skill → 最低限 diff 追加行の確認」に置換（リポジトリ全体 grep で PASS を出さない）。実行不能な「15 分ごとに検証」「mental checkpoint」の Continuous Mode セクションを削除（定期実行は hook / /loop の領分と明記）
- **eval-harness（#116）**: 対話セッションでは測定不能な pass@k / pass^k 指標の手書き記録と Model-Based Grader の 1-5 自己採点を削除。「PASS (pass@2)」は「PASS (attempts: 2)」に改名（再試行回数として有用）。Model Grader はサブエージェントによる YES/NO チェックリスト + PASS/FAIL に置換。「本当に pass@k を測るなら headless 自動実行スクリプトで」と注記。成功条件の事前定義・Code-Based Grader・Eval Storage は維持
- **prompt-patterns（#116）**: 旧世代の「ultrathink」キーワード詠唱機構の説明を「Deep Reasoning」（Plan Mode / harness の thinking・effort 制御 / 自然言語で深さを促す）に置換。Phase-wise Gated Plan の「Estimated context usage」（モデルに実測手段がなかった時代の項目）を「Rollback plan if verification fails」に差し替え
- **frontend-patterns（#116）**: メモ化 3 行（useMemo/useCallback/React.memo）を React Compiler 未採用プロジェクト条件付きに変更 + Compiler 採用時の注記。手書き useQuery フック（onSuccess/onError 形・依存配列の無限再フェッチ footgun 含む）を TanStack Query / SWR の最小例に置換。Framer Motion → motion 改称（`import from 'motion/react'`）
- **project-guidelines-example（#116）**: 例示コードの `claude-sonnet-4-5-20250514`（存在しない疑いのある日付サフィックス付き旧 ID）を `claude-opus-4-8` + 「最新 ID は公式 docs で確認」コメントに修正

## [0.65.0] - 2026-06-12

LLM 性能監査（#121）P3 の第 2 弾（#115）。commands の低優先掃除（ネイティブ重複・呪文・ハードコードの除去）。

### Removed
- **update-codemaps を削除（#115）**: 静的コードマップの常設維持は旧モデルの探索能力不足への補償で、現行モデルは必要時の直接探索の方が常に新鮮。恣意的な「30% 変更で承認」ゲートと「Use TypeScript/Node.js」指定も同時に廃止。agents/doc-updater の codemap 言及を一般化。doc-blocker の codemaps/ allowlist は既存ユーザーの生成物保護のため残置。既存配備分は update の retired 掃除で除去（コマンド数 21 → 20）

### Changed
- **checkpoint を git マイルストーン記録に縮小（#115）**: セッション内ロールバックはネイティブ checkpoint/rewind（Esc Esc / /rewind)に委譲することを明記し、本コマンドはセッション横断のマイルストーン記録専用に。記録していないデータ（過去のテスト成績・カバレッジ）との比較を要求していた verify の矛盾を解消（`git diff --stat` + 現在のテスト結果のみ報告）
- **research のマジックワード呪文を削除（#115）**: 「"deeply examine" 等の語句を使え」という旧世代プロンプティングの迷信を削除（精読の強制自体は維持）
- **update-kit のツール選択 babysitting を削除（#115）**: 「cat ではなく Read ツールを使え」の注記を削除（conf 編集ガードレールは維持）
- **test-coverage のスタック固定を一般化（#115）**: npm/pnpm・coverage-summary.json 固定をテストツール検出 + 例示に変更（80% 閾値はキット規約として維持）
- **e2e / e2e-runner の CI 例からバージョンピンを除去（#115）**: actions@v4 / Node 22 の固定例示が「最新を使え」という指示文と自己矛盾していたため、「生成時に最新メジャーと Active LTS を確認、既存 .github/workflows/ があればそれを基準に」へ変更
- **spec-kit-init の陳腐化前提を更新（#115）**: 「Spec Kit v0.10 が出たら再評価」の未来予告を v0.10.0 出荷済みの現状記述（git extension は opt-in、--no-git 廃止）に置換。「4 steps」→「5 steps」の不整合も修正

## [0.64.0] - 2026-06-12

LLM 性能監査（#121）P3 の第 1 弾（#114）。commands の旧モデル向け儀式（固定手順の強制）を成果指向に書き換えた。

### Changed
- **orchestrate（#114）**: 固定 4 エージェント直列チェーン + 定型 HANDOFF 文書 + 35 行固定レポートテンプレートを廃止。既定を「メインスレッドで計画・実装・検証し、実装後に独立レビューエージェント（code-reviewer 必須、対象に応じて security-reviewer / architect）を並列 spawn」に変更。タスク種別の固定チェーンはレビュー観点リストに格下げ。custom での直列チェーンは「次エージェントへ 1 段落で文脈を渡す」とだけ規定（定型テンプレート廃止）
- **build-fix（#114）**: 「エラー 1 件ごとにフルビルド再実行」を「根本原因ごとにバッチ修正 + 最速の検証手段で再チェック + 最後にフルビルド 1 回」に変更。npm/pnpm ハードコードをビルドコマンド検出に一般化。「Fix one error at a time for safety!」を削除（3 回試行ルールとユーザー停止条件は保険として維持）
- **refactor-clean（#114）**: 「削除 1 件ごとにフルテストを前後 2 回」を「green ベースライン 1 回 → SAFE 削除をバッチ適用（削除単位コミットでロールバック容易化）→ バッチごと focused tests → 最後にフル 1 回 → 失敗時はバイセクト」に変更。ツールリストを言語別に一般化。SAFE/CAUTION/DANGER 分類と「Never delete code without running tests first!」は維持
- **learn（#114）**: 出力形式を現行スキル発見機構に適合する `~/.claude/skills/learned/<pattern-name>/SKILL.md` + YAML frontmatter（name / description / when_to_use）に修正（旧フラット .md はスキルとして自動ロードされなかった）。「ルーチンな学びは auto-memory が自動取得、/learn は activation 可能なスキルへの明示昇格専用」と棲み分けを明記
- **update-docs（#114）**: RUNBOOK 生成を「実在する運用ソース（CI / Dockerfile / IaC / deploy スクリプト / 既存 RUNBOOK）がある場合のみ・ソースから導出できるセクションのみ」に限定し、ソースのないセクションは省略して不足として報告する方式に変更（運用手順の捏造を構造的に防止）。「Single source of truth: package.json and .env.example」の矛盾宣言を実際のソース集合に修正。タスク定義ソースの検出を一般化

## [0.63.0] - 2026-06-12

LLM 性能監査（#121）P2 の最終弾（#113）。残る挙動ガード hook を整理した。

### Removed
- **console-log-guard を廃止（#113）**: JS/TS 編集ごとの console.log 警告と SessionEnd 全体監査を撤去。exit 0 の stderr 警告はモデルの行動を変えられず、CLI ツール等の正当な console.log にも無差別警告していた。rules/coding-style.md の「stray debug output」ルールと linter（ESLint no-console / biome）への委譲で代替
- **git-push-review を廃止（#113）**: git push 前の定型リマインダー（情報量ゼロの stderr 1 行）を撤去。実効的なガードは permissions.json の force-push deny 側が担っている。lib/deploy.sh の `__EDITOR_CMD__` 置換特例（デッドコード）と `editor_command()`（呼び出し元ゼロ）も削除。エディタ選択ステップは設定記録用として存続（文言を修正）
- 両 feature とも `_RETIRED_HOOK_FEATURES` に追加 — 既存インストールの settings.json エントリと hook スクリプトは update 時に自動掃除。`ENABLE_CONSOLE_LOG_GUARD` / `ENABLE_GIT_PUSH_REVIEW` はレガシーキー化

### Changed
- **doc-size-guard を警告専用に再設計（#113）**: (1) 誤検知がほぼ 100% だったパス参照チェック（バッククォート内の `/` や `.` を含む全文字列を実在パスとして検証）を削除、(2) ERROR / exit 1 を廃止して常に非ブロックの WARNING のみに、(3) 閾値を現行モデルの指示追従力に合わせて緩和（CLAUDE.md warn 150→250 行、AGENTS.md warn 60→150 行）、(4) feature.json の `standard: true` と profiles/standard.conf の `false` の矛盾を解消（standard は false が実態）
- **no-flicker を opt-in 化（#113）**: standard / full の既定を false に変更。CLAUDE_CODE_NO_FLICKER はもはや experimental ではなく現行 CLI には第一級の `tui: "fullscreen"` 設定が存在する。また現行 Claude Code は tmux 等の環境で fullscreen レンダラーを意図的に自動無効化しており、無条件 env 注入はその安全側判定をオーバーライドするため既定配布をやめる。description から「experimental」を削除。`tui` キーへの移行は対応最小バージョン確認後に別途実施

## [0.62.0] - 2026-06-12

LLM 性能監査（#121）P2 の第 2 弾（#112）。doc-blocker を allowlist 全拒否から slop パターン拒否方式に反転した。

### Changed
- **doc-blocker を deny-by-pattern 方式に反転（#112）**: 旧実装は allowlist 外の全 .md/.txt Write を exit 2 で無条件ブロックし、ユーザーが明示的に依頼した文書（CHANGELOG.md・LICENSE.txt・docs/ 配下の設計文書・ADR 等）まで一律に妨げていた。新実装: (1) SUMMARY / REPORT / FINDINGS / ANALYSIS / NOTES / RESULTS / TAKEAWAYS 系のアドホック文書名（大文字小文字不問・アンダースコア結合変形含む）のみ対象、(2) ブロックではなく PreToolUse の `permissionDecision: ask` で確認に降格（ユーザー依頼なら 1 確認で通せる）、(3) 確認メッセージに対象パス・常時許可パス・無効化手段（ENABLE_DOC_BLOCKER=false）を明記、(4) キットコマンドの出力先 allowlist（HANDOVER.md / .reports/ / docs/CODEMAPS/ 等）は「常時許可」として維持。一般文書は素通しになり、exit 2 のハードブロックは全廃

## [0.61.0] - 2026-06-12

LLM 性能監査（#121）P2 の第 1 弾（#111）。tmux-hooks のハードブロックをリマインダーに降格した。

### Changed
- **tmux-hooks のハードブロックを非ブロックのリマインダーに降格（#111）**: TMUX 外での dev サーバー起動（`npm run dev` 等）を exit 2 でブロックしていた挙動を撤廃。現行 Claude Code はネイティブの background 実行（`run_in_background`）とログ取得を備えており、ブロックはむしろネイティブ機能の利用を妨害していた。新挙動: (1) `run_in_background=true` は即許可（出力なし）、(2) TMUX 外の foreground dev サーバーは exit 0 + stderr 1 行のリマインダー（run_in_background を第一候補、永続セッションが必要なら tmux を代替として提示）、(3) npm test / cargo build / docker 等への「Consider running in tmux」定常 advisory は削除（高頻度コマンドへの情報量ゼロのノイズ）

## [0.60.0] - 2026-06-12

LLM 性能監査（#121）P1 の最終弾（#110）。pre-compact-commit を opt-in 化し、履歴を汚さない stash 方式に書き換えた。

### Changed
- **pre-compact-commit を opt-in 化（#110）**: standard / full プロファイルの既定を `false` に変更（全プロファイル既定 OFF）。現行 Claude Code はネイティブの checkpoint / rewind を備え、compaction でディスク上のファイルが失われることはないため、既定有効の価値より `git add -A` の害（untracked の機微ファイル巻き込み・checkpoint コミットによる履歴汚染・squash 時の混入）が上回っていた。**既存ユーザーが明示的に有効化した設定（保存済み config）は上書きされない**
- **実装を stash スナップショット方式に書換（#110）**: `git add -A` + `git commit` を廃止し、`git stash create` + `git stash store -m 'pre-compact snapshot'` に変更。ブランチ履歴にコミットを作らず、作業ツリー・ステージ状態・untracked ファイルに一切触れない。復元は `git stash list` → `git stash apply`。表示名も「Pre-compact Snapshot（コンパクト前スナップショット）」に変更
- README を「ネイティブ checkpoint / rewind がある現在は opt-in のレガシー保険」という位置づけに書き直し

## [0.59.0] - 2026-06-12

LLM 性能監査（#121）P1 の第 3 弾（#109）。strategic-compact hook を撤去した。

### Removed
- **strategic-compact hook を撤去（#109）**: Edit/Write のたびにサブプロセスを起動してツールコール数を数え、「30 tool calls = Context ~50% used」という実測に基づかない context 使用率をセッションに注入していた PreToolUse hook を削除。実際の context 使用率は同梱 statusline（`context_window.used_percentage`）が表示しており、現行の auto-compaction 品質では回数ベースの代理指標は誤情報だった。既存インストールの hook スクリプト・settings.json エントリは update 時の retired 掃除（`_remove_retired_managed_files` / `_strip_retired_hook_entries`）で自動除去
- `ENABLE_STRATEGIC_COMPACT` はレガシーキー化（保存済み config は読み捨て）。profiles / defaults / wizard の hook 選択肢から削除

### Changed
- **skills/strategic-compact をオンデマンド前提に書換（#109）**: 「auto-compact は任意の時点で発火して作業を壊す」という旧世代前提の説明・hook 連動の記述・外部 X リンクを削除し、フェーズ境界（探索後・マイルストーン後・大きな文脈切替前）での手動 /compact の判断基準のみに縮小。実使用率は statusline を確認するよう明記
- README.en.md の hook 列挙から廃止済み feature（memory persistence / strategic compact）を除去（#108 の追随漏れ修正を含む）

## [0.58.0] - 2026-06-12

LLM 性能監査（#121）P1 の第 2 弾（#108）。native auto-memory と重複する memory-persistence feature を廃止した。

### Removed
- **memory-persistence feature を廃止（#108）**: SessionStart / SessionEnd / PreCompact / PostCompact の 4 hook と外部スクリプト 4 本を撤去。セッションノート（実質テンプレートのみで作業状態を保存していなかった）を毎セッション最大 80 行コンテキストに注入していたが、現行 Claude Code はプロジェクトごとの native auto-memory・compaction サマリ・`--resume` を標準装備しており、劣化重複だった。セッション状態の保持はネイティブ機能に委譲する
- `ENABLE_MEMORY_PERSISTENCE` はレガシーキー化（保存済み config は読み捨て）。profiles / defaults / wizard の hook 選択肢から削除

### Changed
- **update 時の廃止 hook エントリ掃除を追加**: `_strip_retired_hook_entries()` が settings.json から廃止 feature のスクリプト（`~/.claude/hooks/memory-persistence/`）を指す hook エントリを除去し、空になった matcher / イベントを削除する。ユーザーが `hooks` をカスタマイズしていて 3-way merge がエントリを残すケースでも、削除済みスクリプトを指す壊れた hook が残らない。スクリプト本体と hooks ディレクトリは既存の retired 掃除（`_remove_retired_managed_files`）が削除する。`~/.claude/sessions/` は従来どおり uninstall の cleanup_paths 対象（既存定義を維持）

## [0.57.0] - 2026-06-12

LLM 性能監査（#121）P1 の第 1 弾（#107）。旧モデル世代向けに設計されたシードメモリ配布を廃止した。

### Removed
- **`memory/` シードメモリの配布を廃止（#107）**: `~/.claude/memory/` へコピーしていた 5 ファイル（MEMORY.md / best-practices.md / context-engineering.md / settings-reference.md / architecture.md）の配布を終了。内容は native auto-memory 登場前のコミュニティ・ベストプラクティス集で、(1) Claude Code が自動ロードする場所ではないのに auto-memory と同一の命名・構造を持ち混同リスクがあった、(2) settings 優先順位の誤情報（managed-settings を「最下位」と記載 — 実際は最上位）、「CLAUDE.md 150 行超で遵守保証なし」「~50% で手動 /compact」「コンテキスト末尾 20% を避けろ」等の旧世代 lore を全ユーザーに配布していた。既存インストールのキット配布分は `setup.sh --update` / `/update-kit` の retired 掃除で自動削除される（ユーザーが編集したファイルは保護されて残る）
- `INSTALL_MEMORY` はレガシーキー化（保存済み config は読み捨て、新規保存はされない）。profiles / defaults から削除

### Changed
- **CLAUDE.md.base / spec-kit-init の cn-memory 参照を整理（#107）**: 実際にはロードされない `~/.claude/memory/`（cn-memory）を規約源として参照していた箇所を、実際にロードされるユーザーレベル規約（`~/.claude/CLAUDE.md` と `~/.claude/rules/`）への参照に修正
- **doc-size-guard の警告文言を見直し（#107）**: 「遵守限界」を示唆する文言から「常時ロードのコンテキストコスト削減の推奨（サイズ衛生）」へ変更（閾値は不変）

### Added
- `docs/GUIDES/hooks-reference.md`: 旧 `memory/context-engineering.md` にあったキット固有情報（配備 hook イベント一覧・compaction 前後の流れ）をユーザー向けドキュメントとして移設

## [0.56.0] - 2026-06-12

リファクタリング計画 #104 の継続分（0.55.0 で open 維持とした構造課題 5 Issue #96 #97 #98 #99 #103）を完了。

### Fixed
- **`_safe_install_dir()` の全コピー共通の検証バイパスを修正（#99）**: 末尾スラッシュを 1 個しか除去しないため `$HOME//` が `$HOME` チェックと深さチェックをすり抜けて `rm -rf` ガードを突破できた穴と、相対パス（スラッシュ 3 個以上）が通過する穴を、4 コピー（install.sh / install.ps1 の WSL・Git Bash 埋め込み / uninstall.sh）すべてで修正（末尾スラッシュの全除去 + 絶対パス必須化）

### Changed
- **3-way merge をキー単位解決の単一コア `_resolve_key_3way` に統合（#97）**: `merge_settings_3way`（top-level）/ `_merge_object_3way`（nested）/ `_merge_settings_bootstrap`（bootstrap）の三重実装を、挙動マトリクスに基づく共通コア + 薄いラッパー構成へ統合。`has($k)` による false 値安全な値抽出は `_json_key_or_null` ヘルパー 1 箇所に集約（旧 8 箇所の重複解消）。経路間で意図的に異なる挙動（nested の深さ 2 kit-wins、bootstrap の shallow union、`$schema` 特例）はコア内にコメントで明示。**挙動変更 1 件**: top-level「snapshot に無く current/new-kit が異なる値」のケースを他経路と同じ型別ディスパッチに統一 — 旧実装は array/object も生 JSON のまま scalar プロンプトに落とし、非対話では kit が新設したキー（例: v0.20 → 最新の `permissions`）をユーザー版で丸ごと握り潰していたが、array は要素マージ・object は再帰マージで両取りするようになる
- **`run_update` をフェーズ単位の関数に分割（#97）**: 約 245 行の単一関数を `_update_phase_settings` / `_update_phase_claude_md` / `_update_phase_content` / `_update_phase_hooks` / `_update_phase_snapshot` / `_update_report` へ分割（本体 33 行）。phase コメントと進捗表示 1-5 のずれも解消
- **wizard の設定キーをレジストリ一元化（#98）**: `wizard/registry.sh` の `_CONFIG_KEYS` 単一レジストリから `_CONFIG_ALLOWED_KEYS` / `_CONFIG_SAVE_KEYS` をループ生成（生成結果は旧手書きリストと完全一致を検証済み）。新 ENABLE_* キーの追加はレジストリ 1 箇所 + i18n のみに。リセット処理の重複 2 箇所を `_reset_user_choices()` に統合、profile 読込の逐語重複（legacy formatter 判定含む）を `_load_profile_preserving_values()` に共通化
- **対話プロンプトの入力をテスト可能に抽象化（#96）**: lib/deploy.sh の `/dev/tty` 直読み 2 箇所を `${_TTY_INPUT:-/dev/tty}` 注入式へ変更（既定動作は不変）。CLAUDE.md 移行の対話ループを `_claude_md_migration_prompt` として分離し、[M]erge / [S]kip / [O]verwrite / [N]ew-only の各分岐に自動テストを追加
- **scenario CI の shard を再配分（#103）**: 45 シナリオ中 21 が集中していた update グループを `update`（更新フロー系 11 件）と `update-merge`（3-way merge・CLAUDE.md セクション・スナップショット系 10 件）に分割。最長 shard の実測時間が 2 分 28 秒 → 1 分 18 秒（約 53%）に短縮

### Added
- **埋め込みコピーの CI 同期検証（#99）**: `_safe_install_dir`（4 コピー）と `_clone_to_temp_and_swap`（3 コピー）の関数本体を正規化比較するテストを追加（片側だけ変更すると CI が落ちる。ミューテーションテストで検証済み）。install.sh の update 自動検出ロジックを `_resolve_setup_args()` として関数抽出し、fake manifest による 6 ケースの挙動テストと fake git による end-to-end テストを追加
- **merge 統合の回帰テスト**: 空 snapshot の 3way ≡ bootstrap 一致テスト、型別ディスパッチ統一の pin テスト、深さ 2 kit-wins の pin テスト等 10 件（unit テスト計 344 件 Pass）

## [0.55.0] - 2026-06-12

リファクタリング Issue #78〜#103 の一括対応。12 領域の並列監査（130 件の検証済み findings）に基づき、壊れていた hook の修正・update 経路の堅牢化・常時コンテキストの削減・大規模な dead code 整理・テスト基盤の刷新を行った。

### Fixed
- **codex-setup / plugin インストールの正確性を修正（#78）**: `claude plugin list` の判定を非アンカー `grep -qw "codex"` から行頭トークンを正確にパースする `_claude_plugin_list_has()`（`name@version` 形式・bullet プレフィックス対応）へ変更し、別 plugin 名への部分一致誤判定を解消。legacy Codex MCP の削除は plugin インストール成功を確認した後にのみ実行（CLI インストール失敗時に bare `return`（=0）で成功扱いになり MCP だけ消える事故を防止）。plugin install / marketplace add の失敗時は捕捉した CLI 出力を表示して警告（無音失敗の解消）。API キー検証失敗時の再入力ループの `continue` 漏れも修正
- **strategic-compact のカウンタが一度も累積しない問題を修正（#79）**: カウンタファイル名が hook 呼び出しごとに変わる `$$`（PID）キーだったため毎回 1 にリセットされ、compact 提案が一度も発火しなかった。stdin の `session_id` をサニタイズしてキーにする方式へ変更
- **pr-creation-log の hook スキーマ不一致を修正（#79, #103）**: 存在しない `tool_output.output` を参照していたため PR URL を一度も抽出できなかった。実スキーマの `tool_response.stdout` / `tool_response.stderr` を読む外部スクリプト `log-pr.sh` へ移行（legacy 経路は `PR_CREATION_LOG_LEGACY=1` で共用）。捏造スキーマ前提だったテストは実 hook 入力 fixture ベースに是正
- **memory-persistence の Stop hook 誤用を再設計（#80）**: 応答完了ごとに発火する `Stop` で session-end 処理を行っていたため空のセッションノートが毎ターン量産されていた。`SessionEnd` へ移行し、session-end は既存ノートの更新と 30 日超 `.tmp` の掃除のみ。session-start はノート先頭 80 行を stdout（コンテキスト）へ出力
- **3-way merge が JSON の `false` 値を「キー欠落」と同一視するバグを修正（#81）**: `jq` の `.[$k] // empty` は `false`/`null` でも empty になるため、`false` 設定キーの競合解決が破壊されていた（keep-mine でキー消失等）。`merge_settings_3way()` / `_merge_object_3way()` / `_merge_settings_bootstrap()` を `has($k)` 判定へ修正し、user 変更・両方変更・bootstrap の各分岐の回帰テストを追加（修正前コードで FAIL することを確認済み）
- **dry-run が実 `~/.claude` 全体を temp へ丸ごとコピーする問題を解消（#82）**: `projects/` のセッション履歴等までコピーしていたため遅く、プライバシー面でも不要だった。キット関連ファイル＋manifest 記載ファイルの選択コピーへ変更（manifest 不在の fresh-with-existing 経路では既存の agents/ 等キット関連ツリーもコピーし、merge-aware 配備のプレビュー精度を維持）
- **wizard の `--hooks` CLI 指定が保存 config に上書きされる問題を修正（#83）**: トークン表の不一致で `safety-net` / `pre-commit` の CLI 指定が override として記録されなかった。`HOOK_KEYS` / `HOOK_TOKENS` レジストリ駆動に一元化
- **フォント直接ダウンロード経路を修復（#84）**: IBM Plex Mono の URL（`fonts.google.com/download`）が HTML を返すようになり展開が必ず失敗していた。GitHub Releases の固定 zip へ変更し、zip マジックバイト検証を追加。`lib/fonts.sh` の素の `timeout` は `_run_with_timeout` へ修正
- **install.sh の再 clone フォールバックが既存インストールを消失させる問題を修正（#85）**: pull 失敗時に `rm -rf` → `git clone` の順だったため、ネットワーク断で削除だけ成功していた。temp clone 成功後に入れ替える `_clone_to_temp_and_swap()` へ変更（`install.ps1` の WSL / Git Bash 埋め込みも同一修正、中断残骸の自己修復掃除付き）。`.gitattributes` で Git Bash の CRLF 破損も防止
- **doc-blocker がキット自身の機能をブロックする内部矛盾を解消（#86）**: 同梱 agents / commands / skills が出力を指示する正規パス（`HANDOVER.md`、`docs/CODEMAPS/` 等）を許可リスト化した外部スクリプトへ移行
- **web-content-extraction の exit code 分類をエラーコードベースに修正（#88）**: 日本語エラーメッセージの部分文字列マッチではなく url-guard の `error.code` で判定。`DEFUDDLE_MAX_REDIRECTS` の検証追加、`__HOME__` 置換の Windows パス破壊も修正
- **pre-compact-commit の `CLAUDE_PROJECT_DIR` 未設定ガードを追加（#89）**: `cd` 失敗時にカレントディレクトリで `git add -A` が走らないよう条件ガードを追加し、matcher を仕様準拠の `"*"` へ修正

### Changed
- **hook ランタイムコストを削減（#89）**: tmux-hooks の PreToolUse 2 連 spawn を単一スクリプトへ統合、SessionStart 系 hook の matcher を `"startup"` に変更（resume / compact 時の不要起動を抑止）、console-log-guard の毎ターン git 走査を `SessionEnd` へ移行、settings.json 埋め込みの inline hook 7 種をすべて `~/.claude/hooks/<feature>/` の外部スクリプトへ移行、auto-update の legacy 判定をビルド時環境変数へ変更（hook 実行ごとの `claude --version` を排除）
- **update 経路の堅牢化**: kit が配布を終了したファイルを update 時に掃除する retired-file sweep を追加。掃除は保護付き — kit が今も配布しているファイルのユーザー削除は retire と区別して snapshot baseline を保持（削除保護フローを維持）、ローカル変更のある retired ファイルは警告して温存、空になったディレクトリは削除。manifest に `claude_dir` を記録し dry-run プレビューでも削除を正しく報告。git-push-review の hook スクリプトを `_FEATURE_SCRIPT_ORDER` レジストリ経由で update 配備・manifest 追跡の対象化（従来は fresh install のみ配備され、update 後の settings.json が存在しないスクリプトを参照し得た）。manifest v1 旧インストールの statusLine が retired な bash 実装を指したままになるケースは現行実装へ自動移行
- **Node.js の既定インストールメジャーを 20（EOL）→ 24 に引き上げ（#87）**: `check_node()` が既存 node のメジャーを検証し 22 未満は再インストールを試行。nvm installer を v0.40.5 へ更新、`install.ps1` の Node 直接インストールを setup.sh 検証へ一本化
- **standard プロファイルの既定 plugin を削減（#90）**: 常時コンテキスト負荷の大きい `pr-review-toolkit` / `claude-md-management` / `superpowers` / `document-skills` / `example-skills` を full のみの既定に変更（standard では明示選択で導入可能）。README のプラグイン表・個数も同期
- **web-content-extraction の配備・更新コストを削減（#91）**: `node_modules/` / `logs/` / `*.bak` を配布対象から除外、runtime 自動更新が書き換える `package.json` / `package-lock.json` は競合扱いせず snapshot には kit 版を保存（baseline 汚染による翌 update の巻き戻りを防止）、`jsdom` / `defuddle` の import 遅延化、自動更新に中断検出＋再開時のテストゲートを追加
- **rules/ を全面刷新（#92, #90）**: 常時注入される全 11 ファイル約 493 行を、陳腐化したモデル名・実装と乖離した hook 記述を排した簡潔な構成へ縮減。`config/permissions.json` から廃止ツール名（`MultiEdit` / `LS` / `TodoRead`）を削除
- **agents/ を全面刷新（#93）**: 上流プロジェクト残骸の除去と大幅スリム化（9 agent 合計約 3,300 行削減）、6 agent の model を `opus` → `sonnet` に変更
- **commands / skills / memory を整理（#94）**: 例示肥大の削減（計約 1,500 行）、memory/ ドキュメントの実態同期
- **uninstall を manifest 駆動化（#99）**: ランタイム生成物の削除を manifest の `cleanup_paths` 読み取りへ変更（旧 manifest 向けフォールバック維持）、削除前に `_safe_cleanup_path()` で検証、glob 掃除を空白を含むパスでも安全な実装へ
- **CI を分割・高速化（#103）**: unit と scenario を別ジョブ化し、scenario を `core` / `update` / `features` の 3 shard で並列実行（`SCENARIO_GROUP` は allowlist 検証付き — 未知値は fail-open せず即エラー）
- **内部リファクタ（ユーザー動作不変）**: setup.sh 後半約 280 行を `setup_main()` 等へ関数化（#95）、lib/deploy.sh の `build_claude_md` 二重実装統合と semver 判定共通化（#96 の一部）、lib/update.sh の hook 配備 registry 駆動化と `eval` 排除（#97 の一部 — 3-way merge の単一実装統合は継続課題）、wizard.sh（1,307 行）を registry / steps に 3 分割し hook キーを `HOOK_KEYS` / `HOOK_TOKENS` レジストリへ一元化（#98 の一部 — `ENABLE_*` 設定キーの完全レジストリ化は継続課題）、install.sh の `install_main()` 関数化と更新自動検出の整理（#99 の一部 — `_safe_install_dir` 埋め込みコピーの単一ソース化は継続課題）、prerequisites / fonts の重複統合（#100）

### Removed
- **dead code を一掃（#101）**: 旧 bash 版ステータスライン `statusline-command.sh`（Python 版が正）、`skills/strategic-compact/suggest-compact.sh`（重複コピー）、`skills/continuous-learning`（未参照 skill）、実装済み計画書 `docs/superpowers/`、`lib/template.sh` の参照ゼロ関数、未使用 i18n 文字列、profiles の廃止キー `AGENTS_MD` を削除
- **`commands/code-review.md` を削除（#94）**: 公式 `code-review` plugin と機能重複のため

### Added
- **hook 実スキーマ fixture によるテスト基盤（#103）**: Claude Code が実際に渡す hook 入力 JSON を `tests/fixtures/hooks/` として固定化し、全 hook スクリプトを実入力で検証する `test-hook-fixtures.sh` を追加。日本語経路のシナリオテスト（`fresh-install-ja`）も追加
- **回帰テストを大幅追加**: retired-file sweep / git-push-review update 配備 / statusline 移行 / merge false 値の全分岐 / fonts / install-bootstrap / codex-setup / wizard / setup / deploy / update / dryrun / i18n ほか（unit テスト計 298 件 Pass）

### Docs
- **ドキュメントと実態を同期（#102）**: CLAUDE.md を現行アーキテクチャ（wizard 分割 / `setup_main` / `_FEATURE_SCRIPT_ORDER` / `install_selected_plugins`）へ更新、README（ja/en）のフック数・プラグイン構成を同期、`docs/wizard-config-mapping`（ja/en）を更新

## [0.54.0] - 2026-06-11

### Changed
- **グローバル CLAUDE.md に注入される feature partial を最小化（Fable 5 セーフティ分類器の誤検知対策）**: Claude Code の新モデル Fable 5 には cybersecurity/biology 話題向けのセーフティ分類器があり、`~/.claude/CLAUDE.md` のキット管理セクションに含まれる SSRF 防御・認証情報・セキュリティ監査等の技術記述の累積によって、無害なメッセージ（挨拶のみ等）でも "Fable 5's safety measures flagged this message" が発生し Opus へ強制切替されることを実機検証で確認した。発生条件は「Fable 5 使用 + `web-content-extraction` / `codex-plugin` feature 有効」で、トリガーは特定キーワードではなくキット管理ブロック全体の累積（キーワード除去のみでは再現が続き、ブロック最小化で解消することを段階的切り分けで確認済み）。対策として、常時コンテキストに注入される CLAUDE.md partial 4 ファイル（`i18n/{ja,en}/partials/web-content-extraction.md`、`features/codex-plugin/CLAUDE.md.partial.{ja,en}`）を「行動指針 + コマンド一覧 + 詳細はドキュメント参照」の最小構成に変更。除去した技術詳細（SSRF ガード仕様・プライベート IP 拒否・DNS リバインディング対策・失敗時フォールバック手順）は `skills/web-content-extraction/SKILL.md` の Security Rules / Failure Handling 節に既存のため情報の欠落はなし（skill は on-demand 読み込みで常時注入されない）。Codex partial の委譲基準詳細・セキュリティ注意（API キーを含めない等）は plugin 本体ドキュメントへ委譲。既存インストールには `setup.sh --update` / `/update-kit` の 3-way merge で適用される（キット管理セクションのみ更新、ユーザーセクションは保持）

## [0.53.1] - 2026-06-10

### Fixed
- **3-way merge がキー削除の代わりに literal JSON `null` を書き込むバグを修正**: `lib/merge.sh` の `merge_settings_3way()`（トップレベルキー）と `_merge_object_3way()`（env 等のオブジェクト内サブキー）で、競合解決の結果が「キーが存在しない側」（kit がキーを削除 / ユーザーがキーを削除）になった場合に、`del(.[$k])` ではなく `null` がそのまま `settings.json` へ代入されていた。代表的な影響経路: ① kit がキーを削除 + ユーザーが値を変更 + 「[U]se kit's」選択（または記憶済み use-kit preference）→ 削除したはずのキーが `"KEY": null` として残存 ② ユーザーがサブキーを手動削除 + kit 側は未変更 → update のたびに削除したキーが `null` 値で復活（このほか「ユーザーがキー削除 + kit が値変更 + keep-mine/非対話」等、解決結果が不在側になる経路すべてに同じガードが効く）。Claude Code の `env` は文字列値を想定するため `null` は不正値。代入チョークポイントで `"null"` 選択を `del` に変換する形で両関数を修正し、回帰テスト 3 件を `tests/unit/test-merge.sh` に追加（修正なしで FAIL することを確認済み）。なお `_merge_settings_bootstrap()` は分岐構造上 null が競合経路に到達しないため対象外

## [0.53.0] - 2026-06-10

### Fixed
- **safety-net の `cc-safety-net` バイナリを自動インストールするように修正（#68）**: これまで safety-net feature は hook 定義と STRICT env を `settings.json` に配置するだけで、hook が呼び出す `cc-safety-net` バイナリ自体はインストールしていなかった。#67 の matcher 修正で hook が実際に発火するようになった結果、バイナリ不在環境では `command not found`（deny JSON が出力されない）となり、**保護が黙って無効化（silent fail-open）** されていた。`setup.sh` に `maybe_install_cc_safety_net()` を追加し、feature 有効かつバイナリ未導入のとき `npm install -g --ignore-scripts --no-audit --no-fund cc-safety-net` で自動導入する（`lib/prerequisites.sh` の `check_cc_safety_net()`、Biome と同パターン + WCE と同水準のサプライチェーン hardening。`--ignore-scripts` でも bin link は npm の reify ステップで作成されるため動作に影響なし）。npm prefix が書き込み不可・npm 不在などで失敗した場合は警告して継続（非致命）し、手動インストール手順を案内。dry-run では `[WOULD RUN]` ログのみ、テストハーネスは `SAFETY_NET_SKIP_NPM_INSTALL=1` でスキップ

### Changed
- **STRICT env に正準名 `CC_SAFETY_NET_STRICT` を追加（legacy 名は互換のため併置）**: upstream の正準環境変数は `CC_SAFETY_NET_STRICT` で、従来の `SAFETY_NET_STRICT` は legacy alias。一方、旧バイナリ（0.7.x 等）は legacy 名しか認識せず、`setup.sh` はバイナリ既存時にインストールをスキップするため、正準名への置き換えだけでは既存環境の strict mode が黙って無効化される（Codex レビュー指摘・0.7.1 で実証）。このため `features/safety-net/hooks.json` は両方の名前を `"1"` で設定する: 新バイナリ（1.x）は正準名を優先し、旧バイナリは legacy 名で fail-closed を維持。既存インストールは update の 3-way merge で追従する。**注意**: `SAFETY_NET_STRICT` の値を手動変更していた場合（例: `"0"` で fail-closed を無効化）、1.x バイナリでは新たに追加される正準名 `CC_SAFETY_NET_STRICT="1"` が legacy 名より優先されるため strict mode が再有効化される（安全側への変化）。カスタム値を維持したい場合は `~/.claude/settings.json` の `CC_SAFETY_NET_STRICT` に再設定すること
- **cc-safety-net のリポジトリ URL を更新**: upstream が `kenryu42/claude-code-safety-net` から `kenryu42/cc-safety-net` にリネームされたため、README（ja/en）・CLAUDE.md のリンクを新 URL へ更新（旧 URL も GitHub のリダイレクトで到達可能）

### Added
- **`uninstall.sh` に cc-safety-net の削除プロンプトを追加**: npm グローバルに `cc-safety-net` が存在する場合、削除するか確認する（他の AI CLI でも使われ得るため既定は残す）。削除失敗は非致命で手動コマンドを案内
- **unit テスト**: `tests/unit/test-safety-net-install.sh` を追加（hooks.json の env / matcher / コマンド、profiles 配線、setup.sh / prerequisites.sh / uninstall.sh の自動導入配線、`check_cc_safety_net()` の stub npm による機能テスト）

## [0.52.3] - 2026-06-10

### Fixed
- **doc-blocker が Claude Code の auto-memory 書き込みをブロックしていた問題を修正**: doc-blocker hook（PreToolUse / Write）の除外条件に `~/.claude/projects/<プロジェクト>/memory/` 配下を追加。Claude Code 本体の永続メモリ機能（`MEMORY.md` および各メモリファイル）への `.md` Write が `exit 2` でブロックされ、メモリが保存できなかった。通常の `.md`/`.txt` 散乱防止と README/CLAUDE/AGENTS/CONTRIBUTING の除外は従来どおり維持

## [0.52.2] - 2026-06-10

### Fixed
- **web-content-extraction の堅牢化（レビュー追補）**: env 上限値（`DEFUDDLE_MAX_PDF_PAGES` / `DEFUDDLE_MAX_PDF_TEXT_CHARS` / `DEFUDDLE_MAX_BYTES` / `DEFUDDLE_TIMEOUT_MS`）を `parsePositiveInt` で検証し、非数値・0・負などの不正値で上限が無効化される fail-open / fail-broken を防止。PDF 抽出全体を `withSilencedStdout` で包み、pdfjs のログによる stdout(JSON) 汚染を防止（`defuddle-core` と対称化）。自動更新フック（`update-deps.mjs`）と deploy / CI の `npm install` / `npm ci` に `--ignore-scripts` を付与し、依存の lifecycle script 経由のサプライチェーン攻撃面を縮小。`assertPublicUrl` の DNS 事前チェック（公開ホスト名→プライベート IP 解決の拒否）を `dns.lookup` モックで検証するテストを追加

## [0.52.1] - 2026-06-09

### Fixed
- **hook の matcher を Claude Code 仕様（tool 名マッチ）に修正（#67）**: base settings および `features/*/hooks.json` の多くの hook が matcher に `tool == "Bash" && tool_input.command matches "..."` のような **boolean 式**を使っていたが、Claude Code の matcher は tool 名への完全一致 / `|` 区切り / 正規表現のみをサポートするため、これらは正規表現として tool 名に評価され**一切マッチせず hook が発火していなかった**。全 hook の matcher を tool 名形式（`"Bash"` / `"Write"` / `"Edit"` / `"Edit|Write"`）へ修正。対象: `safety-net` / `doc-blocker` / `tmux-hooks`（dev サーバーブロック・reminder）/ `git-push-review` / `prettier-hooks` / `console-log-guard` / `biome-hooks` / `doc-size-guard` / `pr-creation-log`（通常・legacy）/ `strategic-compact`
- **matcher が担っていた tool 入力フィルタをスクリプト内 stdin 判定へ移設**: matcher は tool 名しか絞れないため、`tool_input.command` / `tool_input.file_path` による絞り込みを各 hook スクリプト内（`jq` で stdin JSON を判定）へ移動。これにより `tmux-hooks` の dev サーバーブロックが全 Bash をブロックする・`prettier`/`biome`/`console-log-guard` が全ファイルで走る・`doc-size-guard` が全 Write で走る、といった広すぎる発火を防止
- **ブロック用 exit code を 2 に修正**: `doc-blocker` と `tmux-hooks` の dev サーバーブロックが `exit 1`（Claude Code では non-blocking でツール実行は継続）だったため、`exit 2`（ブロック）へ修正。matcher 修正だけではブロックとして機能しなかった問題を解消
- **`strategic-compact` の matcher が全ツールにマッチしていた問題**: `tool == "Edit" || tool == "Write"` の `||` が正規表現の空選択肢となり全ツールにマッチしていたため、`"Edit|Write"` へ修正。手動設定例（`SKILL.md`）の matcher も同様に修正
- **`git-push-review` の hook 化**: hook 実行環境には対話 TTY が無く `read -r` が機能しないため、`git push` 検出時に**非ブロッキングのレビュー喚起メッセージ**を stderr へ出す形に修正
- **`tmux-hooks` dev サーバーブロックの自己ブロック（デッドロック）解消 + 過剰許可是正**: matcher 修正で hook が実際に発火するようになった結果、ブロック時に案内する推奨コマンド `tmux new-session -d -s dev "npm run dev"` 自体が `npm run dev` に再マッチして `exit 2` され、推奨どおり tmux で dev サーバーを起動できないデッドロックが顕在化していた。tmux 外（`$TMUX` 無し）かつ tmux 起動形（`new-session`/`new`/`send-keys`）でない素の dev コマンドのみをブロックするガードを追加（コマンドに `tmux` の語を含むだけで回避される過剰許可も防止）

## [0.52.0] - 2026-06-09

### Added
- **web-content-extraction スキル（Defuddle ベース Web 取得標準レイヤー）**: URL・公式ドキュメント・ブログ・ニュース・OSS ページを読むとき、生 HTML を直接読まずに [Defuddle](https://github.com/kepano/defuddle) で本文を Markdown/JSON 化してから読むための実行スキルを追加（`standard`/`full` で導入）。既存スキルと異なり **実行スクリプト + npm 依存（`defuddle` / `jsdom` / `pdfjs-dist` / `undici`）を持つ「重い」スキル**。公開 URL 取得（`scripts/defuddle-url.mjs`、SSRF 防御・PDF 対応）とローカル HTML 抽出（`scripts/defuddle-file.mjs`、外部通信なし・PDF 拒否）を提供。**Node.js 22+ が必要**（CI で 22/24 をテスト）。Node 未検出環境では URL/PDF 機能を「Node 未検出」と明示して無効化し、インストールは失敗させない
- **コマンド3種**: `/web-article`（記事の構造的要約・事実と意見の分離）、`/oss-analyze`（OSS を技術×導入判断で整理、GitHub は raw README/メタ併用）、`/web-source-review`（情報源の信頼性評価）。いずれも `$ARGUMENTS` を bash へ直接展開せず、単一 http(s) URL 検証 → 単一引数渡しの command injection 対策を保持
- **web-content-update feature（opt-in 自動更新フック）**: SessionStart で `update-deps.mjs` を async 実行し、スキルの依存（`defuddle`/`jsdom`/`pdfjs-dist`）を latest 追従更新。24h スロットル・1h backoff・`wx` atomic lock（stale 30 分で奪取）・**`npm test` テストゲート + 失敗時ロールバック（`npm ci`）**。ゼロトラスト観点から **既定 OFF（`full` のみ既定 ON、`minimal`/`standard` は opt-in）**。`undici` は自動更新対象に含めず手動更新（`npm run update:deps`）
- **CLAUDE.md 標準ルール（i18n 経由・INSTALL_SKILLS ゲート）**: `i18n/{ja,en}/CLAUDE.md.base` の kit-managed 区画に `{{FEATURE:web-content-extraction}}` マーカーを追加し、`i18n/{ja,en}/partials/web-content-extraction.md` の本文をスキル導入時のみ注入。`minimal`（スキル未導入）では注入せずマーカーを除去
- **依存解決の配線**: `setup.sh`（fresh / fresh-with-existing / update / dry-run の全経路）でスキル配置後に `npm ci --omit=dev` を実行する `maybe_install_web_content_deps()` を追加。Node/npm 未検出時は警告して継続（非致命）、dry-run は `[WOULD RUN]` ログのみ、テストハーネスは `WCE_SKIP_NPM_INSTALL` でスキップ
- **CI / テスト**: `tests/unit/test-web-content-extraction.sh`（スキル配置・registry 配線・hooks.json・settings/CLAUDE.md ゲートの検証）と、Node 22/24 マトリクスでスキルの `node --check` + `npm ci` + `npm test` を回す `.github/workflows/skill-web-content-extraction.yml` を追加

### Security
- **非フェッチ安全 DOM**: 自前構築の JSDOM を `defuddle/node` に渡し（`resources:'usable'`/`runScripts` を付けない）、サブリソース外部取得・ページ内スクリプト実行を行わない（`linkedom` は `defuddle/node` 非互換のため jsdom 採用）
- **SSRF 多層防御**: http(s) 限定・認証情報付き URL 拒否、IPv4 private/reserved 全域 + IPv6 default-deny（`2000::/3` のみ許可、Teredo/6to4/NAT64/site-local 等を除外）をバイト単位判定。`undici` の guarded dispatcher で接続 IP を pin（DNS リバインディング/TOCTOU 対策）、リダイレクトは各ホップ再検査（https→http ダウングレード拒否）、本文はストリーム上限。`ALLOW_PRIVATE_URLS=true` 時のみ解除し stderr 監査
- **PDF 安全抽出**: pdfjs-dist legacy + デフォルト Node data factory が `cMapUrl` 絶対パスから CMap を読んで CJK 対応（外部通信なし）、ページ/文字数上限（解凍爆弾対策）、`loadingTask` を try/finally で必ず destroy。stdout は JSON 専用

### Notes
- アンインストール: `uninstall.sh` がスキルの `node_modules/`・`logs/`（manifest 非追跡）を明示削除
- 配布物に `node_modules/`・`logs/`・`*.bak` を含めない（`.gitignore` に追加）

## [0.51.1] - 2026-05-31

### Added
- **mattpocock/skills 評価レポート（見送り判断）**: [mattpocock/skills](https://github.com/mattpocock/skills)（commit `e3b90b5`）を StarterKit に取り込むか調査し、`docs/mattpocock-skills-evaluation.md` を新規追加。14 skill を個別評価した結果、過半が既存資産（常時起動 `superpowers` + キット独自の `/tdd` `/plan` `/handover` 等）と重複・競合し、ネイティブ plugin 統合は `marketplace.json` 不在でブロック、公式導入は第三者製 `npx skills` installer 依存であることから **見送り（案 D）** を推奨。キット本体（`setup.sh` / `config/` / `commands/` / `skills/` / `features/`）は不変。将来 `marketplace.json` が上流に追加された場合の再評価トリガーも記載

## [0.51.0] - 2026-05-20

### Added
- **GitHub Spec Kit 統合プロポーザル**: 仕様駆動開発（SDD）ツールキットである [GitHub Spec Kit](https://github.com/github/spec-kit) を StarterKit と並存させるための薄い導線として `/spec-kit-init` コマンドを追加。`specify-cli` 本体は本キットがインストールせず、`uv tool install specify-cli` でユーザー側に入れる前提。コマンドは前提条件チェック → `specify init --integration claude` 案内 → cn-memory との責務分離説明 → SDD ワークフロー誘導の 5 ステップで構成
- **評価レポート**: `docs/spec-kit-evaluation.md` を新規追加。Spec Kit v0.8.11 を実プロジェクトで `constitution → specify → clarify → plan → tasks` まで走破し、各コマンドを 5 段階評価。グローバル `~/.claude/` への書き込みゼロを実測確認、StarterKit との衝突マトリクス、cn-memory との責務分離方針、フル統合（案A）/隔離（案B）/方法論吸収（案C）の 3 案比較を含む
- **CLAUDE.md kit-managed セクション拡張**: `i18n/{en,ja}/CLAUDE.md.base` に Spec Kit との並存規約を 3 行追加。`<!-- SPECKIT START --> ... <!-- SPECKIT END -->` マーカーが `<!-- BEGIN STARTER-KIT-MANAGED --> ... <!-- END STARTER-KIT-MANAGED -->` と共存可能であること、プロジェクトローカル constitution が cn-memory のグローバル規約を上書きする優先順位を明示

## [0.50.2] - 2026-05-15

### Fixed
- **macOS bash で PATH 永続化先を修正**: `$SHELL` が bash の macOS 環境では `~/.bash_profile` と `~/.bashrc` の両方に `~/.local/bin` や Homebrew Node.js の PATH を追加するよう変更。Ghostty などの bash login shell と通常の bash の両方で `claude` が見つからない問題を解消

## [0.50.1] - 2026-05-15

### Fixed
- **macOS 初回セットアップ時の Bash 4+ 検出を堅牢化**: Homebrew 標準配置の Bash 4+ 候補を明示的に検証してから `setup.sh` を re-exec するよう変更。非数値のバージョン出力を拒否し、`/bin/bash` が Bash 3.2 の環境でも安全に Bash 4+ を探せるよう改善
- **dry-run 中の Bash 自動インストールを抑止**: Bash 4+ が未導入の dry-run では package manager による Bash インストールへ進まず、副作用なしで失敗するよう変更

## [0.50.0] - 2026-04-13

### Added
- **Biome hooks と条件付き自動インストール**: `biome-hooks` feature を追加し、JS/TS の `Edit` / `Write` 後に `biome check --write` を実行可能にした。`full` profile では Biome を既定有効にし、`biome` が未導入なら `brew install biome` を先に試行、失敗時のみ `npm install -g @biomejs/biome` にフォールバックする。standard/minimal/custom では Biome を明示有効化した場合のみ自動インストールを試行する

### Changed
- **formatter hook の排他制御を追加**: `prettier-hooks` と `biome-hooks` に相互 conflict を定義し、saved config / update / non-interactive / CSV hooks を含む全設定経路で両方が同時有効のまま残らないよう wizard 側で正規化する

## [0.49.1] - 2026-04-13

### Changed
- **CLAUDE.md 更新**: Feature Recommendation System のアーキテクチャ概要を Notable Features に追加。Execution Flow に `_detect_and_write_pending_features` を追加。「Adding a New Feature」チェックリストに `displayName`/`description` 整備と recommendation 除外の確認項目を追加

## [0.49.0] - 2026-04-13

### Added
- **/update-kit で pending feature の対話的レビュー**: update 完了後に `pending-features.json` を検出し、各新機能について「有効にする / 今はいい / 今後聞かない」を Claude が対話的に提示。有効化時は `setup.sh --update` を再実行して 3-way merge 経由で settings.json を安全に再生成

## [0.48.0] - 2026-04-13

### Added
- **update 時の pending 検出と SessionStart 通知**: `setup.sh --update` 後に新機能を自動検出し `pending-features.json` を生成。SessionStart hook で新機能の名前・概要を通知し `/update-kit` への誘導を表示。通知は日本語/英語対応、4件以上は先頭3件+省略表示。Full profile は全自動有効化のため通知なし

## [0.47.0] - 2026-04-13

### Added
- **Feature Recommendation データ基盤**: `DISMISSED_FEATURES` CSV による dismiss 管理、`ENABLE_FEATURE_RECOMMENDATION` フラグ、既存ユーザー向けマイグレーションロジックを追加。`lib/recommendation.sh` にヘルパー関数を配置。`profiles/*.conf` / `wizard.sh` / `i18n` を更新
- **feature.json スキーマ正規化**: `pre-compact-commit` と `statusline` の `feature.json` に不足していた `displayName` を追加し、全 feature で統一スキーマに正規化

## [0.46.0] - 2026-04-13

### Added
- **effortLevel のデフォルトを high に設定**: `settings-base.json` に `"effortLevel": "high"` を追加。全プロファイル共通で Claude の推論深度を high に固定。ユーザーは settings.json で個別に上書き可能

## [0.45.1] - 2026-04-13

### Changed
- **GitHub Actions を SHA pinning に変更**: `actions/checkout`, `actions/cache`, `ludeeus/action-shellcheck` をタグ指定からコミット SHA 固定に変更し、サプライチェーン攻撃リスクを低減
- **Dependabot で GitHub Actions の自動更新を有効化**: `.github/dependabot.yml` を追加し、SHA pinning されたアクションの週次自動更新 PR を生成

## [0.45.0] - 2026-04-03

### Fixed
- **saved config の空値が profile default を上書きする問題を修正**: `_safe_source_config()` で空値をスキップし、`save_config()` で空値を書き出さないよう変更。新機能の `ENABLE_*` フラグが update path で正しく採用されるようになる。`SELECTED_PLUGINS=""` 等の正当な空値は `_CONFIG_EMPTY_ALLOWED_KEYS` 定数で例外管理

## [0.44.0] - 2026-04-03

### Changed
- **No Flicker モードを standard プロファイルでも有効化**: `CLAUDE_CODE_NO_FLICKER=1` を standard/full 両プロファイルでデフォルト有効に変更

## [0.43.1] - 2026-04-03

### Fixed
- **legacy 24h キャッシュが auto-update の hook スクリプト差し替えを阻害する問題を修正**: `setup.sh --update` 実行時に旧版 auto-update.sh が使用する `~/.claude/.starter-kit-update-cache` を削除するよう変更。v0.43.0 の `kit_owned` 修正が実際に適用されるために必要な前提条件

## [0.43.0] - 2026-04-03

### Changed
- **bootstrapped snapshot 環境での hook スクリプト更新動作を変更**: `_update_file()` に `kit_owned` フラグを追加。bootstrapped snapshot（初回 update 等ベースラインが存在しない状態）で `setup.sh --update` を実行した際、hook スクリプト（auto-update, statusline 等）の kit 管理ファイルが interactive/non-interactive を問わず最新版に差し替わるよう変更。これにより auto-update hook が自身を更新できない問題を解消

## [0.42.0] - 2026-04-03

### Added
- **No Flicker モード**: Claude Code の実験的フリッカー防止レンダラー (`CLAUDE_CODE_NO_FLICKER=1`) を feature toggle として追加。full プロファイルで有効、minimal/standard では無効

## [0.41.0] - 2026-04-01

### Changed
- **PR creation hook を限定実行へ最適化**: `pr-creation-log` に hook-level `if` と `async` を導入し、`gh pr create` 以外の Bash 実行では hook を起動しないよう変更
- **PR creation hook の shell を簡素化**: shell 内の `gh pr create` 再判定を削除し、PR URL 抽出だけに責務を絞って後処理を軽量化
- **旧版 Claude Code へ安全にフォールバック**: `2.1.89` 未満では `pr-creation-log` を legacy hook 形状で生成し、`if` / `async` 非対応環境でも従来挙動を維持

## [0.40.0] - 2026-04-01

### Changed
- **skill frontmatter を限定強化**: 同梱 skill すべてに `when_to_use` を追加し、Claude Code が起動条件を判断しやすい形に整理
- **背景 skill を slash menu から除外**: `continuous-learning` に `user-invocable: false` を追加し、hook 連携前提の skill を前面に出さないよう調整
- **skill 作成ガイドを明文化**: README と architecture 文書に、starter-kit が推奨する最小 frontmatter セット (`name` / `description` / `when_to_use`) と `argument-hint` / `user-invocable` の使い分けを追記

## [0.39.0] - 2026-04-01

### Changed
- **auto-update を session 境界の async 実行へ移行**: `SessionStart` に加えて `SessionEnd` でも毎回更新確認を行い、hook-level `async: true` で非同期実行するよう変更
- **24時間キャッシュを廃止**: Claude Code `2.1.89+` では 24h TTL をやめ、`~/.claude/.starter-kit-update.lock/` による重複実行防止へ移行
- **更新確認の頻度を変更**: Claude Code `2.1.89+` では 24h に 1 回ではなく、session 境界ごとに `git fetch --tags --quiet` を試みるよう変更
- **auto-update の健全性チェックを拡張**: update 完了後の health check が `SessionStart` と `SessionEnd` の両 hook 登録を確認するよう変更
- **旧版 Claude Code へ安全にフォールバック**: `2.1.89` 未満を検出した場合は `SessionStart` のみの旧 auto-update hook を生成するよう変更
- **非同期失敗を次回へ持ち越し**: バックグラウンド更新失敗を `~/.claude/.starter-kit-update-status` に保存し、次回 hook 実行時に 1 回だけ警告するよう変更

### Compatibility
- Claude Code `2.1.89` で確認
- auto-update は引き続き one-liner install (`~/.claude-starter-kit/.git` が存在する環境) のみで有効
- 旧版 Claude Code を検出した場合は `SessionStart` + 24h cache の旧 hook へフォールバック

## [0.38.0] - 2026-04-01

### Added
- **PostCompact hook による compact 完了通知**: `memory-persistence` に `PostCompact` を追加し、compact 後に session notes / learned context の再利用フローを案内する軽量メッセージを表示

### Changed
- **compact フロー文書を更新**: `CLAUDE.md` と `memory/context-engineering.md` に `PostCompact` を含む compact 前後の役割分担を追記
- **検証導線を更新**: ローカル検証手順に unit / scenario test を追加し、`PostCompact` は Claude Code `2.1.89` で確認済み・旧版では無視される可能性がある旨を明記

## [0.37.3] - 2026-03-31

### Added
- **自動更新ヘルスチェック**: `setup.sh --update` および `/update-kit` の完了時に auto-update が正しく動作しているかチェックし、問題があれば警告を表示。SessionStart hook の登録状態、Git リポジトリの存在、リモートとのバージョン差異を検証する

## [0.37.2] - 2026-03-31

### Fixed
- **Codex login status の stderr 出力を許容**: `codex login status` が stdout ではなく stderr に状態を出す環境でも `_codex_login_status` が正しく認証済みと判定できるよう修正

## [0.37.1] - 2026-03-31

### Fixed
- **Codex MCP cleanup の検出漏れを修正**: `claude mcp list/remove` の user-scope 固定をやめ、`~/.claude.json` 側など user 固定で見えない legacy Codex MCP も plugin 移行時に cleanup できるよう修正
- **macOS の timeout fallback で login 判定が空になる不具合を修正**: `_run_with_timeout` が stdout/stderr を保持するようにし、`codex login status` の結果を command substitution で正しく受け取れるよう修正

## [0.37.0] - 2026-03-31

### Changed
- **update / dry-run の進捗表示を改善**: `setup.sh --update` と `/update-kit` 系の更新で `Step N/M` 表示を追加し、長い処理の途中経過が見えるよう改善
- **settings.json merge の要約を追加**: 3-way merge 完了時に keep-user / kit-update / conflicts などの集計を表示し、quiet mode でも何が起きたか把握しやすく改善
- **preview 実行の見分けを改善**: dry-run 子プロセスを `Preview Mode` として明示し、対話モードのプレビュー起動前後にも案内を追加

## [0.36.0] - 2026-03-31

### Changed
- **前提ツールの自動導入を統一**: `git` `jq` `curl` GNU `sed` GNU `awk` `bash 4+` `node` `tmux` `gh` を、未導入時に自動インストールを試みる挙動に統一
- **Bash 4+ 更新導線を改善**: macOS の Bash 3.2 環境では Bash 4+ の自動導入を試した上で re-exec し、失敗時のみ手動コマンドを案内
- **セットアップ失敗条件を明確化**: `node` `tmux` `gh` `dos2unix` の自動導入に失敗した場合は、警告で継続せず明示的に失敗させるよう変更

## [0.35.0] - 2026-03-31

### Changed
- Migrated Codex integration from MCP server to official Codex Plugin (`openai/codex-plugin-cc`)
- Renamed `ENABLE_CODEX_MCP` to `ENABLE_CODEX_PLUGIN` (backward compatible — old saved configs auto-migrate)
- Simplified CLAUDE.md delegation rules (plugin's built-in skills replace manual 7-section format)
- Codex setup now uses 2-axis state detection (plugin × MCP) for safe migration

### Added
- `--codex-plugin` CLI flag (alias: `--codex-mcp` preserved for backward compat)
- Interactive migration prompt for existing Codex MCP users
- Codex plugin and legacy MCP cleanup in uninstall flow
- `codex_plugin` field in manifest for tracking

### Removed
- MCP server registration (`claude mcp add -s user codex -- codex mcp-server`)
- 7-section delegation format in CLAUDE.md partials (replaced by plugin's built-in skills)

## [0.34.0] - 2026-03-25

### Added
- **プラグイン自動更新**: `setup.sh --update` / `/update-kit` 実行時にプラグインを `claude plugin install` で再インストールし最新化。add-only 方式（ユーザー追加プラグインは保持）
- **i18n**: `STR_DEPLOY_PLUGINS_UPDATED` を en/ja に追加

## [0.33.0] - 2026-03-25

### Added
- **macOS CI**: `test.yml` を matrix 化し `macos-latest` ジョブを追加。brew cache + Bash 4+ 明示使用 + Bash 3.2 re-exec テスト
- **semver ルール**: CLAUDE.md に Versioning セクションを追加。patch/minor/major の判断基準を明文化

### Fixed
- **uninstall.sh**: CLAUDE.md のキットセクション除去を `sed` → `awk` に変更（macOS BSD sed の互換性問題を修正）

## [0.32.1] - 2026-03-25

### Changed
- **wizard.sh リファクタリング**: `HOOK_LABELS` 二重定義を `_init_hook_labels()` に統一、`save_config()` をキー配列ループ化、`_prompt_yes_no()` 抽出で yes/no ステップを簡素化 (1117→1099 行)

## [0.32.0] - 2026-03-25

### Changed
- **setup.sh 分解**: ビルド・デプロイ関数群 (~700 行) を `lib/deploy.sh` に抽出。setup.sh はオーケストレーション専用 (585 行) に
- **レガシーラッパー削除**: `build_settings()` / `build_settings_to_file()` を削除し、`build_settings_file()` に統一
- **CLAUDE.md**: sourcing 順序・Architecture セクション・Adding a New Feature セクションを実態に合わせて更新

## [0.31.0] - 2026-03-25

### Added
- **単体テスト基盤**: 82 本の関数レベル単体テストを追加（template, snapshot, merge, json-builder, features, detect, prerequisites, wizard-utils）。`tests/run-unit-tests.sh` ランナーと `tests/unit/` ディレクトリ構成
- **テストヘルパー拡充**: `assert_equals`, `assert_not_equals`, `assert_matches`, `assert_empty`, `assert_not_empty`, `run_func` を `tests/helpers.sh` に追加

### Fixed
- **`assert_json_has_key` の false/null 誤判定**: `jq -e` → `jq -e '($key) != null'` に修正。値が false/null のキーでも正しく存在検出
- **`assert_file_contains` の正規表現マッチ**: `grep -q` → `grep -qF` に修正。リテラル文字列マッチに統一

### Changed
- **CI**: `.github/workflows/test.yml` に単体テストステップを追加（シナリオテストの前に実行）

## [0.30.1] - 2026-03-25

### Fixed
- **CLAUDE.md スナップショットの二重マーカー自己修復**: `_snapshot_claude_md()` の書き込み後に BEGIN マーカーの数を検証し、複数ペアが検出された場合は最初のペアだけを再抽出して自動修復。v0.30.0 以前のバグでスナップショットに二重マーカーが残った環境で、update のたびに false conflict が発生する問題を解消
- **`grep -cF || echo 0` の二重出力バグ修正**: コマンド置換内の `|| echo 0` が `"0\n0"` を生成する問題を `lib/snapshot.sh` / `lib/template.sh` で統一修正

## [0.30.0] - 2026-03-24

**大規模リファクタリングマイルストーン** (v0.20.4 → v0.30.0)

### Added
- **Feature registry** (`lib/features.sh`): `declare -A _FEATURE_FLAGS`, `_FEATURE_HAS_SCRIPTS`, `_FEATURE_ORDER` で 12 feature を一元管理。新 feature 追加時の編集ファイル数を 16-19 → 5 に削減
- **`_add_to_path_now_and_persist()`**: 即時 export + RC 永続化を統合
- **`_check_major_upgrade()`**: semver メジャーバージョン変更検出 + 復旧案内
- **Dirty check**: 全更新経路（install.sh, install.ps1, auto-update.sh, /update-kit）で git dirty preflight
- **シナリオテスト基盤**: 28 テスト（27 PASS + 1 SKIP）+ CI workflow
- **ヘッダーコメント + 契約定義**: 全 lib ファイルに Requires/Uses/Sets/Exports/Dry-run 分類

### Changed
- **Bash 4+ 必須化**: 二段階ブート（Stage 1: Bash 3.2 互換 → re-exec → Stage 2: Bash 4+）
- **`build_settings_file()` 統合**: `build_settings()` + `build_settings_to_file()` の ~140行重複を registry ループに統合
- **`deploy_hook_scripts()` 統合**: mode 引数（simple/merge-aware）、`_deploy_hook_scripts_safe()` 削除
- **Codex MCP コード分離**: setup.sh から ~420行を `lib/codex-setup.sh` に移動
- **関数一元化**: `_merge_settings_bootstrap()` → merge.sh、`_user_section_heading()` → template.sh、`_get_shell_rc_file()` → prerequisites.sh
- **ghostty.sh HackGen 重複関数削除**: fonts.sh の `install_hackgen_nf()` を使用。`_ghostty_ensure_brew()` → `_ensure_homebrew()` に統一

### Removed
- 未使用 i18n 文字列 31 個を en/ja から削除

## [0.24.0] - 2026-03-24

### Changed
- **PATH 共通化**: `_add_to_path_now_and_persist()` を prerequisites.sh に追加。即時 `export PATH` + RC ファイル永続化を一関数に統合。setup.sh の 5 箇所の inline PATH export を置換
- **`_get_shell_rc_file()` を prerequisites.sh に一元化**: codex-setup.sh の重複定義を削除
- **`_ensure_local_bin_in_path()` 削除**: `_add_to_path_now_and_persist()` に置換

## [0.23.0] - 2026-03-24

### Changed
- **Feature registry 導入**: `lib/features.sh` に `declare -A _FEATURE_FLAGS`, `_FEATURE_HAS_SCRIPTS`, `_FEATURE_ORDER` を定義。12 個の `is_true` ハードコードチェックを registry ループに置換
- **`build_settings_file()` 統合**: `build_settings()` + `build_settings_to_file()` の ~140行重複を `build_settings_file()` に統合。safety-net 先頭アサーション付き
- **`deploy_hook_scripts()` 統合**: 5 個の `is_true` 分岐を `_FEATURE_HAS_SCRIPTS` registry ループに置換。`_make_hooks_executable()` 抽出
- **テスト有効化**: `safety-net-first` + `registry-consistency` テストをスタブから実テストに更新

## [0.22.3] - 2026-03-24

### Added
- **ヘッダーコメント + 契約定義**: 全 lib ファイルに Requires/Uses/Sets globals/Exports/Dry-run 分類を明記。wizard.sh にインターフェース境界コメント。merge.sh にマージ戦略 3 系統を記載

## [0.22.2] - 2026-03-24

### Changed
- **`_merge_settings_bootstrap()` を merge.sh に移動**: update.sh → merge.sh。関連するマージロジックを一箇所に集約
- **`_user_section_heading()` を template.sh に一元化**: setup.sh と update.sh の重複定義を削除し template.sh に統合
- **ghostty.sh の HackGen 重複関数を削除**: `install_hackgen_font()` を削除し、fonts.sh の `install_hackgen_nf()` を使用

## [0.22.1] - 2026-03-24

### Changed
- **Codex MCP コード分離**: setup.sh から ~420行の Codex MCP 関連コードを `lib/codex-setup.sh` に移動。`run_codex_setup()` エントリポイント関数を追加。setup.sh は source + 呼び出しのみ。動作変更なし

## [0.22.0] - 2026-03-24

### Changed
- **Bash 4+ 必須化**: setup.sh を二段階ブートに分割。Stage 1（wizard, detect, prerequisites）は Bash 3.2 互換を維持し、Bash 4+ を検出して re-exec。Stage 2 以降は Bash 4+ 必須
- **`_detect_bash4()` + `check_bash4()`**: `/opt/homebrew/bin/bash`, `/usr/local/bin/bash` 等から Bash 4+ を自動検出。見つからない場合はエラーメッセージとインストール案内を表示
- **`_SETUP_ORIG_ARGS` + `_SETUP_SCRIPT_PATH`**: CLI 引数とスクリプトパスを setup.sh 冒頭で保存し、re-exec 時に引き継ぎ

## [0.21.0] - 2026-03-24

### Added
- **メジャーアップグレード検出**: `_check_major_upgrade()` で semver メジャーバージョン変更（例: v0→v1）を検出し、復旧案内を表示
- **Dirty check（全更新経路）**: `install.sh`, `install.ps1`（WSL + Git Bash）, `auto-update.sh`, `/update-kit` コマンドで、kit リポジトリにローカル変更がある場合は更新をブロックし `git stash` を案内
- **Recovery UX**: 更新失敗時にバックアップパスと復元コマンドを表示。`auto-update.sh` は `.starter-kit-last-backup` からパスを読み取り
- **Skip 通知**: update でスキップされたファイルがある場合、次回の対処方法を案内

### Changed
- **auto-update.sh**: `setup.sh --update` 呼び出しの `2>/dev/null` を除去し stderr を出力（recovery 情報を表示するため）。`--non-interactive` フラグを明示
- **/update-kit コマンド**: Pre-flight checks セクションと Recovery セクションを追加

## [0.20.4] - 2026-03-24

### Fixed
- **一時ファイルの追跡漏れを修正**: `lib/template.sh`, `lib/fonts.sh`, `lib/json-builder.sh` の `mktemp` で作成した一時ファイルが `_cleanup_tmp` トラップに登録されていなかった問題を修正。`_register_tmp()` ヘルパーを追加し全箇所で一貫して追跡
- **`_dryrun_claudemd_diff()` のマーカーなしガード**: CLAUDE.md にマーカーがない場合に `_extract_kit_section` が失敗して差分表示がスキップされる問題を修正
- **`_run_with_timeout()` の set -e 安全性**: `wait` の非0終了が `set -e` でシェルを中断し終了コードを取得できない問題を修正。watcher サブシェルの kill/wait エラーハンドリングも改善
- **`_save_openai_key()` の stat フォールバック**: パーミッション取得失敗時に警告を表示してデフォルト 600 を使用（API キー保護）
- **`write_manifest()` の kit_version 精度向上**: `git describe --tags --always` でタグなしリポジトリでもハッシュを記録。`kit_commit` フィールドを追加
- **バックアップパスの永続化**: `backup_existing()` で `_BACKUP_TIMESTAMP` をグローバル化し、`~/.claude/.starter-kit-last-backup` にパスを保存。bootstrap マイグレーション時にバックアップパスを表示
- **`build_settings_json()` の echo → printf**: JSON パイプラインで `echo` のバックスラッシュ解釈による破損を防止

## [0.18.0] - 2026-03-24

### Fixed
- **update 時にユーザーカスタマイズが上書きされる問題を修正**: `language` や `permissions` 等をユーザーが変更していた場合、update で kit デフォルトに戻されてしまう問題を修正。競合時はユーザーに確認プロンプトを表示するように変更
- **update 前にバックアップを取得**: `setup.sh --update` 実行時も `~/.claude.backup.<timestamp>` を作成し、merge 失敗時の復旧手段を確保
- **部分失敗後の再実行で設定が消える問題を修正**: スナップショット更新をスクリプト末尾に移動し、途中失敗→再実行でユーザー設定が「未変更」と誤判定される問題を解消
- **初回マイグレーションで全ファイルがスキップされる問題を修正**: `bootstrap_snapshot_from_current` 後もファイル差分を比較し、kit 更新があればユーザーに確認するように改善
- **hook scripts が update 時に無条件上書きされる問題を修正**: `~/.claude/hooks/` 配下も `_update_file()` 経由でユーザー変更を検出・確認するように変更

### Added
- **merge 判定の記憶機能**: 競合解決時に `[RK] Keep & Remember` / `[RU] Use kit's & Remember` を選ぶと、判定が `~/.claude/.starter-kit-merge-prefs.json` に保存され次回以降は自動適用
- **`--reset-prefs` フラグ**: `setup.sh --update --reset-prefs` で保存済み merge 判定をクリアし、次回 update で改めて確認

## [0.17.0] - 2026-03-24

### Changed
- **既存 install の移行を update 経路へ寄せる**: 使える snapshot を持たない古い starter-kit install でも、現在の `~/.claude` から first snapshot を起こして migration update に入るよう改善
- **manifest / snapshot の管理対象を絞り込み**: managed file tracking を starter kit が実際に配布・生成するファイルに限定し、ユーザーが独自追加したファイルまで snapshot に取り込まないよう修正

### Fixed
- **既存 `~/.claude` 再構成前の警告追加**: plain `setup.sh` が backup-and-reconfigure フローに入る前に、既存ユーザーへ明示的に warning を出すよう改善

## [0.16.0] - 2026-03-24

### Fixed
- **Update 復元の堅牢化**: manifest に `COMMIT_ATTRIBUTION` と `ENABLE_NEW_INIT` を保存し、保存済み wizard config が欠けている環境でも update 時の設定復元が崩れにくいよう修正
- **初回 upgrade の復元改善**: saved config に新キーがない古い install でも、現在の `settings.json` を fallback として読んで `COMMIT_ATTRIBUTION` と `ENABLE_NEW_INIT` を復元するよう改善
- **旧 `AGENTS.md` の後始末**: 古い release が `~/.claude` に配置していた `AGENTS.md` を update / uninstall 時に削除し、manifest 更新後も残骸が残らないよう修正

### Removed
- **`~/.claude/AGENTS.md` 配布を廃止**: このスターターキットは Claude Code 向けのため、他エージェント向けファイルを `~/.claude/` に配布する挙動を削除

## [0.15.0] - 2026-03-22

### Added
- **Anthropic Skills マーケットプレイス** ([anthropics/skills](https://github.com/anthropics/skills)) を追加。Anthropic 公式のスキルクリエイター・スキル集をプラグインとして利用可能に
  - `document-skills`: ドキュメント作成・編集スキル（DOCX, PDF, PPTX, XLSX 対応）
  - `example-skills`: クリエイティブ・技術・エンタープライズ向けスキルのサンプル集
  - いずれも Standard / Full プロファイルでデフォルト有効
- プラグイン数: 12個 → 14個（v0.8.0 で削除済みだった community 版 pr-review-toolkit の README ゴーストエントリも併せて削除）
- マーケットプレイス数: 1 → 2（`claude-plugins-official` + `anthropic-agent-skills`）

## [0.14.0] - 2026-03-20

### Changed
- **ステータスライン刷新**: Braille Dots パターン（Python）に全面切り替え。点字文字によるプログレスバーと使用率に応じた緑→赤グラデーションで ctx / 5h / 7d レートリミットを1行表示

### Acknowledgements
- ステータスライン実装は [逆瀬川さん](https://nyosegawa.com/posts/claude-code-statusline-rate-limits/) の記事 "Pattern 5: Braille Dots" を参考にしました。感謝！

## [0.13.1] - 2026-03-18

### Fixed
- **Homebrew インストール**: 対話モードで `NONINTERACTIVE=1` が無条件に設定されていたため sudo プロンプトが表示されず、Homebrew のインストールに失敗する問題を修正

## [0.13.0] - 2026-03-15

### Changed
- **厳選版 v2 リファクタリング**: 「少なく、鋭く」の原則に基づき、付加価値の低い機能を削除
- **Strategic Compact フック強化**: FIC（Frequent Intentional Compaction）早期警告を追加。ツールコール数が閾値の60%に達した時点で `/compact` を推奨
- **Doc Size Guard**: Standard+Full → **Full のみ** に変更（上級者向け機能のため）

### Removed
- `/parallel` コマンド: Claude Code の `--worktree` でネイティブ対応済み
- `/cross-review` コマンド: Codex MCP 前提で利用者限定。`/code-review` で十分
- `sdd-workflow` スキル: 外部フレームワーク依存、スキルとしては中途半端
- `orchestration-pattern` スキル: 教育的内容は README/ブログで説明すべき
- `context-management` スキル: Strategic Compact フック強化でカバー
- `agent-native-design` スキル: 一般論は README で説明すべき
- `daily-practices` ルール: `anti-patterns` ルールと重複
- `doc-freshness-guard` フック: 3日警告は多くのプロジェクトでノイズ

## [0.12.0] - 2026-03-15

### Added
- **Orchestration Pattern スキル** (`orchestration-pattern`): Command → Agent → Skill の3層設計パターンガイド。ワークフロー構築時のリファレンス
- **Prompt Patterns スキル** (`prompt-patterns`): 実践的プロンプトテクニック集（Discovery, Quality Challenge, Efficiency, Debugging, Session Management パターン）
- **Permissions Guide ルール** (`permissions-guide`): dangerously-skip-permissions を使わずにセキュリティを保つ permissions 設定のベストプラクティス
- **Daily Practices ルール** (`daily-practices`): コミット規律、コンテキスト衛生、デバッグアプローチ、Plan Before Execute のガイドライン
- `/handover` コマンドにセッション命名規約（`/rename` パターン）を追記

### Changed
- **エージェント frontmatter 強化**:
  - `planner`, `code-reviewer`, `security-reviewer` に `permissionMode: plan` を追加（レビュー重視）
  - `planner` に `Bash` ツールを追加（プロジェクト状態確認用）
  - `security-reviewer` の tools をレビュー専任に最適化（Write/Edit 除去）
  - `doc-updater` の model を `haiku` に変更（軽量化）
- **スキル frontmatter 修正**: `eval-harness`, `project-guidelines-example`, `verification-loop` に未設定だった YAML frontmatter を追加
- スキル: 14個 → 16個
- ルール: 9種 → 11種

## [0.11.0] - 2026-03-15

### Added
- **AGENTS.md 自動生成**: Claude Code 以外のエージェント（Codex CLI, Cursor, Copilot, Gemini CLI）でも使えるユニバーサルコンテキストファイルを全プロファイルで自動デプロイ
- **Doc Size Guard フック** (`doc-size-guard`): CLAUDE.md / AGENTS.md の行数超過を PostToolUse フックで自動警告・エラー化。壊れたパス参照も検出
  - AGENTS.md: 60行で警告、100行でエラー
  - CLAUDE.md: 150行で警告、300行でエラー
  - Standard / Full プロファイルでデフォルト有効
- **Doc Freshness Guard フック** (`doc-freshness-guard`): git commit 時にドキュメントの `last-validated` 日付をチェックし、古いドキュメントを警告・エラー化。superseded ADR への参照も検出
  - `DOC_FRESHNESS_WARN_DAYS`（デフォルト3日）/ `DOC_FRESHNESS_ERROR_DAYS`（デフォルト5日）で閾値カスタマイズ可能
  - macOS (BSD date) / Linux (GNU date) 両対応
  - Standard / Full プロファイルでデフォルト有効
- **Context Management スキル** (`context-management`): Context Rot 対策と FIC（Frequent Intentional Compaction）のガイダンス。フェーズ切替時の予防的 compact 推奨
- **Agent-Native Design スキル** (`agent-native-design`): AI エージェントが効率的に扱えるコード設計ガイドライン（grep-able 命名、collocated テスト、feature-based 構造等）
- **SDD Workflow スキル** (`sdd-workflow`): 仕様駆動開発（Spec-Driven Development）のワークフローガイダンス。Requirements → Design → Tasks → Implementation の4フェーズ
- **`/research` コマンド**: RPI ワークフローの Research フェーズをコマンド化。コードベースの深い調査を `research.md` に出力（Standard / Full）
- **`/parallel` コマンド**: Git Worktree を使った並列エージェント実行（Multi-Agent Division + Best-of-N 戦略）の支援（Full のみ）
- **`/handover` コマンド**: セッション引き継ぎ用の構造化ドキュメント `HANDOVER.md` を生成。Context Rot 対策（Standard / Full）
- **`/cross-review` コマンド**: Claude と Codex MCP のクロスモデルレビュー。Codex 未設定時はマルチパス自己レビューにフォールバック（Full のみ）
- **Anti-patterns ルール** (`anti-patterns.md`): エージェントの典型的失敗モード防止（幻覚ガード、スコープ逸脱防止、ループ検出、完了整合性チェック等）。全プロファイルで有効

### Changed
- スラッシュコマンド: 14個 → 18個
- フック: 11個 → 13個
- スキル: 11個 → 14個
- ルール: 8種 → 9種
- README（日本語・英語）を新機能数に合わせて更新

## [0.10.0] - 2026-03-11

### Added
- **Safety Net フック** (`safety-net`): [cc-safety-net](https://github.com/kenryu42/claude-code-safety-net) による破壊的コマンドの実行前ブロック
  - `git reset --hard`, `git checkout -- <file>`, `git push --force`, `rm -rf` 等の危険なコマンドを PreToolUse フックで自動検出・ブロック
  - `SAFETY_NET_STRICT=1` を env に設定し、パース不能コマンドも fail-closed（ブロック）にする
  - PreToolUse 配列の先頭に配置し、他のフックより先に実行
  - Standard / Full プロファイルでデフォルト有効
  - 前提条件: `npm install -g cc-safety-net` が別途必要
- **自動アップデート機能** (`auto-update`): SessionStart フックで GitHub の最新バージョンを自動チェック・適用
  - 24時間キャッシュで起動遅延を最小化（キャッシュ内は < 1ms で通過）
  - 新バージョン検出時はバックグラウンドで `git pull` + `setup.sh --update` を実行
  - 3-way merge によりユーザー設定を保持したまま更新
  - ワンライナーインストール（`~/.claude-starter-kit/`）の場合のみ動作
  - Standard / Full プロファイルでデフォルト有効（`ENABLE_AUTO_UPDATE=false` でオプトアウト可能）

## [0.9.0] - 2026-03-10

### Added
- **Update メカニズム**: `install.sh` 再実行時にユーザー設定を保持しつつ kit を更新する仕組み
  - Snapshot 比較方式: デプロイ時のファイルを `~/.claude/.starter-kit-snapshot/` に保存し、次回 update 時に3者比較（snapshot / current / new_kit）
  - `settings.json` の jq ベース3者マージ: 配列（permissions, hooks）はユーザー追加分を保持しつつ kit 新規エントリを追加。スカラー競合は対話的に解決
  - ファイル（agents, rules, skills 等）: ユーザー変更を検出し `[A]ppend / [S]kip / [D]iff` の対話 UI で選択
  - `--non-interactive` 時はユーザー変更ありのファイルをスキップ（安全側）
  - manifest v2 形式: `version`, `kit_version`, `snapshot_dir` フィールドを追加
  - `install.sh` が manifest v2 + snapshot を検出すると自動的に update モード（`setup.sh --update`）に切り替え
  - manifest v1 からの初回実行はフル再セットアップ + snapshot 作成（次回から update 対応）
- 新規ライブラリ: `lib/snapshot.sh`, `lib/merge.sh`, `lib/update.sh`
- i18n: `STR_UPDATE_*` 文字列（英語・日本語）

## [0.8.1] - 2026-03-10

### Fixed
- **permissions 構造バグ**: `deny` と `allowedTools` が `permissions` オブジェクトの外にトップレベルで出力されていた問題を修正（[公式スキーマ](https://json.schemastore.org/claude-code-settings.json) 準拠）
  - `deny` → `permissions.deny` にネスト
  - `allowedTools` → `permissions.allow` にリネーム＋ネスト
  - `settings-base.json` から空の `permissions: {}` を削除（マージ時の上書き防止）
  - Thanks to [@enpipi](https://github.com/enpipi) for reporting!
- **statusline ToS 準拠**: ステータスラインを Anthropic ToS 準拠版に差し替え

## [0.8.0] - 2026-03-07

### Changed
- **ステータスライン刷新**: 簡易スクリプトからリッチ版に置き換え
  - 3行表示: モデル名・コンテキスト%・diff統計・git branch・トークン数・バージョン情報・5h/7dレートリミットバー
  - Haiku probe によるレートリミット取得（360秒キャッシュ）
  - npm registry から最新バージョン取得（1時間キャッシュ）、current/latest 表示・差分時は黄色ハイライト
  - タイムゾーン自動検出（ハードコード `Asia/Tokyo` を廃止）
  - `stat` コマンドの macOS/Linux 両対応フォールバック

### Fixed
- **プラグイン marketplace 登録バグ**: `_compute_selected_plugins()` が非公式 marketplace のプラグインに `@marketplace` 修飾子を付けず、marketplace が登録されない問題を修正
- **pr-review-toolkit 重複**: `claude-plugins-official` と `claude-code-plugins` の両方に登録されていた重複エントリを解消（official 版に統一）

### Removed
- `claude-code-statusline` プラグイン（marketplace 構造に非準拠でインストール不可能だった。機能は features/statusline に統合）
- `claude-code-plugins` marketplace 定義（使用プラグインなし）

## [0.7.0] - 2026-03-06

### Added
- **セキュリティハードニング**: プロンプトインジェクション対策を permissions.json に組み込み
  - deny リストを 57 項目に大幅拡充（ネットワーク exfil、破壊的 git、クレデンシャルアクセス、RC 改ざん）
  - `python3 *` / `node *` / `curl *` / `wget *` / `cat *` を allowedTools から除外（都度確認に変更）
  - git サブコマンドを個別指定（`git:*` → `git status`, `git diff *` 等）
  - `disableBypassPermissionsMode: "disable"` で `--dangerously-skip-permissions` を無効化
  - `enableAllProjectMcpServers: false` でプロジェクト内 MCP サーバーの自動承認を無効化（CVE-2025-59536 対策）
- `rules/security.md` にプロンプトインジェクション防御ルール・疑わしいパターン検知ガイドを追加
- `CLAUDE.md` に Security Hardening セクション（設計判断・既知の限界）を追加
- claude-code-statusline プラグインを全プロファイルに追加
- `.gitignore` に `.env` セキュリティパターンを強化

## [0.6.0] - 2026-02-24

### Added
- **コンパクト前自動コミット機能** (`pre-compact-commit`): コンテキスト圧縮直前に `git add -A && git commit` を自動実行し、作業中の変更消失を防止
- `CLAUDE.md` にマージ改善・feature 追加手順の詳細を反映

## [0.5.0] - 2026-02-23

### Added
- **ステータスライン表示機能** (`statusline`): Claude Code のステータスバーにカスタム情報を表示

### Fixed
- 別ユーザー所有の Homebrew を検出して再インストールする処理を修正
- `uninstall.sh` の未使用 `STR_NO_MANIFEST` 変数を削除

## [0.4.0] - 2026-02-17

### Added
- **マルチマーケットプレイスプラグインサポート**: 同名プラグインが複数のマーケットプレイスに存在する場合、`name@marketplace` 形式で区別
- **非対話ワンライナーインストール**: `--non-interactive` フラグまたは `NONINTERACTIVE=1` 環境変数でウィザードをスキップ
- `CLAUDE.md` にワンライナー・Bash 3 互換・プラグイン追加手順を反映

### Fixed
- ワンライナー実行時の `_setup_args` 未束縛変数エラーを修正 (0.4.1, 2026-02-18)

## [0.3.0] - 2026-02-14

### Security
- **包括的セキュリティレビュー修正**:
  - API キーを `curl --config -` (stdin) 経由で渡すように変更（`ps` 出力への露出防止）
  - 設定ファイルの `source` を廃止し、`_safe_source_config()` による allowlist ベースのパーサーに変更
  - `umask 077` + temp ファイルの自動クリーンアップ (`trap`)
  - `_sanitize_config_value()` で設定値のメタ文字を除去
  - RC ファイル変更時のパーミッション保持 (`stat` + `chmod`)

## [0.2.0] - 2026-02-12

### Added
- **クロスプラットフォームフォントインストール** (`lib/fonts.sh`): IBM Plex Mono と HackGen NF を macOS / Windows に自動インストール
- **Windows Terminal フォント自動設定**: HackGen35 Console NF をデフォルトフォントに設定（バックアップ付き）
- **ShellCheck CI**: GitHub Actions で PR 時に自動実行
- **install.sh 安全ガード**: `_safe_install_dir()` で危険なパスへの `rm -rf` を防止
- Claude CLI の自動インストール機能
- WSL での Windows PATH 汚染による Claude CLI 誤検出を防止

### Fixed
- macOS で Xcode CLT 未インストール時に自動インストールして続行
- macOS で Homebrew 未インストール時に自動インストール
- macOS フォントインストールに直接ダウンロードのフォールバック追加
- Windows フォントインストールのハング防止
- Windows Terminal フォント設定が再実行時にスキップされる問題を修正

### Changed
- 未使用関数 6 個を削除（リファクタリング）

### Documentation
- README に Max 20x プラン推奨、`/init` による作業再開、`--resume` による前回セッション復元の How To を追加
- エディタの説明とインストール手順を README に追加
- `CLAUDE.md` にテンプレートエンジン・プラグインシステム・デプロイターゲットを追記

## [0.2.1] - 2026-02-13

### Fixed
- Ghostty インストール後の Gatekeeper 検疫ブロックを `xattr -d` で防止
- HackGen NF フォントインストール時の Homebrew PATH 解決漏れを修正
- Standard プロファイルで Ghostty セットアップを有効化
- Ghostty 誤検出を修正（`-d` → `-x` でバイナリ存在チェック）
- brew cask レジストリ残存時に Ghostty が実際にインストールされない問題を修正
- brew `node@20` の keg-only PATH 未解決でエラー表示される問題を修正

## [0.1.0] - 2026-02-11

### Added
- **初回リリース**: Claude Code Starter Kit
- **対話型ウィザード** (`wizard/wizard.sh`): 言語・プロファイル・エディタ・フック・プラグインを対話形式で選択
- **3 プロファイル**: Minimal / Standard / Full
- **9 エージェント**: planner, architect, tdd-guide, code-reviewer, security-reviewer, build-error-resolver, e2e-runner, refactor-cleaner, doc-updater
- **8 ルール**: coding-style, git-workflow, hooks, patterns, performance, security, testing, agents
- **14 スラッシュコマンド**: /plan, /tdd, /build-fix, /code-review, /e2e, /verify, /checkpoint 等
- **9 フック**: tmux リマインダー, git push レビュー, doc ブロッカー, prettier, console.log ガード, メモリ永続化, strategic compact, PR 作成ログ
- **プラグイン自動インストール**: `claude plugin install` による一括導入
- **Ghostty ターミナルセットアップ** (macOS): Homebrew cask インストール + HackGen NF フォント + Catppuccin Mocha テーマ
- **Codex MCP セットアップ**: OpenAI API キー検証 → codex login → MCP サーバー登録 → E2E 接続テスト
- **i18n**: 日本語 / English 完全対応
- **Windows サポート**: WSL2 + Windows Terminal（`install.ps1`）および Git Bash（`--git-bash`）
- **マニフェストベースのアンインストール**: デプロイしたファイルのみを安全に削除
- **Claude CLI 自動インストール**: ネイティブインストーラー経由で `~/.local/bin/claude` に導入
- **テンプレートエンジン** (`lib/template.sh`): `{{VAR}}` / `{{FEATURE:name}}` プレースホルダー置換
- **JSON ビルダー** (`lib/json-builder.sh`): settings-base.json + permissions.json + hook fragments の再帰的ディープマージ
- **OS 検出** (`lib/detect.sh`): macOS / Linux / WSL / MSYS の自動判別
- フック・プラグイン選択での全選択/全解除ショートカット (`a`/`n`)
- nvm フォールバック（Homebrew なしの Node.js インストール）
- `CLAUDE.md` をプロジェクトルートに追加

### Documentation
- README を日本語メインに書き換え、初心者向けに大幅改善
- 料金プラン・認証方法・デプロイ環境ガイド・Codex MCP 後付け手順を追記
- スクリーンショットの送り方・エディタのインストール手順を追記
