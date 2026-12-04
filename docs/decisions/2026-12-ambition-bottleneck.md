# 判断記録: 「Your Ambition is your Agent's Bottleneck」の取り込み可否

**作成日**: 2026-12-04
**対象**: Addy Osmani「Your Ambition is your Agent's Bottleneck」（X 記事、2026-12-02 公開）
**一次情報**: ユーザー提供の記事スクリーンショット PDF（8 ページ、本文は 1〜4 ページ前半。以降は返信欄）を画像として読んだ
**調査方法**: リポジトリ（main = `0504a32`、v0.79.2 + #181）の読み取り。14 エージェントのワークフロー（公式ドキュメント確認 1、配布基盤コスト調査 1、候補別評価 6、候補別反証 6）。要の事実は本文作成者が再確認した
**ステータス**: Phase 1（判断のみ・コード未変更）。承認待ち

---

## サマリー

| # | 候補 | 判定 | 一言 |
|---|---|---|---|
| 1 | `/impossible` ＋ IMPOSSIBLE.md | **修正して採用** | コマンドだけ追加する。auto-update 連携は却下 |
| 2 | `/plan` を Done 定義先頭に | **修正して採用（低優先・条件付き）** | `agents/planner.md` を正とする。組み込み `/plan` との優先関係を実機で確認してから着手 |
| 3 | revert rate 集計（hook＋statusline） | **却下**（オンデマンドのコマンド案は**保留**） | 元データの記録基盤がない。statusline は外部プロセスを起動していない。定義も決まらない |
| 4 | `/verify` に根拠の提出 | **修正して採用** | skill と command の報告形式の食い違いを解消し、PASS ごとに根拠を 1 行付ける。スクリーンショットは条件付き |
| 5 | `/ambition`（30 で割る演習） | **却下** | 主語が組織の見積もり・ロードマップで、キットの範囲外。プロンプト 1 段落で再現できる |
| 6 | 記事観点の不足分 | **修正して採用（6B のみ・低優先）** | prompt-patterns に「目標・ガードレール・Done・チェック」型を 1 節追記する |

採用分には新しい hook と `ENABLE_*` キーを含まない。配布は既存の `INSTALL_COMMANDS` / `INSTALL_SKILLS` / `INSTALL_AGENTS` に従う。

別件として 2 点を見つけた（記事とは無関係。対応はこの文書の範囲外）。

- pr-creation-log の説明と実装が食い違っている（§8.1）
- 既定オフの新 feature は、既存利用者に推薦通知がほぼ届かない（§8.2）

---

## 1. 記事の要点（判断に使った部分）

依頼文の要旨と原文を照合した。判断に効く差分は次の 3 点。

1. **IMPOSSIBLE.md の記録項目**: 原文は「task, the prompt, the context and the check that failed」。context が含まれる。再挑戦では「better input and a better check」を試せと書き、"many things that are impossible are simply underspecified" と述べる。単なる「モデル更新待ちリスト」ではない。
2. **指標**: "Track one signal for each constraint: revert rate for verification, time from evidence to decision for deciding, and the share of missed-threshold experiments you actually kill on time for killing." revert rate は 10x 専用ではない。5x の到達目安にも「almost nothing gets reverted later」とある。
3. **適用対象**: 本文の大半（バックログ、A/B テスト、kill date、意思決定の頻度、"Why not tomorrow?" の SSO 例）は製品チーム・組織運営の話。エージェント運用レベルの提言は「目標・ガードレール・Done・チェック方法を渡す」「根拠に基づくレビュー」「IMPOSSIBLE.md」「revert rate」に限られる。

締めに "I'm not suggesting you burn through these [tokens]. Pick one ambitious task" とある。キットの常駐コストを増やす方向の取り込みは記事の趣旨にも合わない。

## 2. Claude Code 公式仕様の確認結果

確認先はすべて code.claude.com の Markdown 版。取得範囲外の項目は「未確認」とした。

| 項目 | 状況 | 内容 | 出典 |
|---|---|---|---|
| SessionStart の入力 | 確認済み | `source`（startup/resume/clear/compact/fork）。`model` は**任意**フィールド | https://code.claude.com/docs/en/hooks.md |
| モデル変更イベント | 確認済み | `PreModelSwitch` / `PostModelSwitch` が存在する | 同上 |
| バージョン更新イベント | 未確認 | イベント一覧に見当たらない | 同上 |
| hook の `if` / `async` | 確認済み | `if` は PreToolUse/PostToolUse 等でのみ評価。`async: true` は非ブロッキング | 同上 |
| statusLine の入力 | 確認済み | `model.id`、`version`、`cwd`、`workspace.*`、`cost.*`、`rate_limits.*` | https://code.claude.com/docs/en/statusline.md |
| statusLine の実行頻度 | 確認済み | イベント駆動（応答ごと、/compact 後など）、300ms debounce。`refreshInterval` 指定時は N 秒ごと | 同上 |
| statusLine のタイムアウト | 未確認 | 記載が見当たらない | 同上 |
| skill の常駐 | 確認済み | 常駐するのは description（＋when_to_use、合計 1,536 字で切り詰め）。本文は呼び出し時だけ読み込む | https://code.claude.com/docs/en/skills.md |
| commands と skills | 確認済み | 「Custom commands have been merged into skills」。新規作業は skill を推奨。同名なら skill が優先 | 同上 |
| `disable-model-invocation` | 確認済み（skill として） | `true` で Claude の自動ロードを防ぐ。commands ファイルの frontmatter で同じく効くかは未確認。未知のキーはエラーなしで無視される | 同上 |
| 組み込み `/plan` | 確認済み | `/plan [description]` で plan mode に入る | https://code.claude.com/docs/en/commands.md |
| `~/.claude/commands/plan.md` と組み込み `/plan` の優先関係 | **未確認** | 「skill は組み込みコマンドを置き換える」とあるが、例は project skill。commands ファイルについての記載はない | skills.md / commands.md |

## 3. 候補 1: `/impossible` ＋ IMPOSSIBLE.md

**判定: 修正して採用**（コマンドのみ。auto-update 連携は却下）

### 事実
- `impossible` を名前に使う機能はない（`lib/update.sh:857` と `lib/merge.sh:185` のコメントだけ）。
- プロジェクト側にファイルを書くコマンドには前例がある。`/handover` → `HANDOVER.md`（`commands/handover.md:11`）、`/checkpoint` → `.claude/checkpoints.log`（`commands/checkpoint.md:19-24`）。
- `/learn` は成功パターンを個人の `~/.claude/skills/learned/` に昇格させる（`commands/learn.md:36-38`）。失敗の台帳でもないし、再試行条件も持たない。
- auto-update はキット自身の git タグ差分を見て `setup.sh --update --non-interactive` を実行する（`features/auto-update/scripts/auto-update.sh:123-146`）。成功しても通知を出さず、状態も残さない（同 `:146-148`）。モデルには触れない。
- commands はディレクトリ単位で配布され、update・manifest・MDM・uninstall も汎用的に走査する（`lib/deploy.sh:2154`、`lib/update.sh:2676`、`mdm/render-expected.py:630-632`）。
- `IMPOSSIBLE.md` という名前は doc-blocker の slop 名パターンに当たらない（`features/doc-blocker/scripts/check-doc-write.sh:31`）。

### 判断
- **効果**: 2x→5x の前提「well-defined tasks」と、原文の "simply underspecified" に対応する。失敗を「目標が曖昧 / チェックがない / モデルが未対応」に分けて記録すると、再挑戦のときに直すべき入力とチェックが残る。使用シーンの例: リファクタを任せたが E2E がないため完了を判定できず断念した。原因を missing-check、Retry when を「E2E を先に書いたら」として記録する。
- **auto-update 連携を却下する理由**: auto-update が検知するのはキットの更新で、モデルの更新ではない。モデル情報は SessionStart の `model`（任意）と `PostModelSwitch` で得られる。ただし `model` は必ず来る保証がない。記事の「数か月ごとのモデル更新」とセッション単位のイベントでは粒度が違う。前回のモデル ID を持つ状態ファイルと feature 新設には約 22〜26 ファイルかかる（§8.2 の通知問題もある）。代わりに、各エントリに Model を記録させ、`/impossible review` で「記録時と現在のモデルが違う open エントリ」を再挑戦候補として挙げる。これで hook は要らない。
- **安全性**: prompt と context の記録で秘密情報がコミットされるおそれがある。本文に「秘密・顧客データは書かず要約にとどめる」「コミットするかはユーザーが決める」と書く。外部送信も権限追加もない。
- **重複**: `/learn`（個人・成功）と auto-memory（個人・自動）とは、保存先も目的も違う。

### 設計概要
- 新規 `commands/impossible.md`（80 行以内、英語。既存 commands と同じ単一言語運用）
  - frontmatter: `description`、`argument-hint: "[add|review|resolve] ..."`、`disable-model-invocation: true`（リポジトリへの書き込みはユーザーの起動に限るため。commands で効くかは未確認。効かなくても無視されるだけ）
  - `add`（既定）: プロジェクトルートの `IMPOSSIBLE.md` に 1 エントリ追記する（なければ作る）。各エントリに連番の ID（`IMP-001` 形式）を振る。項目は ID / Date / Goal / Model / Prompt summary / Context / Failed check / Cause（`underspecified-goal` / `missing-check` / `model-limit` / `unknown`）/ Retry when / Status（`open` / `retried-succeeded` / `retried-failed`）/ Retry log（再挑戦の日付・モデル・結果）。書く前にユーザーに確認する。
  - `review`: open のエントリを一覧する。underspecified-goal と missing-check は「入力やチェックを改善すれば今すぐ再挑戦できるか」を提案する。Model が現在と違うエントリを再挑戦候補にする。一覧に出すのは Status が `open` と `retried-failed` のものだけ。
  - `resolve <ID>`: ユーザーが申告した再挑戦の結果を Retry log に追記し、Status を `retried-succeeded` か `retried-failed` に更新する。自動の再挑戦はしない。更新前にユーザーに確認する。
- `commands/learn.md` の Notes に「失敗の記録は `/impossible`」と 1 行足す。
- README.md（`:436` の件数 21→22、コマンド表、`:1185`）、README.en.md（`:56`、`:292-308`、`:458`）、CHANGELOG（**0.80.0、minor**。同名の自作 `~/.claude/commands/impossible.md` は update で上書きされうると注記。根拠は `lib/update.sh:1702-1706`）。
- profile: minimal は配布しない。standard と full は配布する（`INSTALL_COMMANDS`）。新しい `ENABLE_*` はない。
- i18n: 不要（commands は i18n の対象外）。README は ja/en を揃える。

### テストと Done
- `tests/unit/test-content-cleanup.sh` に追加: ファイルが存在し 80 行以下であること、`IMPOSSIBLE.md` / `Failed check` / `Retry when` / `Cause` / `resolve` / `retried-succeeded` を含むこと。
- 新規: `ls commands/*.md | wc -l` と README.md・README.en.md の件数表記が一致するテスト（いまは件数を検査するテストがない）。
- `git diff --name-only main` に `features/` `lib/` `wizard/` `profiles/` `i18n/` が含まれない。
- uninstall の確認: scratch HOME で fresh install → manifest に `commands/impossible.md` が載る → `uninstall.sh` で消える。

### 再検討条件（auto-update / モデル連携）
- 運用実績から「手動の `review` では再挑戦が忘れられる」ことが具体例で示された場合。そのときは既定オフの専用 feature（SessionStart の `model` を使う）として設計し直す。§8.2 の通知問題も合わせて扱う。

## 4. 候補 2: `/plan` を Done 定義先頭に

**判定: 修正して採用（低優先・条件付き）**

### 事実
- `/plan` は `planner` agent に委譲する（`commands/plan.md:10`）。Output は Requirements summary → Proposed steps → Risks → Tests/checks → Open questions（`:20-26`）。
- `agents/planner.md:21-29` の Output は Goal and non-goals → Proposed steps → Files → Tests → Risks で、`plan.md` と項目名・順序がすでにずれている。planner は description（`:3`）によって `/plan` 以外からも自動委譲されうる。agents は minimal を含む全 profile に配られる。
- `/plan` の出力を解析する消費側はない。
- 組み込み `/plan` が存在する。`~/.claude/commands/plan.md` とどちらが勝つかは未確認（§2）。
- 事前の成功基準には `eval-harness` / `/eval define` がある（`skills/eval-harness/SKILL.md:13-30`）。

### 判断
- **効果**: 記事の「手順を書くより Done とチェック方法を渡す」に合い、2x の前提に効く。5x 以上（CI・preview・flag）は解消しない。
- **依頼文の前提の修正**: 「機械で確認できる基準」に限定すると、UI・文書・調査のタスクでは意味の薄い grep 条件を作らせることになる。機械で確認できる項目を優先し、できない項目は `[human-check]` と明示する形にする。「手順（任意）」は手順の削除ではない。依存順序や危険なファイルの特定は残す。
- **plan.md だけ変えるのは不可**: planner.md とのずれが広がる。組み込み `/plan` が勝つ場合は plan.md の変更がユーザーに届かないため、planner.md を正とする。

### 設計概要
- **着手前に確認**: 実 CLI で `/plan <小タスク>` を 1 回実行し、キットの plan.md と組み込み plan mode のどちらが起動するかを記録する。組み込みが勝つなら planner.md だけの変更に縮める。
- **確認結果（2026-12-04、Phase 2）**: プリントモード（`claude -p`）では、プロジェクトの `.claude/commands/plan.md` が組み込みの `/plan` より優先された（`--setting-sources project` で実行）。ユーザーレベルの `~/.claude/commands/plan.md` は確認できなかった。理由は 3 つ。`--setting-sources project` ではユーザーレベルの commands が読み込まれない（`/eval list` が未導入と返った）。一時的な `CLAUDE_CONFIG_DIR` では認証が通らない。ユーザー設定を読み込み hook だけを止める実行は auto mode の分類器に拒否された。対話モードも未確認。このため設計どおり **planner.md だけの変更に縮めた**。plan.md と README の `/plan` の説明は変えていない。
- **追加の確認と plan.md の変更（2026-12-04、v0.80.0 を実機に適用した後）**: 実際の `~/.claude`（v0.80.0、full）に対して Claude Code 2.1.336 の `claude -p "/plan <小タスク>"` を実行すると、組み込みの plan mode ではなくユーザーレベルの `~/.claude/commands/plan.md` が使われ、planner agent に委譲された。ただし、委譲するときのプロンプトに plan.md の Output 一覧（Requirements summary → Proposed steps → …）に沿った構成が書き込まれ、planner は手順を先にして返した。つまり planner.md だけを変えても、`/plan` 経由では Done criteria が先頭にならない。そこで上の設計どおり `commands/plan.md` も変更した: Output は planner の順に従い別の構成を指示しないと明記し、planner がない構成向けに同じ順序のフォールバックを 1 行置き、description から "step-by-step" を外し、formal eval には `/eval define` を案内する。対話モードでの優先関係は引き続き未確認（組み込みが勝つ場合は plan.md の変更が届かないだけで、害はない）。
- `agents/planner.md` の Output: 1. Done criteria（項目ごとに確認コマンドを**提示**する。`permissionMode: plan` の subagent がどこまで実行できるかは未確認なので、実行は前提にしない。確認できない項目は `[human-check]`）→ 2. Non-goals / guardrails → 3. Verification → 4. Files likely affected → 5. Steps（小さいタスクでは省略可）→ 6. Risks, assumptions, open questions。「Prefer stating what must be true when done over scripting each step」を 1 文足す。
- `commands/plan.md`: Output の詳細は持たず、「planner の Output 形式に従う」と参照する。ただし `INSTALL_AGENTS` と `INSTALL_COMMANDS` は独立した設定で（`wizard/registry.sh:16`、`lib/deploy.sh:2152`）、planner がない構成もありうる。そのため「planner agent が使えない場合は、Done criteria → Non-goals → Verification → Files → Steps → Risks の順で自分で書く」という 1 行のフォールバックを置く。description の "step-by-step" を外す。formal eval が要るときは `/eval define` へ、と 1 行足す。
- README.md:443 / README.en.md:295 の説明（plan.md も変更した場合のみ）、CHANGELOG（既存コマンドの動作変更なので minor）。「改変済みの plan.md / planner.md は非対話の update では skip される。Append を選ぶと旧版と新版の指示が混在する」と注記。
- テスト: planner.md の `## Output` 節から箇条書きの項目を順に抽出し、期待する順序のリスト（Done criteria → Non-goals → Verification → Files → Steps → Risks）と比較する（固定の行番号には依存しない）。`commands/plan.md` も変更した場合に限り、plan.md が planner を参照していること、フォールバック行の順序が planner.md と同じであることを検査する（planner.md だけを変える分岐では plan.md と README の説明は変更しない）。既存の 80 行上限（`test-content-cleanup.sh:42-53`）と agents 合計 1600 行（`test-agent-definitions.sh:5-13`）は維持する。

## 5. 候補 3: revert rate 集計

**判定: hook＋statusline の形は却下。git log だけを使うオンデマンドのコマンドは保留**

### 事実
- `log-pr.sh` は PR URL を stderr に 1 行出すだけで、何も記録しない（`features/pr-creation-log/scripts/log-pr.sh:6-13`）。発火するのは Claude の Bash ツールでの `gh pr create` だけなので（`hooks.json:9`）、人が作った PR は捕まらない。
- `statusline-command.py` は `json, sys` だけを import し、外部プロセスもファイル I/O も使わない（`:3`）。
- `rules/performance.md:3-6` は、hook と起動経路での重い処理を避け、オンデマンドを優先するよう求めている。
- 前例: #109 で strategic-compact hook を撤去した。理由は「実測に基づかない代理指標」（CHANGELOG [0.59.0]）。
- このリポジトリでは 377 コミット中、revert は 0 件（squash 運用）。直近 300 件中 89 件が `fix` 始まり。
- `gh pr list` は GitHub API への通信で、ローカル完結にはならない。`gh pr *` は allow 済みで確認プロンプトも出ない（`config/permissions.json:65-90`）。

### 判断
- 「拡張」と言っても元データがないので、実質は新機能になる。元データは git 履歴と GitHub に既にあり、hook でローカルに複製を持つ理由がない。
- statusline は応答ごとに実行されるため、git や gh を足すと performance 方針と衝突する。キャッシュを入れれば寿命管理と uninstall 対応が増える。
- 「マージ後 N 日以内の fixup」は記事にない独自定義で、N に根拠がない。squash 運用の `fix:` は forward-fix と区別できない。#109 と同じ型の誤情報になるおそれがある。
- 分母に意味を持たせるには、エージェント由来の変更を識別する手段（トレーラーやラベル）が要るが、キットにはない。
- 反証レビューの指摘で判断を一部修正した: revert rate は記事では 5x の到達目安にも使われており、「10x 専用だから効果が薄い」は理由にしない。0/377 はこのリポジトリ 1 件の値で、一般化しない。

### 再検討条件（オンデマンドのコマンド案）
次のすべてを満たす場合に、`commands/` か skill として再提案する。
- 定義を 1 つに絞る: `Revert "` 件名、または `This reverts commit` 本文のコミット数 ÷ 期間内の first-parent マージ数。fixup と N 日閾値は入れない。
- 既定は git log だけを使う。gh（マージされずに閉じた PR）は明示されたときだけ使い、外部通信が発生することを出力に明記する。
- 永続ファイルを作らない（manifest・uninstall への影響をゼロにする）。閾値で判定せず、期間ごとの件数と分母だけを出す。
- 利用者側に需要（行単位レビューなしのマージ運用）があることを PR で共同開発者が示す。

## 6. 候補 4: `/verify` に根拠の提出

**判定: 修正して採用**

### 事実
- `commands/verify.md:10` は verification-loop を「source of truth for phases and reporting」としている。それなのに、自前の Output（Commands run / Skipped checks with reasons / Residual risk、`:21-27`）は skill 側の出力形式（`skills/verification-loop/SKILL.md:69-85`、Build〜Diff の PASS/FAIL と READY 判定だけ）より項目が多い。
- 「確認していないことを理由付きで報告する」は、常時ロードの `rules/testing.md:5` が全 profile で既にカバーしている。テスト件数の報告も `SKILL.md:39-43` にある。足りないのは「その数字をどのコマンドのどの出力から得たか」。
- `SKILL.md:56-57` の Diff Review には問題が 2 つある。`git diff --stat` は staged の変更を対象にしない。`git diff HEAD~1 --name-only` は staged も含むが、直前のコミットの変更まで混ざり、未追跡ファイルは出ない。どちらも根拠の元データとして不正確。
- スクリーンショットへの言及は e2e 系の「診断に役立つときだけ」（`agents/e2e-runner.md:17`）だけ。キットはブラウザ自動化手段を配っていない。

### 判断
- **効果**: 5x の前提「根拠（テスト出力・スクリーンショット・データ）に基づくレビュー」の、エージェント側の報告部分に対応する。人間がレビューする仕組み（CI・preview）の代わりにはならない。PR 説明では「記事への対応」ではなく「報告形式の整理」として出す。
- skill 本文は呼び出し時だけ読み込まれるため（§2）、frontmatter を変えなければ常駐コストは増えない。
- スクリーンショットを必須にすると環境依存の手段を前提にすることになるため、条件付きにする。

### 設計概要
- `skills/verification-loop/SKILL.md`
  - Output Format の各行に `— evidence:` を付ける。自動チェックは `<command> → <key output line>`、内容のレビュー（スキャナーがない場合の Security、Diff Review）は「確認した範囲・ファイル位置と具体的な所見」を根拠とする。差分を取得しただけではレビューの PASS にしない、と 1 文書く。`Commands run:` / `Not verified (reason):` / `Residual risk:` の欄を足す。
  - 「UI 変更でテストランナーやブラウザツールがスクリーンショット・トレースを出力した場合はリポジトリ相対パスで書く。出力がなければ Not verified に書く」と 1 文足す（`rules/security.md:3` に合わせ、絶対パスを避ける）。
  - Phase 5（Security Scan）と Phase 6（Diff Review）の確認対象を揃える。追跡済みの変更は `git diff HEAD`（staged と unstaged の両方）、未追跡ファイルは `git ls-files --others --exclude-standard` で列挙して中身を確認する。pre-pr ではベースブランチとの差分（`git diff <base>...HEAD`）も確認する。pre-commit では次のコミットに入る内容として `git diff --cached` も Security の対象にする。index と作業ツリーが異なる場合は、テスト結果が作業ツリーに対するものであることを evidence に書き、コミット対象に適用できなかった必須チェック（Build / Tests など）は `NOT RUN`（理由: index と作業ツリーが異なる）とする。その結果、全体判定は `INCOMPLETE` になる。
  - 各項目の状態に `PASS` / `FAIL` に加えて `NOT RUN`（理由必須）と `N/A`（そのプロジェクトに該当の仕組みがない。理由必須）を認め、実行モード（quick / full / pre-commit / pre-pr）をレポートに書く。
  - モードごとの対象チェックを定める。quick = Build（＋型検査があれば Types）、pre-commit = Build / Types / Lint / Tests / Security、full と pre-pr = 6 項目すべて。モードの対象外のチェックは `SKIPPED (mode)` と書き、全体判定に影響させない。
  - 全体判定は 3 値とする。対象内のチェックに `FAIL` があれば `FAIL`、`FAIL` はないが対象内に `NOT RUN` があれば `INCOMPLETE`、すべて `PASS` か理由付きの `N/A` なら `PASS`。
  - `READY for PR` を出せるのは pre-pr だけとする。条件は次のすべて。(1) 全体判定が `PASS`。(2) ベースブランチとの差分（`git diff <base>...HEAD`）を Security と Diff の対象に含めた。(3) 検証の時点で作業ツリーがクリーン（`git status --porcelain` が空。未コミットの修正に依存したテスト結果を PR の根拠にしないため）。(4) 検証したコミットの SHA をレポートに書く。どれか 1 つでも欠ければ、またはベースブランチを特定できなければ `NOT READY` とする。quick・full・pre-commit は PR の可否を判定しない。
  - frontmatter（`:1-5`）は変えない。
- `commands/verify.md`: 自前の Output 一覧をやめ、skill の報告形式を使うと書く（文字列 `verification-loop` は残す。`test-content-cleanup.sh:66-79` の要件）。各モードの説明（quick / full / pre-commit / pre-pr）は残す。ファイル単位の update で skill だけが旧版のまま残る環境に備え、「skill のテンプレートに欄がなくても、実行したコマンド・未検証の項目と理由・残るリスクは必ず報告する」という 1 文の互換指示を残す（項目一覧の全文は重複させない）。commands と skills は独立して配布されるため（`lib/deploy.sh:2154`、`INSTALL_COMMANDS=true`・`INSTALL_SKILLS=false` が成立する）、「skill が利用できない場合は、その旨を報告し全体判定を `INCOMPLETE` とする」という 1 文のフォールバックも置く。互換の保証はこの報告項目に限る。片方だけ旧版のまま残った環境では、全体判定の語彙（旧 `PASS/FAIL`・旧 `READY/NOT READY`）が旧版のものになりうる。判定規則を両ファイルに重複させるとずれの原因になるため、この制限は受け入れ、CHANGELOG に「`verify.md` と `verification-loop/SKILL.md` のどちらかを改変している場合は、もう片方との整合を Diff で確認すること」と書く。
- CHANGELOG（既存コマンドの出力変更なので minor）。「改変済みのファイルには非対話の update では反映されない」と注記。README は出力項目に触れていないので変更しない。
- テスト（静的）: 出力項目と判定規則は skill 側に集約して検査する。SKILL.md に `Commands run` / `Not verified` / `Residual risk` / `evidence` / `NOT RUN` / `N/A` / `SKIPPED (mode)` / `INCOMPLETE` / `git ls-files --others --exclude-standard` / `git diff HEAD` / `git status --porcelain` / 検証 SHA の記載 / ベース不明時の `NOT READY` があること。判定規則は SKILL.md 内に期待判定表（FAIL あり → FAIL、対象内 NOT RUN → INCOMPLETE、理由付き N/A のみ → PASS、quick → PR 判定なし、ベース不明 → NOT READY、作業ツリーが dirty → NOT READY、SHA 未記録 → NOT READY）として書き、テストはその行の存在を確認する。静的テストは規則が書かれていることしか保証しない。
- テスト（実セッション、human-check）: 実際の Claude Code で `/verify quick` と `/verify pre-pr`（dirty な作業ツリー）を 1 回ずつ実行し、レポートが規則どおりかを確認して結果を記録する。実行できなければ「未確認」と報告する。command 側は、skill を参照していること、4 モードの説明、互換指示の 1 文、skill 不在時のフォールバックが残っていることを検査し、項目一覧を重複して持たせない。否定の grep は言い回しを変えるだけで抜けられるので入れない。frontmatter に差分がないこと。

## 7. 候補 5: `/ambition`（30 で割る演習）

**判定: 却下**

### 事実
- commands 21 件は開発作業・Web 読解・キット運用のためのもので、見積もりやロードマップを扱うものはない（`estimate`／「見積」で grep して 0 件）。
- commands はディレクトリ単位で一括配布され、コマンドごとに出し入れする仕組みはない（`lib/deploy.sh:2154`）。追加すると standard の利用者全員に配られる。
- 原文の演習は組織の見積もりが対象で、"don't see this as a commitment; it's an experiment" と位置づけている。

### 判断
- 状態も出力書式も持たないので、プロンプト 1 段落で再現できる。
- `/plan` に混ぜると、すべての計画出力に見積もり演習が入り込む。
- 効果（野心が上がったか）を確かめる手段がない。
- 当初の評価にあった「新規は原則オプトインの方針に反する」は、リポジトリの規約に出典がないので理由から外した。

### 再検討条件
- キットの対象をチーム運営・プロダクト計画まで広げる方針が PR で合意された場合。そのときは skill 形式（公式の推奨）で作る。
- 6B の型が使われ、そこから「期限を 1/30 にした制約の洗い出し」を求める声が具体的に出た場合。

## 8. 候補 6: 記事観点の不足分

### 6A. revert rate 計測 → §5 と同じ（保留）

### 6B. 「目標・ガードレール・Done・チェック」型 → **修正して採用（低優先）**
- **事実**: 「目標＋ガードレール＋Done＋チェック方法」を 1 つにまとめた型は、agents・rules・commands・skills のどこにもない（`definition of done` / `acceptance` / `stop condition` で grep して 0 件）。`skills/prompt-patterns/SKILL.md:93-101` の Phase-wise Gated Plan は手順を並べる型で、記事の "Don't script the steps" とは逆向き。手順を指定しない型は `:79-83` の Bug→Fix の 1 行だけ。
- **判断**: 記事の中心的な主張を、エージェントに渡すプロンプトの型として残す最小の手段。本文の追記なので常駐コストは増えない（§2）。行動が変わるかは測っていないので、効果は小と見込む。
- **設計**: `skills/prompt-patterns/SKILL.md` の本文に "Goal-and-Check Brief" を 1 節追記する。要素は Goal / Guardrails / Done（機械で確認できる条件、できなければ human-check）/ Check（実行するコマンド）/ Escalate when。「手順は書かない」と明記し、Gated Plan との使い分けを 1 行添える。`/plan` は名指ししない（優先関係が未確認のため）。frontmatter は変えない。README に個別の記述はないので変更不要。CHANGELOG は patch（動作が変わらない本文追記。PR で理由を書く）。
- **テスト**: 節の見出しと 5 要素（Goal / Guardrails / Done / Check / Escalate when）の存在、frontmatter に差分がないこと。

### 6C. 根拠に基づく PR レビュー・小さい PR・ブランチごとの CI の規約 → **却下**
- `rules/git-workflow.md:4,6`、`rules/testing.md:5`、`agents/code-reviewer.md:17`、`commands/verify.md:21-27`、`commands/orchestrate.md:17,36-39` で既にカバーされている。ブランチ CI・preview・feature flag は対象プロジェクトのインフラで、キットの範囲外。

### 8.1 別件: pr-creation-log の説明と実装の食い違い（記事とは無関係）
- `features/pr-creation-log/feature.json:4` は "Log PR URL and provide review command after PR creation"、README.md:487 は「URL を記録」と書いている。実装は stderr に 1 行出すだけで、記録もしないし、レビューコマンドも案内しない。async hook の stderr が利用者に見えるかは未確認。
- 説明を実装に合わせる patch か、実装を説明に合わせるかは、この文書の範囲外。別 PR で扱うかどうかを判断してほしい。

### 8.2 別件: 既定オフの新 feature は既存利用者に通知がほぼ届かない
- update の経路では `load_profile_config "$PROFILE"` が先に新しいキーへ profile の値（`false`）を入れる（`wizard/wizard.sh:432`）。`_detect_and_write_pending_features` は値が空でないフラグを飛ばす（`lib/recommendation.sh:169-170`）。関数単体の実験では、`load_profile_config standard` の後に pending ファイルが作られなかった。
- end-to-end（scratch HOME での `setup.sh --update`）では確認していない。今回の採用分は新しい feature を作らないので影響しないが、将来オプトインの hook を足すときの前提になる。

## 9. Phase 2 の進め方（承認された場合）

作業ブランチ `feat/ambition-bottleneck` を main から切る。1 項目 1 コミットで、順序は次のとおり。

1. 候補 4（verify の報告形式と diff 取得の修正）
2. 候補 1（`/impossible`）
3. 6B（prompt-patterns への追記）
4. 候補 2（実機で優先関係を確認してから。確認できなければ planner.md だけ変更するか、見送る）

最終的な版は **0.80.0**（新コマンドの追加で minor）とし、CHANGELOG の 1 つの版にまとめる。push と PR 作成は指示を待つ。

### Phase 2 全体の Done（依頼文の完了条件をこの設計に当てはめたもの）
- `git ls-files -z '*.sh' | xargs -0 -n 1 shellcheck -S warning` が通る。
- `bash tests/run-unit-tests.sh`、`bash tests/run-scenarios.sh`、`bash tests/run-mdm-tests.sh`（単独実行）が通る。fonts の既知の FAIL は main でも同じ結果になることを差分で確認する。`run-unit-tests.sh` は Bash 3 系では SKIP して exit 0 で終わるため（`tests/run-unit-tests.sh:8`）、Bash 4+ の実体で実行し、追加したテストが実際に走った出力を確認する。終了コードだけを合格の根拠にしない。
- 配布物の差分を main と比べる。`--dry-run` は「実環境 vs シミュレーション」の比較なので（`lib/dryrun.sh:114`）、main との比較基準には使わない。代わりに次で確認する。
  - fresh: profile ごとに、main の checkout と本ブランチの checkout からそれぞれ空の scratch HOME へ `setup.sh --non-interactive --profile=<p> --fonts=false --ghostty=false --codex-plugin=false --plugins=` で導入し（`tests/helpers.sh:35-88` と同じく `WCE_SKIP_NPM_INSTALL=1`・`SAFETY_NET_SKIP_NPM_INSTALL=1`・ダミーの `claude` を PATH に置く）。これだけでは前提ツール（`lib/prerequisites.sh`）や Biome（full の `ENABLE_BIOME_HOOKS`、`setup.sh:194-226`）の導入は止まらないため、比較の前に必要な依存ツールと Biome が導入済みであることを読み取り専用で確認し、不足していれば比較を中止して報告する（feature を無効化して回避はしない）。`~/.claude` を比較する。比較用のコピーでは、それぞれの scratch HOME の絶対パスを共通のプレースホルダーに置換してから比べる（settings.json などには `__HOME__` が実パスとして埋め込まれるため。`lib/json-builder.sh:54`）。比較の対象は「配布ファイルの集合」とし、manifest の `files` に載るパスとその内容で比べる。manifest・snapshot・バックアップ・ログ（`logs/` など実行時に生成されるもの）は比較の対象外と明記する。差分が `commands/impossible.md`、`commands/learn.md`、`commands/verify.md`、`skills/verification-loop/SKILL.md`、`skills/prompt-patterns/SKILL.md` と、候補 2 を実装した場合の `agents/planner.md`（と `commands/plan.md`）に限られる。settings.json と CLAUDE.md には差分がない。
  - update: main で導入した scratch HOME に対し、本ブランチの `setup.sh --update --dry-run` と `setup.sh --update --non-interactive` を実行する。判定は「更新の前後で内容（バイト）が変わった配布ファイルが上の一覧に限られる」で行う。未改変ファイルは内容が同じでもコピーされて更新一覧に載るため（`lib/update.sh:1771`, `:2755`）、更新ログ・件数・mtime は判定に使わない。
  - 混在 update: main で導入した後に、(a) `commands/verify.md` だけを利用者が改変した環境、(b) `skills/verification-loop/SKILL.md` だけを改変した環境（候補 2 を実装した場合は `agents/planner.md` だけを改変した環境も）を作り、非対話の update を実行する。改変したファイルは保持され、残りは更新されること、どの組み合わせでも未検証項目と残るリスクを報告する指示が失われないことを確認する。
  - `setup.sh --dry-run` と `setup.sh --update --dry-run` そのものも実行し、エラーなく終わることと出力内容を記録する。
- 候補 2 で `commands/plan.md` も変更した場合は、`INSTALL_AGENTS=false`・`INSTALL_COMMANDS=true` の保存設定（`--config` で指定）で fresh と update を実行し、plan.md が配られ planner.md が配られないこと、plan.md にフォールバックがあることを確認する。
- minimal には `impossible.md` と commands/skills の変更が配られない。候補 2 を実装した場合は `planner.md` の変更だけが届く。standard と full には全部届く。
- uninstall で `commands/impossible.md` が消える（manifest に載る）。
- README.md と README.en.md の件数・説明が揃う。

## 10. 未確認事項とリスク

| 事項 | 影響 | 扱い |
|---|---|---|
| `~/.claude/commands/plan.md` と組み込み `/plan` の優先関係 | 候補 2 の効果 | プリントモードではユーザーレベルの plan.md が優先されることを実機で確認し、plan.md も変更した（§4 の追加の確認）。対話モードは未確認 |
| commands ファイルの frontmatter で `disable-model-invocation` が効くか | 候補 1 の自動起動を防げるか | 効かなくても無視されるだけ。実 CLI で確認できなければ「未確認」と報告する |
| 報告テンプレートを変えたとき、モデルが根拠を中身のある形で埋めるか | 候補 4 の効果 | CI では測れない。実セッションで観察する |
| Append を選んだときの二重 frontmatter と、次回 update での改変消失 | 既存ファイルを変更する候補 2・4・6B | 推論で、実測していない。CHANGELOG に注意書きを入れる |
| 非対話の update（auto-update・`/update-kit`）では、改変済みファイルに変更が届かない | 候補 2・4・6B | 既存の性質。CHANGELOG に明記する |
| WSL・MSYS の実機 | 採用分はシェルを変えないので影響は小さいと見込む | 実機では確認しない。報告に「未確認」と書く |
| 記事の効果（revert rate の改善など）がこのキットの変更で生じるか | 全体 | 計測手段がない。効果は主張しない |
