[English README](README.en.md) | [更新履歴 (CHANGELOG)](CHANGELOG.md)

# Claude Code Starter Kit

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Platform: macOS/Windows](https://img.shields.io/badge/Platform-macOS%20%7C%20Windows-blue.svg)](#-インストール)

Claude Code を初めて使う人でも、**ワンコマンドで開発環境を整えられる** セットアップキットです。
プログラミングやターミナルが初めての方にもわかるように、やさしく説明しています。

> **このキットは、株式会社クラウドネイティブ代表取締役社長・文部科学省最高情報セキュリティアドバイザーの齊藤愼仁が普段使っている Claude Code 環境をそのまま再現できる内容になっています。**

## Quick Start

**Mac:**

```bash
curl -fsSL https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.sh | bash
```

**Windows（PowerShell を管理者で実行）:**

```powershell
irm https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.ps1 | iex
```

> インストール後はターミナルを再起動して `claude` を実行。詳しくは [インストール](#-インストール) を参照。

---

## 目次

- [はじめに](#-はじめに)
- [必要なもの](#-必要なもの)
- [このキットでできること](#-このキットでできること)
- [インストール](#-インストール)
- [ウィザードの流れ](#-ウィザードの流れ)
- [ウィザード設定と反映先の対応表](docs/wizard-config-mapping.md)
- [プロファイルの選び方](#-プロファイルの選び方)
- [主な機能](#-主な機能)
- [セットアップ後にできること](#-セットアップ後にできること)
- [非対話モード](#-非対話モード自動セットアップ)
- [MDM 一括配布（macOS）](docs/mdm/README.md)
- [カスタマイズ](#-カスタマイズ)
- [アンインストール](#-アンインストール)
- [FAQ](#-faq)
- [トラブルシューティング](#-トラブルシューティング)
- [ディレクトリ構成](#-ディレクトリ構成)
- [更新履歴](#-更新履歴)
- [ライセンス](#-ライセンス)

---

## 🌟 はじめに

### Claude Code とは？

**Claude Code** は、Anthropic が提供する **CLI（コマンドラインインターフェース）ツール** です。
ターミナル（後述）から Claude AI に指示を出して、以下のようなことを手伝ってもらえます：

- コードの作成・修正
- 設計の相談・計画づくり
- コードのレビュー（間違いがないかチェック）
- テストの作成・実行
- バグ（不具合）の調査・修正

つまり、**AI がプログラミングのパートナーになってくれるツール** です。

### ターミナルとは？

**ターミナル** は、パソコンを **文字の命令（コマンド）で操作するアプリ** です。
普段はマウスでクリックして操作しますが、ターミナルでは「ファイルを開く」「ソフトをインストールする」といった操作を **短い命令文をキーボードで入力して実行** します。

| OS | ターミナルの開き方 |
|---|---|
| **macOS** | Spotlight（`Cmd + Space`）で「ターミナル」と入力して起動 |
| **Windows** | セットアップ時は「PowerShell」、セットアップ後は「**Windows Terminal + WSL**」を使います（[使い方はこちら](#windows-での使い方)） |

### エディタ（コードエディタ）とは？

**エディタ** は、プログラムのコード（テキスト）を書いたり編集したりするための **専用アプリ** です。
メモ帳（テキストエディット）のプログラミング向け高機能版と考えてください。コードの色分け表示、入力補完、エラー検出など、コーディングを助ける機能が備わっています。

> **Claude Code 自体はターミナルで動くため、エディタがなくても使えます。**
> ウィザードのエディタの質問は、使用環境の記録（設定の保存・将来の連携機能）のためのものです。
> **エディタを持っていない場合や、よくわからない場合は「なし」を選べば問題ありません。**

#### おすすめエディタ：VS Code

**[VS Code（Visual Studio Code）](https://code.visualstudio.com/)** は、Microsoft が提供する **無料** のコードエディタで、世界で最も多くの開発者に使われています。初心者からプロまで幅広く対応しており、日本語にも対応しています。

| OS | インストール方法 |
|---|---|
| **macOS** | [公式サイト](https://code.visualstudio.com/) からダウンロード → `.app` をアプリケーションフォルダにドラッグ |
| **Windows** | [公式サイト](https://code.visualstudio.com/) からダウンロード → インストーラーを実行 |

> **ヒント**: macOS でインストール後、VS Code を開いて `Cmd + Shift + P` →「shell command」と入力 →「**Shell Command: Install 'code' command in PATH**」を実行すると、ターミナルから `code` コマンドで VS Code を起動できるようになります。これを済ませておくと、ウィザードで「VS Code」を選んだときにスムーズに連携できます。

#### その他の選択肢

| エディタ | 特徴 | 公式サイト |
|---|---|---|
| **Cursor** | VS Code ベースの AI 特化エディタ | [cursor.com](https://www.cursor.com/) |
| **Zed** | 超高速・軽量な次世代エディタ | [zed.dev](https://zed.dev/) |
| **Neovim** | ターミナルベースの上級者向けエディタ | [neovim.io](https://neovim.io/) |

### このキットは何をしてくれるの？

Claude Code をインストールしただけでは、まっさらな状態です。
このスターターキットは、**プロの開発者が使うような便利な設定を一括でセットアップ** してくれます。

具体的には：
- AI エージェント（役割ごとの専門アシスタント）をインストール
- コーディングルール（お手本となる書き方のガイド）を設定
- ショートカットコマンド（よく使う操作をワンタッチ化）を追加
- 安全装置（コードの問題を自動で検出する仕組み）を設定

---

## ✅ 必要なもの

セットアップを始める前に、以下を確認してください。

| 項目 | 条件 |
|---|---|
| パソコン | macOS / Windows 10 以降（64bit） |
| インターネット | 必須（ツールのダウンロードに使います） |
| 空き容量 | 1GB 以上 |
| メモリ | 4GB 以上（8GB あると安心） |
| 管理者権限 | ソフトのインストールに必要です |

> **補足**: Windows の場合、WSL2（Windows Subsystem for Linux）を使ってセットアップを行います。
> WSL2 が入っていなくても、セットアップ時に自動でインストールされます（管理者権限が必要です）。

> **前提ツールは自動導入**: セットアップに必要な `git` `jq` `curl` GNU `sed` GNU `awk` `bash 4+` Node.js `22.19+` `tmux` `gh` は、見つからない場合や最低版を満たさない場合に自動で導入・更新を試みます。macOS の Bash 3.2 問題も自動検出して Bash 4+ へ切り替えます。自動導入に失敗した場合のみ、最後に手動コマンドを案内してセットアップを失敗として終了します。

> **Claude Code のバージョン**: キットが生成する hook 設定は Claude Code `2.1.89` 以上を前提とします（v0.79.0 以降）。キットは CLI のバージョンを検査しないため、CLI のバージョンを固定している場合は `claude --version` で確認し、古い場合は `claude update` で更新してください。

> **Linux について**: このキットは macOS と Windows を対象としています。Linux で利用する場合は、ディストリビューション（Ubuntu, Fedora 等）やデスクトップ環境（GNOME, KDE 等）に応じた調整が必要になる場合があります。方法 1 のワンライナーまたは方法 3 の手動インストールをお試しください。

---

## 🧰 このキットでできること

| できること | 説明 |
|---|---|
| ワンコマンドセットアップ | コマンド 1 つで環境構築が完了 |
| 対話型ウィザード | 質問に答えるだけで最適な設定が選べる |
| 3 つのプロファイル | 自分に合ったレベルの設定を選択 |
| 日本語対応 | ウィザードもドキュメントも日本語 OK |
| Ghostty ターミナル（macOS のみ） | 高機能ターミナルの自動インストール・設定 |
| 非対話モード | CI/CD や自動化にも対応 |
| クリーンアンインストール | 追加したものだけを安全に削除 |

---

## ⚠️ 前提条件：Claude アカウント（有料）

**Claude Code を使うには、Anthropic の有料アカウントが必要です。** 無料プランでは利用できません。

### 料金プラン一覧

| プラン | 月額料金 | 対象 | 特徴 |
|--------|----------|------|------|
| **Pro** | $20/月 | 個人（入門） | Claude Code 利用可能、基本的な使用量 |
| **Max（5x）** | $100/月 | 個人（ヘビーユース） | Pro の 5 倍の使用量、長時間のコーディングに最適 |
| **Max（20x）** | $200/月 | 個人（プロ向け） | Pro の 20 倍の使用量、大規模プロジェクト向け |
| **Teams Standard** | $25/ユーザー/月 | チーム | 共有ワークスペース、管理者機能、SSO（SAML） |
| **Teams Premium** | $150/ユーザー/月 | チーム（上位） | Standard 全機能 + 高い使用量上限 |
| **Enterprise** | 要問い合わせ | 大企業 | カスタム契約、監査ログ、高度なセキュリティ |

> **💡 Claude Code を本気で使うなら Max 20x が結局一番おすすめ**
>
> Pro プラン（$20/月）でも Claude Code は利用できますが、実際に開発作業で使い始めると **驚くほど早くクレジットを使い切ってしまいます。** Claude Code はチャットと違い、コード生成・ファイル読み書き・テスト実行など 1 つのタスクで大量のトークンを消費するためです。
>
> - **Pro（$20/月）**: お試し・軽い作業向け。本格的な開発にはすぐ足りなくなる
> - **Max 5x（$100/月）**: 日常的に Claude Code を使う開発者向け。ただし集中して使うと足りなくなることも
> - **Max 20x（$200/月）⭐ イチオシ**: 結局これが **一番コスパがいい**。使用量あたりの単価が最も安く、クレジット切れのストレスから解放される。さらに使い切っても **自動追加購入（Add-on Credits）機能** があるので、作業が途中で止まる心配がない
>
> 個人的な実感として、Max 5x でも本気で開発していると月の途中で足りなくなることがあります。**最初から Max 20x にしておくのが、結果的に一番快適でコスパも良い** です。

> **注意**: 上記は 2026 年 3 月時点の参考価格です。最新の料金は [claude.com/pricing](https://claude.com/pricing) をご確認ください。
> Codex Plugin（OpenAI 連携）を使う場合は、別途 ChatGPT の対象プラン契約、または OpenAI API キー認証と OpenAI API の利用料金が必要です。

### 個人で使う場合

[Claude Pro または Max プラン](https://claude.com/pricing)に加入してください。

1. [claude.ai](https://claude.ai) にアクセスしてアカウントを作成
2. 「Upgrade to Pro」または「Upgrade to Max」からプランに加入
3. 以降のインストールが完了したら `claude` コマンドを実行すると、ブラウザが開いてログイン画面が表示されます

### 会社・チームで使う場合

**Claude for Teams** または **Claude for Enterprise** プランを利用します。

- まだ契約がない場合 → 情報システム部門や上長に相談してください
- 既にチーム契約がある場合 → 管理者にメンバー追加を依頼してください（管理者は [claude.ai](https://claude.ai) の管理画面からメンバーを招待できます）
- AWS Bedrock / Google Vertex AI / Microsoft Foundry 経由で利用する場合 → [サードパーティ連携ドキュメント](https://code.claude.com/docs/en/third-party-integrations)を参照

### 初回ログイン（認証方式の選択）

`claude` コマンドを初めて実行すると、認証方式を選択する画面が表示されます。

| 方式 | おすすめの人 | 説明 |
|------|-------------|------|
| **Claude.ai アカウント（OAuth）** ⭐ 推奨 | 個人・チーム利用 | ブラウザが開き、claude.ai にログインするだけ。Pro/Max/Teams/Enterprise プランで利用可能 |
| **Anthropic Console（API キー）** | API 従量課金を使いたい開発者 | [console.anthropic.com](https://console.anthropic.com) で API キーを発行し、トークン単位で課金 |

**迷ったら「Claude.ai アカウント（OAuth）」を選んでください。** ブラウザでログインするだけで完了し、追加の設定は不要です。

#### OAuth ログインの手順

1. ターミナルで `claude` を実行
2. 認証方式の選択画面で **Claude.ai アカウント** を選択
3. ブラウザが自動で開き、claude.ai のログイン画面が表示される
4. メールアドレスとパスワードでログイン（チーム利用の場合は SSO）
5. 「Claude Code を許可しますか？」の確認画面で「許可」をクリック
6. ターミナルに戻ると認証完了 — すぐに使い始められます

#### API キー認証の手順（上級者向け）

1. [console.anthropic.com](https://console.anthropic.com) にアクセスしてアカウントを作成
2. 支払い方法を設定（クレジットカード）
3. API キーを発行
4. ターミナルで `claude` を実行し、認証方式で **API キー** を選択
5. 発行した API キーを入力

> **注意**: API キー方式はトークン単位の従量課金です。Pro/Max プランのような定額制ではありません。

---

## 🚀 インストール

- **Mac の方** → 方法 1 をお使いください（もっとも簡単でおすすめ）
- **Windows の方** → 方法 2 をお使いください

### 方法 1: ワンライナー（Mac）

**ステップ 1**: ターミナルを開きます（上の「ターミナルとは？」を参照）

**ステップ 2**: 以下のコマンドをコピーして、ターミナルに貼り付けて `Enter` を押します

```bash
curl -fsSL https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.sh | bash
```

> このコマンドは「インターネットからセットアップ用スクリプトをダウンロードして実行する」という意味です。
> `curl` はファイルをダウンロードするコマンド、`bash` はそれを実行するコマンドです。

**ステップ 3**: ウィザード（対話型の質問画面）が始まるので、画面の指示に従って選択していきます

#### 質問なしで一括セットアップしたい場合

ウィザードの質問をスキップして、Standard プロファイルの推奨設定で一括インストールできます：

```bash
curl -fsSL https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.sh | bash -s -- --non-interactive
```

> Standard プロファイルのエージェント、ルール、コマンド、スキル、フック、プラグインがすべて自動でインストールされます。

---

### 方法 2: Windows PowerShell（WSL2 を使用）

**ステップ 1**: キーボードの `Windows` キーを押して「PowerShell」と入力し、**右クリック →「管理者として実行」** を選択します

> WSL2 のインストールに管理者権限が必要です。既に WSL2 がインストール済みなら管理者権限は不要です。

**ステップ 2**: 以下のコマンドをコピーして貼り付け、`Enter` を押します

```powershell
irm https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.ps1 | iex
```

> このコマンドは PowerShell 版のインストールスクリプトをダウンロードして実行します。
> WSL2 と Ubuntu が未インストールの場合は自動でインストールされます（再起動が必要な場合があります）。

**ステップ 3**: セットアップが完了したら、**Windows Terminal + WSL** で使い始めます

> **重要**: Claude Code は PowerShell では動きません。必ず **WSL (Ubuntu)** 環境内で実行してください。

### Windows での使い方

セットアップ完了後、Claude Code を使うには **Windows Terminal** から WSL (Ubuntu) を開きます。

#### Windows Terminal のインストール（推奨）

Windows 11 には標準搭載されています。Windows 10 の場合は Microsoft Store から無料でインストールできます：

```powershell
winget install --id=Microsoft.WindowsTerminal
```

#### Claude Code の起動方法

| 方法 | 手順 |
|---|---|
| **方法 A（おすすめ）** | Windows Terminal を開く → タブバーの「v」→「**Ubuntu**」を選択 |
| **方法 B** | PowerShell で `wsl` と入力して Enter |

Ubuntu のターミナルが開いたら、以下のように入力します：

```bash
cd ~/my-project    # 作業したいフォルダに移動
claude             # Claude Code を起動
```

> **Windows Terminal + WSL2 の利点**:
> - 特殊文字・カラー・Unicode を正しく処理し、Claude Code のインターフェースとの相性が最も良い
> - タブ切り替えで Windows/Linux 環境を行き来できる
> - Bash sandboxing がフル動作する
> - Shift+Enter の改行も `/terminal-setup` で設定可能

#### 管理者権限が使えない場合

管理者権限がない環境では Git Bash モードが使えます：

```powershell
powershell -File install.ps1 --git-bash
```

---

### 方法 3: 手動インストール（中身を確認したい人向け）

```bash
git clone https://github.com/cloudnative-co/claude-code-starter-kit.git
```

> リポジトリ（プロジェクトの保管場所）を自分のパソコンにコピーします。

```bash
cd claude-code-starter-kit
```

> ダウンロードしたフォルダの中に移動します。`cd` は「ディレクトリを移動する」コマンドです。

```bash
./setup.sh
```

> セットアップウィザードを起動します。`./` は「今いるフォルダの中のファイルを実行する」という意味です。

---

## 🧭 ウィザードの流れ

セットアップを実行すると、以下の順番で質問が表示されます。
それぞれ **番号を入力して `Enter` を押すだけ** で進められます。

```
1. 言語選択        → 日本語 or English
2. プロファイル    → Minimal / Standard / Full / Custom
3. Codex Plugin    → 外部AIツール連携（わからなければ「いいえ」でOK）
4. 新しい /init    → Claude Code の対話型 /init を使うか（Custom のみ）
5. エディタ        → VS Code / Cursor / Zed / Neovim / なし
6. Ghostty         → ターミナルアプリの自動設定（macOS のみ・Full/Custom）
7. フォント        → プログラミングフォントの導入（Custom のみ質問）
8. フック          → 安全装置の選択
9. プラグイン      → 追加機能の選択
10. Claude Code 帰属 → コミットとPRの帰属表示を残すか
11. 確認・デプロイ   → 設定内容を確認して実行
```

> **迷ったら？** すべての質問には「おすすめ」のマークが付いています。
> 何を選べばいいかわからない場合は、**Standard プロファイル** を選べば間違いありません。

> **エディタの質問について**: ステップ 5 で「どのエディタを使っていますか？」と聞かれます。
> これは使用しているエディタを記録するための設定です（現在この選択で挙動が変わる機能はありません）。
> **エディタをインストールしていない場合や、わからない場合は「5) なし」を選んでください。** Claude Code の動作には影響しません。
> エディタの詳細は「[エディタ（コードエディタ）とは？](#エディタコードエディタとは)」をご覧ください。

> **選択肢がどこに反映されるか知りたい場合**: 詳細は [ウィザード設定と反映先の対応表](docs/wizard-config-mapping.md) を参照してください。`PROFILE` のように preset として使われる項目と、`settings.json` に直接書かれる項目を分けて確認できます。
>
> **新しい /init について**: `Minimal` `Standard` `Full` では Claude Code の新しい対話型 `/init` を既定で有効にします。`Custom` では有効化するかどうかを選べます。

---

## 🎛️ プロファイルの選び方

プロファイルとは「どのくらいの機能を入れるか」を決めるプリセット（お決まりセット）です。

### Minimal（ミニマル）

- **おすすめ**: まずは軽く試してみたい人
- **含まれるもの**: エージェントとルールだけ
- **特徴**: 軽量でシンプル

### Standard（スタンダード）⭐ おすすめ

- **おすすめ**: ほとんどの人に最適
- **含まれるもの**: エージェント、ルール、コマンド、スキル、主要なフック
- **特徴**: バランスの良い定番セット

### Full（フル）

- **おすすめ**: すべての機能を使いたい人
- **含まれるもの**: 上記すべて + 全フック + Codex Plugin + Ghostty セットアップ（macOS のみ）
- **特徴**: フル装備

| 機能 | Minimal | Standard | Full |
|---|:---:|:---:|:---:|
| エージェント（AI アシスタント） | ✅ | ✅ | ✅ |
| ルール（コーディング規約） | ✅ | ✅ | ✅ |
| コマンド（ショートカット） | - | ✅ | ✅ |
| スキル（専門知識） | - | ✅ | ✅ |
| フック（安全装置） | - | 主要 | 全部 |
| プラグイン（拡張機能） | - | 5個 | 15個 |
| フォント（IBM Plex Mono / HackGen NF） | - | ✅ | ✅ |
| Codex Plugin（外部 AI 連携） | - | 任意 | ✅ |
| Ghostty（ターミナル設定） | - | - | macOS のみ |

---

## ✨ 主な機能

### 🤖 エージェント（9種類）

エージェントは、**特定の役割に特化した AI アシスタント** です。
必要に応じて Claude が自動で使い分けてくれます。

| エージェント | 役割 | いつ使われる？ |
|---|---|---|
| **planner** | 計画の立案 | 複雑な機能を実装するとき |
| **architect** | 設計の相談 | システム構成を決めるとき |
| **tdd-guide** | テスト駆動開発 | 新機能の開発やバグ修正 |
| **code-reviewer** | コードレビュー | コードを書いた後の品質チェック |
| **security-reviewer** | セキュリティ検査 | セキュリティに関わる変更 |
| **build-error-resolver** | ビルドエラー修正 | ビルド（コンパイル）が失敗したとき |
| **e2e-runner** | E2E テスト | 画面操作の自動テスト |
| **refactor-cleaner** | コード整理 | 不要なコードの削除・整理 |
| **doc-updater** | ドキュメント更新 | README やドキュメントの更新 |

### 💬 スラッシュコマンド（22個）

スラッシュコマンドは、Claude に **ワンタッチで指示を出すショートカット** です。
Claude Code のチャットで `/` に続けて入力します。

| コマンド | 何をしてくれる？ |
|---|---|
| `/plan` | 完了条件と確認方法を先に決めてから、作業の計画を立てる |
| `/tdd` | テストを先に書いてから実装する流れ |
| `/build-fix` | ビルドエラーを自動で修正 |
| `/e2e` | 画面操作の自動テストを作成・実行 |
| `/verify` | 最終チェック（テスト、型チェック等）。実行したコマンド、確認できなかった項目とその理由、残るリスクも報告する |
| `/checkpoint` | 現在の作業を区切りとして記録 |
| `/refactor-clean` | 不要なコードを見つけて整理 |
| `/update-docs` | ドキュメントを最新の状態に更新 |
| `/research` | コードベースの深い調査（RPI ワークフロー） |
| `/web-article` | URL の記事を Defuddle で抽出し構造的に要約（事実と意見を分離） |
| `/oss-analyze` | GitHub/公式 Doc を抽出し OSS を技術×導入判断で整理 |
| `/web-source-review` | URL を抽出し情報源としての信頼性を評価 |
| `/handover` | セッション引き継ぎドキュメントの生成 |
| `/impossible` | エージェントが達成できなかったタスクを `IMPOSSIBLE.md` に記録し、再挑戦の候補を洗い出す |
| `/update-kit` | スターターキットを手動で最新版に更新 |
| `/audit-config` | 個人設定（CLAUDE.md ユーザーセクション・user-*.md）に旧モデル向けの不要な指示が残っていないか監査 |

### ✍️ 日本語業務文書の品質基準スキル（cloudnative-writing-baseline）

日本語の業務文書（提案書・報告・議事録・メール・Slack 投稿・要約のほか、PR 説明・Issue コメント・CHANGELOG・README などの開発文書）を作成・修正・要約・レビューするときに、**事実を作らない・確度を変えない・事実と推論を混同しない・元情報の意味を変えない**という意味品質の下限を守らせる規範スキルです（Standard / Full で導入）。本文を自動で読み込むかは description / when_to_use をもとに Claude が判断します。明示的に使うときは `/cloudnative-writing-baseline` で呼び出せます。

- **校正ツールではありません**: 誤字脱字・表記ゆれ・敬語の正誤といった機械的な校正や、一文一行・太字・脚注などの組版規則は対象外です。媒体固有・用途固有のスキルと併用する前提で、書式や文体はそれらを優先します。
- **日本語の文書が対象**: description / when_to_use を日本語の業務文書に限定しているため、英語の文書では通常発火しません。言語で機械的に制御する仕組みはなく、`/cloudnative-writing-baseline` で明示的に呼べば英語の文書にも適用されます。英語（`--language=en`）の環境にも同梱されますが、常時ロードされるのはスキル一覧に載る description + when_to_use（合計約 260 字）だけです。
- CloudNative Inc. が社内運用していた `cloudnative-writing-baseline` v1.0.0 を MIT で公開したもので、本文は社内版と同一です。以後はこのリポジトリを正として更新します。

### 🌐 Web 取得スキル（web-content-extraction）

URL・公式ドキュメント・ブログ・ニュース・OSS ページを読むとき、**生 HTML を直接読まずに [Defuddle](https://github.com/kepano/defuddle) で本文を Markdown/JSON 化** してから読むための実行スキルです（Standard / Full で導入）。`/web-article`・`/oss-analyze`・`/web-source-review` の3コマンドと CLAUDE.md の標準ルールがこのスキルを使います。

- **Node.js 22.19+ が必要**（22/24 でテスト）。セットアップは不足時に自動導入・更新を試み、最低版を満たせなければ配備前に失敗します。導入時に `npm ci --omit=dev` が自動実行されます。
- **セキュリティ**: SSRF 多層防御（http(s) 限定・内部/プライベート IP 拒否・接続 IP pin・リダイレクト各ホップ検査）、非フェッチ DOM（外部サブリソース取得・スクリプト実行なし）、PDF は CJK 対応・解凍爆弾対策付き。開発時のみ `ALLOW_PRIVATE_URLS=true` で内部 URL を許可。
- **依存の自動更新（opt-in）**: `web-content-update` フックが SessionStart でスキルの依存（defuddle/jsdom/pdfjs-dist/undici）を更新（24h スロットル・テストゲート+ロールバック）。**Full のみ既定有効**、Standard では opt-in。手動更新は `npm run update:deps`。

### 🪝 フック（安全装置・12個）

フックは **自動で動作する安全装置** です。コードを書いたり保存したりしたときに、自動でチェックが走ります。

| フック | 何をしてくれる？ |
|---|---|
| **Safety Net** | **破壊的な git/ファイルシステムコマンド（`git reset --hard`、`rm -rf` 等）の偶発的な実行を抑止** |
| **自動アップデート** | **セッション開始時にスターターキットの最新版を自動で適用** |
| Tmux リマインダー | foreground の dev サーバーに run_in_background を提案（非ブロック） |
| Doc ブロッカー | SUMMARY/REPORT 等のアドホック文書のみ確認に降格（一般文書は素通し） |
| Prettier 自動フォーマット | JS/TS ファイルを自動で見た目を整える |
| Biome 自動フォーマット | JS/TS ファイルを整形・lint（Full は Prettier の代わりに Biome） |
| PR 作成ログ | Pull Request の URL を記録 |
| コンパクト前スナップショット | compact 直前に tracked 変更を git stash に退避（opt-in） |
| ドキュメントサイズガード | CLAUDE.md/AGENTS.md の肥大化を警告（非ブロック・Full のみ） |
| Web 取得スキル更新 | web-content-extraction スキルの依存を起動時に自動更新（opt-in・Full のみ既定有効） |
| 機能レコメンド | 選択プロファイルで利用可能になった新機能を通知 |
| ネイティブファイルツール | auto / bypassPermissions モードでも Read/Edit/Write を優先させ、上記の Edit\|Write 系フック・paths 付き Rules・ネストした CLAUDE.md・native rewind が効く状態を保つ（Standard / Full 既定有効） |

#### Safety Net とは？

[cc-safety-net](https://github.com/kenryu42/cc-safety-net) は、Claude Code が実行しようとする Bash コマンドを **事前にチェックして、偶発的な破壊的操作を抑止する** 安全装置（footgun 防止）です。コマンド文字列のパターンマッチングに基づくため、意図的な回避やプロンプトインジェクション対策としては設計されていません。

ブロックされるコマンドの例：
- `git reset --hard` — コミットしていない変更が消える
- `git checkout -- <file>` — ファイルの変更が消える
- `git push --force` — リモートの履歴が上書きされる
- `rm -rf` — ファイル/ディレクトリの不可逆削除

```
Claude Code が Bash コマンドを実行しようとする
  ↓
PreToolUse フック（Safety Net）が発火
  ├── 安全なコマンド → そのまま通過
  └── 破壊的コマンド → ブロック（実行されない）
```

STRICT モード（`CC_SAFETY_NET_STRICT=1`）が有効で、パース不能なコマンドも fail-closed（ブロック）になります。

> **Standard / Full プロファイルでデフォルト有効です。** 未導入の場合はセットアップが `cc-safety-net` を npm で自動インストールします（lifecycle script を実行しない `--ignore-scripts` 付き）。自動インストールに失敗した場合は `npm install -g --ignore-scripts cc-safety-net` を手動で実行してください。

#### 自動アップデートとは？

Claude Code の **SessionStart / SessionEnd** ごとに、スターターキットの最新版が GitHub にリリースされていないかを **自動でチェック** します。新しいバージョンが見つかった場合、そのままバックグラウンドで自動更新を実行します。

```
Claude Code セッション開始 / 終了
  ↓
SessionStart / SessionEnd フック発火
  ├── lock 確認（別の自動更新が実行中 → 何もしない）
  └── GitHub からバージョン取得
      ├── 最新版と一致 → 何もしない
      └── 新バージョンあり → バックグラウンドで pull + setup.sh --update
```

- **毎セッション確認**: 起動直後と終了時の両方で最新版を確認します
- **lock で重複防止**: すでに自動更新が動いている間は二重実行しません
- ユーザー設定は 3-way merge で保持されます（自分のコマンドを使う設定・hook が消えることはありません）。ただし kit が配布している hook エントリは kit 版が正です: エントリ自体を書き換えていた場合や、kit のコマンドを別の matcher で追加登録していた場合は、更新時に kit 版 1 件へ統合されます
- ワンライナーインストール（`~/.claude-starter-kit/`）の場合のみ動作します
- **SessionEnd は best-effort**: 異常終了時は start 側のチェックだけに依存します
- **dirty check**: kit リポジトリにローカル変更がある場合は更新をスキップし、`git stash` を案内します
- **復旧案内**: 更新に失敗した場合、バックアップパスと復元コマンドを表示します（`~/.claude.backup.<timestamp>` から復元可能）
- **互換性**: Claude Code `2.1.89` 以上が必要です。旧版向けの `SessionStart` + 24h cache へのフォールバックは v0.79.0 で廃止しました。`claude --version` で確認し、古い場合は `claude update` で更新してください
- **失敗の持ち越し**: バックグラウンド更新に失敗した場合は結果を保存し、次回 hook 実行時に 1 回だけ警告します

> **auto-update の手動復旧**: auto-update 無効環境などで、確実に最新版へ更新して hook を再配備したい場合は次を実行してください。
>
> ```bash
> test -z "$(git -C ~/.claude-starter-kit status --porcelain 2>/dev/null)" && git -C ~/.claude-starter-kit fetch --tags && git -C ~/.claude-starter-kit pull --ff-only && bash ~/.claude-starter-kit/setup.sh --update || echo "Local changes detected in ~/.claude-starter-kit. Run: cd ~/.claude-starter-kit && git stash -u"
> ```
>
> dirty な作業ツリーでは安全のため停止します。その場合は `git stash -u` などで退避してから再実行してください。

> **Standard / Full プロファイルでデフォルト有効です。** ウィザードのフック選択で無効にできます。

#### コンパクト前スナップショットとは？（opt-in）

compact 直前に、tracked ファイルの変更を `git stash create` + `git stash store` で **stash リストに退避** するフックです。ブランチ履歴にコミットは作られず、作業ツリーもステージ状態も一切変化しません。untracked ファイル（.gitignore 漏れの機微ファイル等）を巻き込むこともありません。

```
compact が発火
  ↓
PreCompact フック実行
  └── git stash create + store: tracked 変更を 'pre-compact snapshot' として stash に退避
  ↓
compact 実行（コンテキスト圧縮）
```

復元したい場合は `git stash list` で `pre-compact snapshot` を探して `git stash apply` してください。git リポジトリ外のプロジェクトでは何も起きません（エラーにはなりません）。

> **全プロファイルでデフォルト無効（opt-in）です。** 現行の Claude Code はネイティブの checkpoint / rewind を備えており、通常はこのフックは不要です。圧縮前の状態を git 側にも残したい場合のみ、ウィザードのフック選択で有効化してください。過去に有効化した設定（保存済み config）はアップデートで上書きされません。なお native rewind が復元できるのはファイル編集ツール（Edit / Write / NotebookEdit）で行った変更だけで、Bash（`sed -i` や heredoc）で行った変更は追跡されません（公式ドキュメント「Checkpointing」の Limitations に記載）。

#### ネイティブファイルツールとは？

Claude Code 2.1.261 は、**auto / bypassPermissions モード**のセッションに「ファイルの読み書きは Read/Edit/Write ではなく cat / sed / heredoc など Bash で行え」という指示（未文書化の feature flag `CLAUDE_CODE_THRIFTY_SONIC`。Fable 5.1 では強制有効、Opus 5 はコホート配信）を注入します。この状態では、モデルが Read/Edit/Write をほぼ使わなくなるため、次の仕組みが**無音で動かなくなります**（実 CLI で再現確認済み・詳細は `tests/manual/bash-first-steer/README.md`）。

- `PostToolUse` `Edit|Write` の Prettier / Biome 自動フォーマット、`PreToolUse` `Write` の Doc ブロッカー、`PostToolUse` `Write` のドキュメントサイズガード
- `paths:` 付きの Rules とサブディレクトリの CLAUDE.md（Read したときに読み込まれる仕組みのため、cat では読み込まれない）
- native checkpoint / rewind による変更追跡、security-guidance プラグインの編集時パターン警告

このフックは `CLAUDE_CODE_THRIFTY_SONIC=0` を `settings.json` の `env` に入れて指示の注入を解除します。

```
auto モードのセッション開始
  ↓
env.CLAUDE_CODE_THRIFTY_SONIC="0" が設定されている
  ├── はい → Bash 優先の指示は注入されない → Read/Edit/Write が通常どおり選ばれ、フック・Rules が発火
  └── いいえ → 指示が注入される → cat/sed/heredoc で読み書き → フック・paths Rules・rewind は素通り
```

- **保証範囲**: 通常のツール選択が戻ることです（同一課題で修正前 3 セッション中 3 セッションが Bash のみ、修正後 3 セッション中 3 セッションが Read/Write を使用）。Bash の使用を禁止するものではなく、モデルが意図的に Bash で編集した場合や、利用者が「Bash で編集して」と指示した場合は、従来どおりフック・paths Rules・rewind の対象外です
- **auto / bypassPermissions 以外のモード**では、この指示は元々注入されません（バイナリ内の条件式は auto / bypassPermissions 以外で即座に空を返す。acceptEdits は実測でも未注入を確認、default / plan は条件式からの判断）。設定を入れても害はありません
- **無効化**: ウィザードのフック選択、`--hooks` から `native-tools` を外す、または `~/.claude-starter-kit.conf` の `ENABLE_NATIVE_FILE_TOOLS=false`。Claude Code 側でこのフラグが撤去された場合は、キットのフラグメントからキーを外すだけで、次回アップデート時の 3-way merge がこのキーを変更していない利用者の `settings.json` から除去します（値を自分で変更していた利用者は従来どおり自分の値が保持される。未知の env は Claude Code に無視されるため残っても無害）

> **Standard / Full プロファイルでデフォルト有効です。** 既存のインストールは `setup.sh --update` / 自動アップデートで有効になります（`~/.claude-starter-kit.conf` に明示的に `false` と書かれている場合は上書きしません）。

### 🧩 プラグイン（15個・マルチマーケットプレイス対応）

プラグインは **Claude Code の機能を拡張するアドオン** です。
Standard / Full プロファイルではおすすめのプラグインが自動でインストールされます。

| プラグイン | 説明 | プロファイル |
|---|---|---|
| **security-guidance** | セキュリティのベストプラクティスと脆弱性検出 | Standard / Full |
| **commit-commands** | Git コミット・PR ワークフローコマンド | Standard / Full |
| **pr-review-toolkit** | 専門エージェントによる包括的な PR レビュー | Full |
| **feature-dev** | アーキテクチャ重視の機能開発ガイド | Standard / Full |
| **code-review** | プルリクエストのコードレビュー | Standard / Full |
| **claude-md-management** | CLAUDE.md の監査・改善 | Full |
| **superpowers** | ブレスト、TDD、デバッグ等のスキルシステム | Full |
| **code-simplifier** | コード簡素化・リファクタリング支援 | Standard / Full |
| **document-skills** 🆕 | ドキュメント作成・編集スキル（DOCX, PDF, PPTX, XLSX） | Full |
| **example-skills** 🆕 | Anthropic 公式のクリエイティブ・技術・エンタープライズスキル集 | Full |
| **typescript-lsp** | TypeScript 言語サーバー連携 | Full |
| **gopls-lsp** | Go 言語サーバー連携 | Full |
| **pyright-lsp** | Python 言語サーバー連携 | Full |
| **rust-analyzer-lsp** | Rust 言語サーバー連携 | Full |
| **claude-security** 🆕 | マルチエージェントによる深掘り脆弱性スキャンとパッチ提案（`/claude-security` で手動起動） | Full |

#### セキュリティ機能の使い分け

このキットのセキュリティ関連は 4 層構成です。役割が違うので、どれか 1 つに絞る必要はありません。

| 層 | 実体 | 動き方 | プロファイル |
|---|---|---|---|
| 常時ガードレール | `rules/security.md` + `config/permissions.json`（全プロファイル）+ safety-net（Standard / Full） | 常時 | 全部（safety-net は Standard / Full） |
| 自動レビュー | **security-guidance** プラグイン | 自動（編集時・ターン終了時・コミット時）。編集時のパターン警告は編集ツール（Edit / Write / MultiEdit / NotebookEdit）経由の変更にだけ働き、Bash 経由の変更はターン終了時の git diff レビューとコミット時レビューで拾う | Standard / Full |
| 単発レビュー | Claude Code 組み込みの `/security-review` | 手動（現在のブランチの差分） | キット非管理 |
| 深掘りスキャン | **claude-security** プラグイン | 手動（`/claude-security`） | Full |

なお `agents/security-reviewer.md` と `skills/security-review/` は検出エンジンではなく、レビュー観点のチェックリストです。

> **claude-security を使う前に**
>
> - **手動起動のみ**です。常駐せず、勝手にスキャンする hook はありません（同梱 hook はバナー表示専用の 1 本だけ）。
> - **Claude Code `v2.1.154` 以上と有料プラン**が必要です。スキャンはエージェント編成に Dynamic workflows を使うためで、**Pro プランでは `/config` の「Dynamic workflows」行から手動で有効化**する必要があります（Dynamic workflows は有料プランで利用可）。キットは導入時に Claude CLI のバージョンやプランを確認しないため、Full プロファイルの導入自体が成功しても、要件を満たしていなければプラグインは動きません（`claude --version` で確認できます）。
> - **`python3` 3.9.6 以上**が PATH 上に `python3` という名前で必要です（`python3 --version` で確認。プラグインは Python 標準ライブラリしか使わないため追加インストールは不要）。キットの前提ツール確認は `python3` を対象にしていないため、不足していても導入時には検出されません（macOS 標準の `/usr/bin/python3` は 3.9.6 でちょうど下限を満たします。`3.9.0`〜`3.9.5` は要件未達です）。
> - **スキャン結果はスキャン対象リポジトリの直下**に `CLAUDE-SECURITY-<タイムスタンプ>/` として出力されます。`*` だけの `.gitignore` が同梱されるのでコミットには入りませんが、**キットの `uninstall.sh` の削除対象外**です（`~/.claude` の外にあるため）。不要になったら手動で削除してください。
> - **実行前にトークン消費の確認が入ります。** 確認に答えられない非対話セッションでは、依頼文自体に「時間とトークンを大量に消費してよい」という明示的な受諾が含まれていない限り、何も生成せず停止します（受諾があれば非対話でも開始されえます）。CI での利用はプラグインとして保証されておらず、推奨しません。
> - **「スキャン済み ＝ 安全」ではありません。** 候補は最大 400 件、検証パネルにかかるのは上位 45 件までという上限があり（切り捨てはレポートの Coverage 節に明記されます）、公式も結果が実行ごとに変わりうる（nondeterministic）と明記しています。SAST や依存関係スキャンの代替ではなく補完として使ってください。
> - 起動のたびに `claude --permission-mode auto` を勧める固定文言が表示されます。キットの `disableBypassPermissionsMode` は別モード（`bypassPermissions`）を止める設定なので auto mode の利用自体は妨げませんが、権限を緩めるかどうかはご自身で判断してください。
> - **信頼済みのリポジトリだけをスキャンしてください。** プラグインは現在の Claude Code セッションと権限の中で動作し、対象コードを別環境へ隔離しません。パッチ提案の検証では scratch clone 内で対象プロジェクトの build や test を実行する場合がありますが、scratch clone は作業ツリーを守るためのもので、ホストの資格情報・ネットワーク・外部副作用を隔離しません。未知・未審査のリポジトリは、資格情報や秘密を含まないコピーを用意し、Claude Code セッション全体を sandbox 内で実行してください。
> - キットの deny ルールの都合で、**ファイル名が `.env` / `secrets/` / `*secret*` / `*credential*` に一致するファイル**は Read が拒否されます。Bash 側の deny は `.env` 系（`Bash(* .env*)`）のみで、`secrets/` 等を参照する Bash コマンドは設定としては拒否されません（Claude Code 本体のコマンド解析で止まる場合はありますが保証はありません）。いずれもファイル名ベースのガードレールで、機密保持の境界ではありません。スキャン用コピーから資格情報を除去し、deny だけでモデルの文脈への流入を防げるとは考えないでください。
>
> **既存の Full 環境では同意後に追加されます。** 対話的な update（`/update-kit`、`setup.sh --update`、ワンライナー再実行）は `claude-security` を既定「いいえ」で個別に確認し、明示的に承諾した場合だけ導入します。auto-update や `--non-interactive` は導入せず、次のセッションに pending 通知を残します。不要なら `/update-kit` で「今後追加しない」を選べます。手動の `/plugin install claude-security@claude-plugins-official` も任意の代替です。導入後は `/reload-plugins`（または Claude Code の再起動）が必要です。

> **マルチマーケットプレイス**: プラグインは複数のマーケットプレイス（現在は `claude-plugins-official` と `anthropic-agent-skills`）から導入されます。
> 同名のプラグインが複数のマーケットプレイスに存在する場合は、ウィザードで `[マーケットプレイス名]` のサフィックスが表示され、
> 非対話モードでは `name@marketplace` 形式（例: `document-skills@anthropic-agent-skills`）で指定できます。
> 現在の既定プラグインに名前の衝突はありません。

### 🖥️ Ghostty ターミナル（macOS のみ）

**Ghostty** は、高速で美しいターミナルアプリです（macOS のみ対応）。
Full プロファイル、または `--ghostty=true` オプションで有効にすると：

- Ghostty アプリを自動インストール（Homebrew 経由）
- 日本語対応フォント（HackGen NF）を自動インストール
- Claude Code に最適化された設定ファイルを自動配置
  - Quick Terminal（ホットキーで即座にターミナルを開く）
  - Catppuccin Mocha テーマ
  - Shift+Enter でのマルチライン入力

> **注意**: 現在、Ghostty の自動インストールは macOS のみ対応しています。

### 🔤 プログラミングフォント（macOS / Windows）

Claude Code をターミナルで快適に使うための **プログラミング用フォント** を自動インストールします。
Standard / Full プロファイルでデフォルト有効です。`--fonts=true` オプションでも有効にできます。

| フォント | 特徴 |
|---|---|
| **IBM Plex Mono** | IBM 開発の等幅フォント。可読性が高くコーディングに最適 |
| **HackGen NF（HackGen35 Console NF）** | 日本語対応のプログラミングフォント + Nerd Fonts アイコン付き |

#### インストール方法（OS別）

| OS | 方法 |
|---|---|
| **macOS** | Homebrew cask で自動インストール。すべてのアプリですぐに使える |
| **Windows（WSL / MSYS）** | PowerShell 経由で Windows 側のユーザーフォントディレクトリに自動インストール |

#### Windows Terminal のフォント自動適用

Windows では、フォントのインストール後に **Windows Terminal の設定（`settings.json`）も自動で書き換え**、デフォルトのフォントを `HackGen35 Console NF` に設定します。変更前のバックアップは `settings.json.bak` として保存されるので安心です。

Windows Terminal がインストールされていない場合や、自動設定に失敗した場合は、以下の手順で手動設定できます：

1. Windows Terminal を開く
2. `Ctrl + ,`（設定）を開く
3. **プロファイル** → **既定値** → **外観** を選択
4. **フォント フェイス** を **`HackGen35 Console NF`**（または `IBM Plex Mono`）に変更
5. 保存して閉じる

> **ヒント**: HackGen35 Console NF は日本語の表示幅が半角 3：全角 5 の比率で、ターミナルでの日本語表示がきれいに揃います。Nerd Fonts 対応なのでアイコン表示にも対応しています。

---

## 🎉 セットアップ後にできること

> **重要: セットアップ完了後は、必ずターミナルを再起動してください。**
> セットアップ中に追加された PATH やシェル設定は、ターミナルを再起動しないと反映されません。
> 現在のターミナルを閉じて、新しいターミナルを開いてから `claude` を実行してください。

| OS | 手順 |
|---|---|
| **macOS** | ターミナルを閉じて再度開く → プロジェクトフォルダに移動 → `claude` と入力 |
| **Windows** | PowerShell を閉じる → Windows Terminal を開く → Ubuntu タブ → `claude` と入力（[使い方はこちら](#windows-での使い方)） |
| **Linux** | ターミナルを閉じて再度開く → プロジェクトフォルダに移動 → `claude` と入力 |

```bash
claude
```

> Claude Code が起動し、AI アシスタントと対話できるようになります。

### 使い方の例：社内のアカウント棚卸しを自動化

プログラミングの知識がなくても、Claude を使って業務ツールを作ることができます。
ここでは「社内アカウントの棚卸し自動化ツール」を作る流れを紹介します。

**ステップ 1: Claude の Web でプロンプトを作ってもらう**

[claude.ai](https://claude.ai/new) にアクセスして、以下のように相談します：

> 社内のアカウント棚卸しを自動化したいです。Claude Code に作成してもらうので、適切なプロンプトを作成してください。精度を高めるために必要だと思う質問があれば聞いてください。
> アカウントは SaaS や人事データベースを参考にします。退職や休職時にどのように処理すべきかは、社内規定を遵守します。
> 適切な実行頻度や接続する SaaS などは都度聞いてください。

Claude が要件をヒアリングし、Claude Code 向けの具体的なプロンプトを生成してくれます。

**ステップ 2: 生成されたプロンプトを Claude Code に貼り付ける**

ターミナルで `claude` を起動し、ステップ 1 で生成されたプロンプトをそのままコピー＆ペーストします。
Claude Code がコードの生成・テスト・実行までを自動で進めてくれます。

> **ポイント**: Claude の Web（設計・要件整理）と Claude Code（実装・実行）を組み合わせることで、
> プログラミング経験がなくても実用的なツールを作ることができます。

### 使い方の例：デプロイ環境の構築も Claude Code に相談

作ったプログラムを「実際に動かす環境」をどう作ればいいかわからない場合も、Claude Code に聞けば教えてくれます。
たとえば以下のようなプロンプトを投げてみてください：

**AWS Lambda にデプロイしたい場合：**

```
このプログラムを AWS Lambda にデプロイしたいです。
必要な設定ファイル、IAM ロール、デプロイ手順をすべて教えてください。
```

**Google Cloud Functions にデプロイしたい場合：**

```
このプログラムを Google Cloud Functions にデプロイしたいです。
必要な設定と手順を教えてください。
```

**どの環境がいいかわからない場合：**

```
このプログラムを本番環境で動かしたいです。
AWS Lambda、Google Cloud Functions、Vercel などの選択肢を比較して、
このプロジェクトに最適なデプロイ先を提案してください。
```

Claude Code はコードの作成だけでなく、**インフラ構築・デプロイ設定・CI/CD パイプラインの作成** まで手伝ってくれます。
「自分で調べて設定する」のではなく、「Claude Code に聞いて一緒に作る」のがおすすめです。

### 便利な使い方：スクリーンショットを Claude Code に送る

作ったプログラムの画面表示がおかしい、エラー画面が出たなど、**画面の状態を Claude Code に見せたい場面** があります。
Claude Code はスクリーンショット（画像）を受け取って内容を理解できるので、「ここがおかしい」と見せるだけで修正してくれます。

#### macOS の場合

| ステップ | 操作 | 説明 |
|----------|------|------|
| 1. スクリーンショットを撮る | `Cmd + Shift + Ctrl + 4` | 画面の一部を選択してクリップボードにコピー（ファイルには保存されません） |
| 2. Claude Code に貼り付ける | `Ctrl + V`（Cmd ではなく **Ctrl**） | Claude Code のプロンプト（入力欄）にカーソルがある状態で貼り付け |

> **重要**: 普段のコピー＆ペーストは `Cmd + V` ですが、Claude Code にスクリーンショットを送るときは **`Ctrl + V`** です。間違えやすいので注意してください。

**スクリーンショットのショートカット一覧：**

| ショートカット | 動作 |
|----------------|------|
| `Cmd + Shift + Ctrl + 4` | 選択範囲をクリップボードにコピー（おすすめ） |
| `Cmd + Shift + Ctrl + 3` | 画面全体をクリップボードにコピー |
| `Cmd + Shift + 4` | 選択範囲をファイルに保存（デスクトップ） |
| `Cmd + Shift + 3` | 画面全体をファイルに保存（デスクトップ） |

#### Windows（WSL）の場合

| ステップ | 操作 | 説明 |
|----------|------|------|
| 1. スクリーンショットを撮る | `Win + Shift + S` | Snipping Tool が起動し、範囲を選択するとクリップボードにコピーされる |
| 2. Claude Code に貼り付ける | `Ctrl + V` | Windows Terminal 上の Claude Code に貼り付け |

> **ヒント**: `Win + Shift + S` を押すと画面が暗くなり、マウスで範囲を選択できます。選択後、自動的にクリップボードにコピーされます。

#### ファイルをドラッグ＆ドロップで送る

スクリーンショットに限らず、**画像ファイルをターミナルにドラッグ＆ドロップ** しても Claude Code に送ることができます。
デスクトップに保存したスクリーンショットや、デザインの参考画像を送りたいときに便利です。

#### 使い方の例

スクリーンショットを貼り付けた後、以下のように指示を出します：

```
このスクリーンショットを見てください。ログイン画面のレイアウトが崩れています。修正してください。
```

```
このエラー画面のスクリーンショットです。原因を調べて修正してください。
```

### 便利な使い方：作業を中断・再開するときは `/init` で記憶させる

Claude Code での作業を途中で中断したいとき（休憩、退勤、別の作業に切り替えるなど）、**そのまま閉じると次回起動時に前回の文脈が失われてしまいます。**

`/init` コマンドを使うと、プロジェクトの状況や作業の文脈を `CLAUDE.md` ファイルに記録できます。次回 Claude Code を起動したときにこのファイルを自動で読み込むため、**続きからスムーズに作業を再開** できます。

#### 中断するときの手順

```
1. 区切りのいいところまで作業する
2. Claude Code に以下のように伝える：

   ここまでの作業内容と次にやるべきことを整理して、/init で CLAUDE.md に記録してください。

3. Claude Code が /init を実行し、CLAUDE.md にプロジェクトの状態を書き出す
4. Claude Code を終了する（Ctrl + C または /exit）
```

#### 再開するときの手順

```
1. ターミナルでプロジェクトフォルダに移動
2. claude と入力して起動
3. Claude Code が CLAUDE.md を自動で読み込む
4. 「前回の続きをお願いします」と伝えるだけでOK
```

#### `/init` で記録される内容の例

- プロジェクトの概要・使用技術
- ディレクトリ構成
- よく使うコマンド（ビルド、テスト、起動など）
- 現在の作業状況・次にやるべきこと

> **ポイント**: `/init` は何度でも実行できます。作業が進むたびに実行すれば、`CLAUDE.md` が最新の状態に更新されます。
> 特に大きな機能の実装中や、数日にわたる作業では、**区切りごとに `/init` で記録する習慣** をつけると、毎回スムーズに再開できます。

### 便利な使い方：`--resume` で前回のセッションにそのまま戻る

`/init` で CLAUDE.md に記録する方法とは別に、**前回の会話セッションそのものを丸ごと復元** する方法もあります。

```bash
claude --resume
# または短縮形
claude -r
```

これを実行すると、前回の Claude Code セッション（会話履歴・作業の流れ）がそのまま復元されます。
`/init` が「プロジェクトの状態をメモに書き残す」イメージなら、`--resume` は「閉じたノートをそのまま開き直す」イメージです。

#### どちらを使えばいい？

| 方法 | 向いている場面 |
|---|---|
| **`/init`** | 数日空く場合、別プロジェクトに切り替える場合、チームメンバーにも文脈を共有したい場合 |
| **`--resume`** | ちょっと休憩して戻る場合、さっきの続きをすぐやりたい場合 |

> **ヒント**: 両方を組み合わせるのが最強です。作業の区切りで `/init` を実行して CLAUDE.md に記録しつつ、すぐ戻るときは `claude --resume` でセッションごと復元する。これなら、どんな状況でも作業の続きにスムーズに戻れます。

---

## ⚙️ 非対話モード（自動セットアップ）

ウィザードの質問に答えず、コマンドだけでセットアップしたい場合に使います。
CI/CD（自動デプロイ）やチーム全員の環境を統一したい場合に便利です。

### ワンライナーで非対話インストール

```bash
# 方法 1: --non-interactive フラグ
curl -fsSL https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.sh | bash -s -- --non-interactive

# 方法 2: NONINTERACTIVE 環境変数（Homebrew と同じ規約）
NONINTERACTIVE=1 bash -c "$(curl -fsSL https://raw.githubusercontent.com/cloudnative-co/claude-code-starter-kit/main/install.sh)"
```

> Standard プロファイルのデフォルト設定で自動セットアップします。
> プラグイン（複数マーケットプレイス対応）もすべて自動でインストールされます。

### 基本的な使い方

```bash
./setup.sh --non-interactive --profile=standard --language=ja --editor=vscode
```

> Standard プロファイル、日本語、VS Code エディタで自動セットアップします。

### Ghostty も一緒にセットアップ（macOS のみ）

```bash
./setup.sh --non-interactive --ghostty=true
```

> Ghostty ターミナルのインストールと設定も含めてセットアップします（macOS のみ）。

### すべてのオプションを細かく指定

```bash
./setup.sh --non-interactive \
  --profile=standard \
  --language=ja \
  --editor=cursor \
  --new-init=true \
  --codex-plugin=false \
  --commit-attribution=false \
  --ghostty=true \
  --hooks=safety-net,auto-update,tmux,prettier,pr-log,pre-commit,agent-teams,native-tools \
  --plugins=security-guidance,commit-commands,pr-review-toolkit,document-skills@anthropic-agent-skills
```

> **プラグインの指定**: 同名のプラグインが複数のマーケットプレイスに存在する場合は `name@marketplace` 形式で指定します。
> 衝突しないプラグインは従来通り名前だけで指定できます（例: `security-guidance`）。`name@marketplace` 形式は衝突がなくても使えます。
>
> **補足**:
> - `--profile` は最終設定の 1 キーではなく、個別フラグの初期値セットを選ぶための指定です
> - `--new-init=true` は Claude Code の新しい対話型 `/init` を有効にします
> - `--commit-attribution=false` はコミットと PR の Claude Code 帰属表示を両方オフにします
> - 詳細な反映先は [ウィザード設定と反映先の対応表](docs/wizard-config-mapping.md) を参照してください
>
> **CLAUDE.md のカスタマイズ**:
> - `~/.claude/CLAUDE.md` は kit 管理セクション（`<!-- BEGIN STARTER-KIT-MANAGED -->` 〜 `<!-- END STARTER-KIT-MANAGED -->`）とユーザーセクション（`# ユーザー設定`）に分かれています
> - ユーザーセクションに自由にカスタム指示を追加できます。update 時も kit セクションのみ更新され、ユーザーセクションは保持されます
> - **おすすめ**: 個人の常時ロード指示は、CLAUDE.md のユーザーセクションよりも `~/.claude/rules/user-<名前>.md` として置くのがおすすめです。kit は `user-*` 名のファイルを配布しないことを保証している（CI で強制）ため、update のマージ対象から完全に外れ、ファイル単位で整理・バージョン管理できます。コンテキストコストはどちらも同じ（常時ロード）です
> - 既存の CLAUDE.md にマーカーがない場合、初回 update 時に対話的にマイグレーションが行われます
>
> **既存ユーザー向け**:
> - すでにこの starter kit を使っている場合は、`/update-kit` または `./setup.sh --update` を優先してください。設定の競合時は対話的に確認し、判定を記憶する `[RK]/[RU]` オプションもあります。`--reset-prefs` で記憶をクリアできます。
> - **starter kit 未使用だが `~/.claude/settings.json` がある場合**: 初回実行時に settings.json をマージ（上書きではなく）し、他のファイルはディレクトリ単位で確認します。
> - `--non-interactive` は CI/自動デプロイ向けです。既存ユーザーには対話モードを推奨します。
> - update 実行前には `~/.claude.backup.<タイムスタンプ>` に自動バックアップが作成されます。
> - `setup.sh --update` / `/update-kit` では `Step N/M` の進捗表示が出ます。`settings.json` のマージのような長い処理でも途中経過が分かるようになっています。
> - **新しく追加されたプラグインの取り込み**: キットに後から追加されたプラグインのうち、お使いのプロファイルで既定のものは、対話的なアップデート時に 1 件ずつ確認します（既定は「いいえ」で、承諾したものだけ導入されます）。過去に自分で外したプラグインが勝手に戻ることはありません。自動更新（auto-update）や `--non-interactive` では**何も導入せず**、次のセッション開始時に「新しいプラグインが利用可能です」と通知するだけです。辞退した内容は記録され、同じ確認は繰り返されません。
>
> **ドライラン（事前プレビュー）**:
> - `/update-kit-dry-run` または `bash setup.sh --update --dry-run` で、update が何をするか事前に確認できます。ファイルの作成・変更・削除・スキップの一覧、settings.json の diff、外部操作（plugins 等）を `[WOULD RUN]` として表示します。
> - 対話モードでの install / update 時、既存の設定とバッティングする可能性がある場合は「ドライランしますか？」と自動的に確認されます。既存設定がない新規インストールでは確認されません。
> - ドライラン中は `Preview Mode` として表示されるため、本番 update と見分けやすくなっています。
> - `--non-interactive --dry-run` では前提ツールの導入もせず終了します。

### 保存済み設定を使う

```bash
./setup.sh --non-interactive --config=./my-config.conf
```

> 以前のセットアップで保存された設定ファイルをそのまま再利用します。

---

## 📦 MDM 一括配布（macOS）

Jamf / Intune / Workspace ONE / Ivanti などの MDM 経由で、macOS 13.5 以上の社内端末へ Claude Code CLI とこのキットを利用者への質問なしで配布できます。Xcode Command Line Tools は MDM の pkg 機能で先に配布する baseline が既定です。production remediation は root、`KIT_MDM_GIT_REF` の小文字40桁 commit SHA、`KIT_MDM_EXPECTED_POLICY_SHA256` の小文字64桁 policy SHA-256 が必須で、同じリリースの `mdm/install-mdm.sh` + `mdm/render-expected.py` を trust bundle として配布します。MDM 層は本体の `setup.sh` を再利用し、同じ SHA の冪等な再実行でも改変・欠落を期待状態へ修復します。trusted static renderer が present / absent、必須 runtime components、desired policy を生成し、root が postcondition を確認した場合だけ policy SHA-256、UID / GeneratedUID、runtime component manifest の path/hash を含む schema v3 receipt を発行します。

`settings.json` は全体を MDM 管理し、`CLAUDE.md` の user section と別のユーザーファイルは保持します。MDM では auto-update、web updater、通常 plugin、Codex Plugin を常に無効化し、Ghostty / fonts だけを明示 opt-in にできます。global remediation lock、UID / GeneratedUID に束縛した root history、最新1世代の専用バックアップで再実行を保護します。Apple 署名済み CLT Python は、root 実行経路では全期間 root-owned mode `0700`、明示的な non-root dry-run だけは非権威・receipt 不変の current-user-owned mode `0700` ephemeral workspace へコピーし、署名・metadata・self-test・full seal を照合して使います。対象ユーザーへ降格する3つの user-owned 操作は private copy を実行せず、検証済み fixed source を使い、production では後段の root-private postcondition で再検証します。こちらでは署名せず Developer ID 証明書・秘密鍵も使いません。production の検知は root-only で、expected commit と expected policy SHA-256 の両方を要求します。製品側 watchdog は30〜60分が初期目安ですが完了保証ではありません。詳細と実 MDM 製品からの root end-to-end 未検証事項は [`docs/mdm/README.md`](docs/mdm/README.md) を参照してください。**MDM 実装は macOS 13.5 以上のみで、Windows MDM は対象外**です。

---

## 🔧 カスタマイズ

セットアップ後、自分好みに設定を追加・変更できます。

| やりたいこと | 方法 |
|---|---|
| エージェントを追加 | `~/.claude/agents/` に `.md` ファイルを作成 |
| ルールを追加 | `~/.claude/rules/` に `.md` ファイルを作成（個人設定は `user-*.md` 推奨 — kit が配布しない予約名で update と衝突しない） |
| コマンドを追加 | `~/.claude/commands/` に `.md` ファイルを作成 |
| スキルを追加 | `~/.claude/skills/{name}/` に `SKILL.md` + 必要に応じて `references/`, `scripts/`, `assets/` を作成 |
| フックを変更 | `~/.claude/settings.json` の hooks セクションを編集 |

スキルを追加するときの frontmatter は、まず次の最小セットを推奨します。

- `name`: スキル名。通常はディレクトリ名と揃える
- `description`: 一行要約
- `when_to_use`: `Use when...` で始める自動発見用の起動条件

必要なときだけ追加する項目:

- `argument-hint`: 引数付き skill の補完ヒント。固定引数がない skill には付けない
- `user-invocable: false`: `/skill-name` に出したくない背景知識・hook 連携用 skill だけに使う

> **設定のやり直し**: 既存の starter kit 環境を更新するときは、`/update-kit` または `./setup.sh --update` が安全です。競合があれば対話的に確認し、判定を記憶できます。
> starter kit を初めて使う場合でも、既存の `settings.json` があればマージされ、他のファイルもディレクトリ単位で上書き/新規のみ/スキップを選べます。

---

## 🧹 アンインストール

ワンライナーでインストールした場合、リポジトリは `~/.claude-starter-kit/` に保存されています。

**Mac / Linux：**

```bash
~/.claude-starter-kit/uninstall.sh
```

**Windows（WSL）：**

PowerShell またはターミナルで以下を実行してください：

```bash
wsl -d Ubuntu -- bash -lc '~/.claude-starter-kit/uninstall.sh'
```

**手動で `git clone` した場合** は、clone したディレクトリ内で実行してください。

```bash
cd claude-code-starter-kit
./uninstall.sh
```

> このキットが追加したファイルだけを安全に削除します。
> 自分で手動追加したファイルはそのまま残ります。
> 自動削除対象は `~/.claude/.starter-kit-manifest.json` で管理されています。

キットが導入したもののうち、キットより長く使う可能性があるものは自動削除せず個別に確認します（既定はすべて「残す」）。対象は Claude Code CLI、Codex プラグイン、`cc-safety-net`、そしてキットによる検証済みの導入履歴が記録された `security-guidance` が `~/.claude/security/` に作るローカルデータです。fresh / update の別や旧 manifest の選択内容にかかわらず、セットアップの導入前一覧にすでに存在したプラグインはこの履歴に採用せず、そのローカルデータには削除を提示しません。ローカルデータの削除を選んでも、Python 仮想環境・セッション状態・ログ等の既知の plugin-owned leaf だけを削除し、同じディレクトリにある未知のファイルやディレクトリは保持します。環境変数で別の場所へ移したデータは対象外です。

Claude Code CLI の削除を選ぶと、CLI 本体だけを公式のアンインストール手順どおりに削除します。ネイティブ版は `~/.local/bin/claude` と `~/.local/share/claude`（ダウンロード済みの各バージョン）を削除し、npm 版と Homebrew cask（`claude-code` / `claude-code@latest`）はそれぞれのアンインストールコマンドを実行します。CLI の削除では、設定とセッション履歴（`~/.claude`、`~/.claude.json`）には触れません。ネイティブ版として削除するのは、既定の配置だと確認できた場合だけです。カスタムランチャー、symlink になっている `~/.local/bin` やデータディレクトリ、`XDG_DATA_HOME` で移した配置は、このスクリプトからは削除しません。その場合も npm 版か Homebrew cask が見つかればそのアンインストールコマンドを実行し、見つからなければ手動の手順を表示します。

---

## ❓ FAQ

### Q. Claude Code を使うにはお金がかかりますか？

はい。**Claude Code の利用には Anthropic の有料プラン（Pro $20/月〜）が必要です。** 無料プランでは利用できません。
詳しくは本ページの「[前提条件：Claude アカウント（有料）](#️-前提条件claude-アカウント有料)」をご確認ください。

### Q. 会社の Claude アカウントで使えますか？

はい。会社が **Claude for Teams** または **Claude for Enterprise** を契約している場合、管理者にメンバー追加を依頼してください。
管理者は [claude.ai](https://claude.ai) の管理画面からチームメンバーを招待できます。
AWS Bedrock や Google Vertex AI 経由の場合は情報システム部門にご相談ください。

### Q. `claude` コマンド実行後の認証で OAuth と API キーどちらを選べばいいですか？

**ほとんどの方は「Claude.ai アカウント（OAuth）」を選んでください。** ブラウザでログインするだけで完了します。
API キー方式はトークン単位の従量課金で、API 開発者向けの選択肢です。
詳しくは「[初回ログイン（認証方式の選択）](#初回ログイン認証方式の選択)」をご確認ください。

### Q. Git やターミナルが初めてでも大丈夫ですか？

はい、大丈夫です。ウィザードが質問形式でガイドしてくれるので、番号を選ぶだけで進められます。
Git が入っていない場合も、セットアップスクリプトが自動でインストールを試みます。

### Q. 途中で設定をやり直せますか？

はい。`./setup.sh` をもう一度実行すると再設定できます。
前回の選択を覚えているので、変えたい部分だけ変更すれば OK です。

### Q. 何かおかしくなったら元に戻せますか？

はい。`./uninstall.sh` でこのキットが追加したものだけを削除できます。
また、セットアップ時に既存の設定は自動でバックアップされます。

### Q. チーム全員で同じ設定にできますか？

はい。非対話モード（`--non-interactive`）と設定ファイル（`--config=`）を使えば、
全員が同じコマンド 1 つで同じ環境を構築できます。

### Q. Codex Plugin って何ですか？必要ですか？

Codex Plugin は **OpenAI の Codex（AI コーディングツール）を Claude Code のサブエージェントとして連携する仕組み** です。
有効にすると、Claude Code が複雑なタスクを Codex に委譲して並列で作業できるようになります。

**利用するには以下のいずれかが必要です：**
- **ChatGPT の対象プラン**で Codex CLI にログインする
- **OpenAI API キー**で Codex CLI にログインする

**わからない場合や契約していない場合は「いいえ」を選んで問題ありません。** Claude Code 単体でも十分に強力です。後から追加することもできます。

#### Codex Plugin を後から有効にする方法

1. Codex CLI をインストール：
   ```bash
   brew install codex
   ```
   代替:
   ```bash
   npm install -g @openai/codex
   ```
2. Codex にログイン：
   ChatGPT ログインを使う場合:
   ```bash
   codex login
   ```
   ブラウザが使いづらい環境では:
   ```bash
   codex login --device-auth
   ```
3. OpenAI API キーで使う場合のみ、API キーを追加してログイン：
   ```bash
   echo 'export OPENAI_API_KEY="sk-your-key-here"' >> ~/.bashrc
   source ~/.bashrc
   printenv OPENAI_API_KEY | codex login --with-api-key
   ```
4. Claude Code に plugin を追加：
   ```bash
   claude plugin marketplace add openai/codex-plugin-cc
   claude plugin install codex --scope user
   ```

---

## 🛠️ トラブルシューティング

### 「command not found」と表示される

ツールがインストールされていない可能性があります。

```bash
# Node.js が入っているか確認するコマンド
node --version

# Git が入っているか確認するコマンド
git --version
```

表示されない場合は、セットアップスクリプトが自動インストールを試みますが、
うまくいかない場合は以下から手動でインストールしてください：
- Node.js: https://nodejs.org/
- Git: https://git-scm.com/

### ウィザードが途中で止まる

- インターネット接続を確認してください
- ターミナルを閉じてもう一度 `./setup.sh` を実行してみてください
- `bash -x ./setup.sh` で実行すると、どこで止まっているか詳しく表示されます

### WSL で「permission denied」と表示される

管理者権限が必要な場合があります：

```bash
# コマンドの前に sudo を付けて実行してみてください
sudo ./setup.sh
```

### セットアップ後に `claude` コマンドが見つからない

ターミナルを一度閉じて、新しいターミナルを開いてください。
パスの設定が反映されるには、ターミナルの再起動が必要です。

---

## 📁 ディレクトリ構成

```
claude-code-starter-kit/
├── install.sh              # ワンライナーインストール用スクリプト
├── install.ps1             # Windows PowerShell インストール用
├── setup.sh                # メインセットアップ（ウィザード + デプロイ）
├── uninstall.sh            # アンインストール用スクリプト
├── lib/                    # 共有シェルライブラリ（detect, deploy, update, merge ほか）
├── mdm/                    # macOS MDM installer / renderer / detector
├── wizard/                 # 対話型ウィザード
│   ├── wizard.sh           # ウィザードの入口・設定復元
│   ├── registry.sh         # hook / plugin レジストリと CLI 解析
│   ├── steps.sh            # 表示ヘルパーと対話ステップ
│   └── defaults.conf       # デフォルト設定値
├── config/                 # 設定テンプレート
├── profiles/               # プロファイル定義
│   ├── minimal.conf        # Minimal プロファイル
│   ├── standard.conf       # Standard プロファイル
│   └── full.conf           # Full プロファイル
├── features/               # オプション機能
│   ├── ghostty/            # Ghostty ターミナル設定（macOS のみ）
│   └── .../                # 各種フック定義
├── i18n/                   # 多言語対応
│   ├── en/                 # 英語
│   └── ja/                 # 日本語
├── agents/                 # AI エージェント定義（9種）
├── rules/                  # コーディングルール（8種）
├── commands/               # スラッシュコマンド（22個）
└── skills/                 # スキルモジュール（13個）
```

---

## 🛠 開発者向け

シェルスクリプトの静的解析には [ShellCheck](https://www.shellcheck.net/) を使用しています。PR 作成時に GitHub Actions で自動実行されます。ローカルで実行する場合:

```bash
git ls-files -z '*.sh' | xargs -0 -n 1 shellcheck -S warning
```

---

## 📋 更新履歴

詳細な更新履歴は [CHANGELOG.md](CHANGELOG.md) をご覧ください。

---

## 🙏 謝辞

- ステータスラインの Braille Dots パターンは [逆瀬川さんの記事](https://nyosegawa.com/posts/claude-code-statusline-rate-limits/) を参考にしました

## 📄 ライセンス

MIT ライセンスです。詳しくは [LICENSE](LICENSE) をご確認ください。
