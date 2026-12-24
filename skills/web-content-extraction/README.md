# web-content-extraction

Claude Code の **Web取得標準レイヤー**。公開URL／ローカルHTMLを [Defuddle](https://github.com/kepano/defuddle) で本文抽出し、LLMが読みやすい Markdown/JSON にして返す。生HTMLを直接読ませないための前処理。

## セットアップ

```bash
cd ~/.claude/skills/web-content-extraction
npm install   # defuddle + jsdom
```

依存: `defuddle`, `jsdom`（`defuddle/node` 用）, `pdfjs-dist`（PDF抽出）, `undici`（SSRF ガード付き fetch）。
バージョン自動追従は opt-in の `web-content-update` feature が有効な場合のみ動く（Full は既定 ON）。

## テスト

```bash
npm test   # node --test
```

- `test/url-guard.test.mjs` — SSRFガード（IP分類・IPv4-mapped IPv6・userinfo・guarded lookup 等）
- `test/defuddle-core.test.mjs` — charCount/cjkCharCount
- `test/extract-smoke.test.mjs` — **実抽出スモーク（HTML: defuddle+jsdom / PDF: pdfjs）**
- `test/defuddle-url.test.mjs` — URL 抽出 CLI の exit code 契約
- `test/update-deps-lock.test.mjs` / `test/update-deps-run.test.mjs` — 依存 updater の lock
  （取得・解放・奪取しないこと、最新版チェック中は保持しないこと。npm は偽物に差し替え）と、
  依存の欠損・破損からの復旧（失敗を `ok` と記録しないこと、再試行、ログの秘匿）

DNS非依存・オフラインの決定的テストのみ。
CI はキットリポジトリの `.github/workflows/skill-web-content-extraction.yml`（Node 22/24 マトリクス）で、`skills/web-content-extraction/**` 変更時に起動する。`~/.claude` へ deploy されたコピーでは CI は走らない。

## 使い方

### 公開URLの抽出

```bash
~/.claude/skills/web-content-extraction/scripts/run-node.sh \
  ~/.claude/skills/web-content-extraction/scripts/defuddle-url.mjs \
  "https://example.com/article"
```

- `fetch` で取得 → 安全オプションのJSDOMでDOM化 → `defuddle/node` で本文抽出 → Markdown化
- 出力は JSON（stdout）。`success` / `title` / `author` / `site` / `domain` / `published` /
  `description` / `wordCount` / `charCount` / `cjkCharCount` / `content`(Markdown) /
  `fetchedAt` / `finalUrl` などを含む。
- **PDF URL は自動フォールバック抽出**（`application/pdf` / `.pdf` / `%PDF-`）。
  `extractorEngine:"pdf"`・`pageCount` 付き、`content` はプレーンテキスト。
  日本語PDFも文字化けしない（CMap対応）。スキャンPDFは `charCount:0`＋警告（OCR要）。
- 失敗時は `success:false` と `error` を返し、exit code を返す（2=抽出失敗, 3=取得/HTTP, 4=URL拒否, 64=引数）。

### ローカルHTMLファイルの抽出（外部通信なし）

```bash
~/.claude/skills/web-content-extraction/scripts/run-node.sh \
  ~/.claude/skills/web-content-extraction/scripts/defuddle-file.mjs ./page.html
```

- ネットワーク通信を一切行わない。非公開HTMLに安全。
- 出力に `sourcePath` / `parsedAt` / `offline:true` を含む。

## Claude Code での使い方

- Skill `web-content-extraction` が「Web取得時は毎回 Defuddle」を宣言。
- コマンド: `/web-article <url>`（記事要約）/ `/oss-analyze <url>`（OSS調査）/
  `/web-source-review <url>`（情報源の信頼性評価）。
- 詳細ルールは `SKILL.md` と `~/.claude/CLAUDE.md` の「Web取得・URL解析の標準ルール」を参照。

## 運用ルール（要点）

- **Web取得時は原則毎回 Defuddle を使う**。生HTMLのまま要約・分析・比較・レビューしない。
- 抽出失敗時は「**Defuddle抽出失敗**」と明示し、必要時のみ代替手段（raw / GitHub raw /
  公式API / Playwright / PDF専用抽出）を使い、その旨を明示する。
- 抽出結果には URL と取得日時を必ず残す。結果だけを真実とせず、重要事実は一次情報で再確認する。

## セキュリティ

- **外部フェッチ・スクリプト実行をしないDOM**で抽出（`resources:'usable'`を付けない／`runScripts`なし）。
- `useAsync` は defuddle に存在しないため、その意図（非同期外部取得なし）を
  「同期コア + 非フェッチDOM」で構造的に担保。
- **SSRF/内部URLガード**（標準で拒否、`ALLOW_PRIVATE_URLS=true` で開発時のみ解除・stderr監査）:
  - IPv4拒否: `127.0.0.0/8` / `10.0.0.0/8` / `172.16.0.0/12` / `192.168.0.0/16` /
    `169.254.0.0/16` / `100.64.0.0/10` / `0.0.0.0/8` / multicast・reserved。
    10進/8進/16進表記（WHATWG正規化）も同様に拒否
  - IPv6は**default-deny**: グローバルユニキャスト `2000::/3` 以外は全拒否
    （loopback・ULA・link-local・**site-local fec0::/10**・multicast・IPv4-mapped/compatible・
    **NAT64 64:ff9b::/96** を含む）。`2000::/3` 内でも **Teredo `2001::/32`・documentation
    `2001:db8::/32`・benchmarking・ORCHID** と、**埋め込みv4がprivateな6to4 `2002::/16`** を拒否
  - **判定はバイト単位**: `[::ffff:127.0.0.1]`→`::ffff:7f00:1` のような圧縮表記も確実に処理
  - `localhost` / `.local`・`.internal` 等の内部TLD / 単一ラベル内部ホスト名 / 非http(s) /
    **認証情報付きURL(`user:pass@`)** を拒否
  - **接続IPをpin**（guarded undici dispatcher）: ガード時とfetch時の名前解決を一致させ、
    **DNSリバインディング/TOCTOUを封じる**
  - **リダイレクトは手動追従し、各ホップを送信前に再検査**（30xで内部URLへ到達させない）
  - **本文はストリームでサイズ上限**（Content-Length事前拒否＋超過時abort、メモリDoS対策）

## 自動アップデート

この機構は opt-in の `web-content-update` feature（Full のみ既定 ON）。有効な場合、Claude Code 起動時の SessionStart フックが依存（`defuddle` / `jsdom` / `pdfjs-dist` / `undici`）の最新リリースを確認し、更新があれば自動適用する。無効時は手動 `npm run update:deps` のみ。

- **検出元**: `npm view <pkg> version`（npm `latest` = 公開済みリリース。GitHubリリースに追従）。
- **安全策**: 更新後に `npm test`（**実抽出スモーク含む**）を実行し、**失敗したら
  `package.json` / `package-lock.json` を自動ロールバック**して元の版に戻す。破壊的リリースで
  skill が壊れない。
- **スロットル**: 起動毎の負荷を避けるため **24時間に1回**だけチェック（`logs/.last-update-check`）。
  ただし中断された更新（`logs/.update-in-progress`）があれば、この期間中でも起動時に
  lock を取得して再テストする（最新版チェックは行わない）。チェックや更新、復旧に失敗した
  実行は `run outcome: failed` と記録し、次のチェックは 1 時間後になる。
- **依存の欠損・破損からの復旧**: 最新版チェックの前に `node_modules` を `package-lock.json`
  と照合する。lock が要求するパッケージ（optional / dev / peer を除く）と更新対象 4 つの
  `package.json` が無い・読めない・版が違う場合は、lock を取得して
  `npm ci --ignore-scripts` で今の lockfile から入れ直し、`npm test` で確認する。復旧
  できなかった実行は `ok` と記録しない。ロールバックや復旧の `npm ci` が失敗したときは
  `logs/.update-in-progress` を残し、1 時間後以降の起動で入れ直しを再試行する（この間隔の
  あいだは、起動のたびに再試行することはしない）。kit の setup / update の `npm ci` が
  成功した場合も、この目印は消える。照合するのは `package.json` の有無と版だけで、
  パッケージ内のほかのファイルの欠損は検出しない。
- **npm がシグナルで止められた場合**: セッション終了などで `npm install` / `npm test` が
  シグナルで止まったときは、その場でロールバック（`npm ci`）を始めず、控えと目印を残して
  終了する。次回起動時に再テストし、必要ならロールバックする。
- **中断とキット更新が重なった場合**: 更新が中断されたままキットの内容が変わると、kit の
  setup / update は `package.json` / `package-lock.json` をキット同梱の版に戻し、中断前の控え
  （`*.bak`）と中断の目印を `logs/superseded-update.<日時>.<英数字>/` に移す。古い控えで
  キットの修正が巻き戻るのを防ぐためで、控えは手動復旧用に残る（不要なら削除してよい）。
  キットの内容が変わらない setup / update では、中断した更新はこれまでどおり次回起動時に回復する。
- **多重実行防止**: ロック（`logs/.update.lock`）で、依存更新の適用（`npm install` /
  `npm test` / ロールバック）・kit の setup / update・`npm ci` を直列化する。最新版チェック
  （`npm view`）の間は保持せず、取得後にインストール済みバージョンを読み直して適用要否を
  判定し直す。チェック中に別の実行の更新が中断されていた（`logs/.update-in-progress` が
  残っている）場合は、更新候補が無くても lock を取得して再テストしてから終了する。
  通常終了では所有 token を照合して解除する。HUP / INT / TERM でも解除するが、
  npm を同期実行している間はシグナル処理が npm の終了まで走らないため、その間に強制終了
  されると lock が残り得る。依存 updater 自身は、既存 lock を時刻にかかわらず奪取しない。
- **非ブロッキング**: `async` 実行なので起動を待たせない。
- **結果**: すべて `logs/update.log` に記録（通知はログのみ）。npm が失敗したときは、
  終了コード・シグナル・stderr の先頭（`npm error` の行を最大 8 行・1000 文字）を 1 行で
  残す。URL に埋め込まれた認証情報、`_authToken` / `_auth` / `password` / `token` などの
  値、`Authorization` ヘッダー、npm・GitHub のトークンは `[REDACTED]` に置き換える。

手動で今すぐ実行（スロットル無視）:

```bash
cd ~/.claude/skills/web-content-extraction && npm run update:deps   # = update-deps.mjs --force
tail -f ~/.claude/skills/web-content-extraction/logs/update.log
```

`SIGKILL`・電源断等で lock が残った場合の扱い:

- **自動回収**: kit の setup / update（`setup.sh`、`/update-kit`、自動アップデート）は、
  ファイルを書き換える前に lock を確認する。owner が kit の書く形式（依存 updater の
  `<PID>:<UUID>`、setup の `starter-kit-update-<PID>-…`）で、その PID のプロセスが存在せず、
  owner ファイルが 60 分以上前のものである場合に限り、回収用 mutex
  （`logs/.update.lock.reclaim`）の下で照合し直してから取り除く。経過時間だけを根拠にした
  奪取はしない。Git Bash（MSYS）と MDM 管理下では回収しない。owner のプロセスが実行中なら
  最大 60 秒待つ。PID は同じ PID 名前空間の中でしか照合できないため、コンテナとホストで
  `~/.claude` を共有している場合、別の名前空間で実行中の owner は存在しないように見える。
  その場合に誤回収を防ぐのは 60 分の条件だけである。回収中は lock の取得側（setup と
  `update-deps.mjs`）が mutex の存在を見て自分の lock を取り下げるため、回収と並行して
  取得が成立することはない。
- **手動復旧**: 上の条件を満たさない lock（60 分未満、owner が上記以外の形式、PID の生存を
  判定できない、`logs/.update.lock.reclaim` が残っている）は残る。setup / update は lock の
  パス・owner・作成時刻・PID の状態を表示し、終了コード 75 で止まる。依存更新・kit setup・
  `npm ci` のプロセスが動いていないことを確認してから次を実行し、setup または手動更新を
  再実行する。実行中プロセスを確認せずに lock を削除してはならない。skill ディレクトリ・
  `logs`・lock のパスが symlink やディレクトリ以外の場合は lock は保持されておらず、そのパスが
  表示される（下のコマンドは案内されない）。そのパスを経由して削除せず、何であるかを確認
  してから置き換える。

  ```bash
  rm -f ~/.claude/skills/web-content-extraction/logs/.update.lock/owner \
    && rmdir ~/.claude/skills/web-content-extraction/logs/.update.lock
  ```

> 注: 自動更新ゲートは `npm test` に依存する。テストが実抽出（HTML/PDF）を検証しているため
> ゲートは実効的だが、サイト固有の挙動変化までは捕捉できない。重要更新後は実URLでの確認を推奨。

## 環境変数

| 変数 | 既定 | 説明 |
|------|------|------|
| `ALLOW_PRIVATE_URLS` | `false` | `true` でプライベート/内部URLを許可（開発用途のみ。バイパスは stderr に監査記録） |
| `DEFUDDLE_USER_AGENT` | `Claude-Code-Defuddle/1.0 ...` | 取得時のUser-Agent |
| `DEFUDDLE_TIMEOUT_MS` | `20000` | 取得タイムアウト(ms) |
| `DEFUDDLE_MAX_BYTES` | `10485760` | 解析する本文の最大バイト数(10MB)。ストリームで超過時 abort |
| `DEFUDDLE_MAX_REDIRECTS` | `5` | 追従する最大リダイレクト数（各ホップを検査） |
| `DEFUDDLE_MAX_PDF_PAGES` | `2000` | PDF解析の最大ページ数（パースDoS対策） |

## 既知の制約

- `wordCount` は空白区切り集計のため**日本語では小さく出る**。日本語の分量は `charCount` /
  `cjkCharCount` で判断する。
- JavaScript必須のSPAは初期HTMLに本文がなく抽出できないことがある（Playwright等を併用）。
- **PDF はURL取得時のみ対応**（ローカルPDFファイルは未対応）。スキャン画像PDFはOCRが別途必要。
- 認証必須ページは非対応。
- linkedom は `defuddle/node`（jsdom専用）と非互換のため**不採用**（getComputedStyle未実装で抽出が劣化）。
