---
title: "Marp と Claude Code で AWS 構成図入りのスライド作成を自動化してみた"
emoji: "🤖"
type: "tech" # tech: 技術記事 / idea: アイデア
topics: ["devcontainer", "Marp", "ClaudeCode", "AWS", "構成図"]
published: false
---

## はじめに

登壇のスライドを Markdown で書いて Git で管理していると、登壇が決まるたびに同じ手作業が発生します。README に登壇予定を追記し、テンプレートをコピーしてファイルをリネームし、タイトルとイベント名を置換してから、ようやく中身を書き始めます。AWS の構成図が必要な場合は、さらに作図ツールで図を描く手間がかかります。

本記事では、Claude Code のスキルを使って、スライドのひな型作成から AWS 構成図の作成までを自動化します。話す内容の取捨選択や、仕上がりの見た目の確認は人が行いますが、毎回同じになる作業は Claude Code に任せられます。

## 構成図入りスライドのサンプル

以下は、本手法で作成したスライドのサンプルです。この例では、CDK のコードから AWS 構成図を作成し、Marp のスライドに貼っています。

![CDK のコードから作成した AWS 構成図を貼った Marp のスライド](/images/mccad/image-1.png)

## 本手法のメリット

この手法には以下のメリットがあります。

- 手作業の手順を何度でも再利用できる

  毎回同じ手順で行っていた作業を、スキル（作業手順をまとめた説明書）として残します。一度スキルにすれば、次の登壇からは依頼するだけで同じ作業を繰り返せます。

- クローンした人全員が使える

  スキルはリポジトリの `.claude/skills/` に置くだけで使えます。リポジトリをクローンした人は、追加の設定なしに同じスキルを使えます。

- 環境ごと再現できる

  開発コンテナ（Dev Container）で、Claude Code 本体、プラグイン、スライドの書き出しに使うツールまで自動で入れます。PC を変えても、コンテナを起動するだけで同じ環境を用意できます。

- 使うたびにスキルが育つ

  使って見つけた直す点を、スキルに書き戻します。同じ指摘を繰り返す必要がなくなり、使うほどスキルの精度が上がります。

## 開発コンテナで環境を用意する

このセクションでは、本手法で使うツールの概要と、開発コンテナで環境を用意する手順を説明します。

### Marp とは

[Marp](https://marp.app/) は、Markdown からスライドを作るツールです。スライドがテキストなので、Git で差分を管理でき、Claude Code が直接読み書きできます。筆者は登壇ごとにディレクトリを作り、スライドを GitHub で管理しています。

```plain
slide-deck/
├── README.md                  # 登壇実績・登壇予定の一覧
├── 20260619-jawsug-gunma/
│   ├── alb-target-test.md     # スライド本体
│   └── images/
└── 20260623-jawsug-tokyo/
```

### Claude Code とは

Claude Code は、ターミナルで動く AI エージェントです。ファイルの読み書きやコマンドの実行まで、自分で行います。

Claude Code には、スキルとプラグインという仕組みがあります。スキルは、作業手順をまとめた説明書（`SKILL.md`）と、必要なスクリプトなどをまとめたものです。依頼に合うスキルを、Claude Code が自分で読み込んで使います。プラグインは、スキルなどを配布できる形にまとめたものです。

https://code.claude.com/docs/ja/skills

本記事では、自作のスキル new-slide と aws-diagram、公式のプラグイン skill-creator を使います。

### 開発コンテナを設定する

開発コンテナの設定（`.devcontainer/`）で、以下を自動で入れるようにします。

1. コンテナの起動時に、Claude Code 本体とプラグインを入れる

    ```bash
    # .devcontainer/post-start.sh（抜粋）
    curl -fsSL https://claude.ai/install.sh | bash

    claude plugin marketplace add anthropics/claude-plugins-official
    claude plugin install skill-creator@claude-plugins-official --scope project
    ```

2. コンテナの作成時に、Marp CLI と、書き出しに使う Chrome、日本語のフォントを入れる

    ```bash
    # .devcontainer/post-create.sh（抜粋）
    sudo apt-get install -y --no-install-recommends nodejs npm fonts-noto-cjk
    sudo apt-get install -y ./google-chrome-stable_current_amd64.deb
    sudo npm install -g @marp-team/marp-cli
    ```

    日本語のフォントがないと、書き出したスライドの日本語が文字化けします。

3. VS Code の拡張機能 Marp for VS Code を入れる

    ```json
    // .devcontainer/devcontainer.json（抜粋）
    "customizations": {
      "vscode": {
        "extensions": ["marp-team.marp-vscode"]
      }
    }
    ```

これで、リポジトリをクローンしてコンテナを起動するだけで、スライドのプレビューと書き出し、スキルの利用ができるようになります。

## new-slide スキルでスライドのひな型を作る

このセクションでは、skill-creator でスキルを作る方法と、new-slide スキルでスライドのひな型を作る手順を説明します。

### skill-creator でスキルを作る

skill-creator は、スキルを作るための公式プラグインです。やりたいことを伝えると、質問しながら `SKILL.md` を書き、必要ならスクリプトも作って、試しに動かしながら直してくれます。

https://github.com/anthropics/claude-plugins-official/tree/main/plugins/skill-creator

new-slide スキルを作るときは、以下の要件を伝えました（抜粋）。

```plain
・README の登壇予定に追加する
・テンプレートをコピーして、ディレクトリと slide.md をリネーム
・[title] と [event] を置換する
・利用者への質問は、できる限り選択肢から選ぶ形にする
```

できあがったスキルの構成です。

```plain
.claude/skills/new-slide/
├── SKILL.md              # 手順書
├── assets/slide.md       # テンプレート
└── scripts/
    ├── connpass-info.sh  # イベント名と開催日を取得
    └── scaffold.sh       # コピー・置換・README 追記
```

コピーや置換、README への追記は、シェルスクリプトで行います。毎回同じ結果がほしい処理は AI に任せず、スクリプトにしておくことで、結果が安定します。一方、スライドの構成や文章は Claude Code が考えます。

### スライドのひな型を作る

1. Claude Code に、connpass のイベントの URL を渡して「スライドを作りたい」と依頼する

    new-slide スキルが読み込まれ、イベント名と開催日を connpass から取得します。

2. 質問に選択肢で答える

    作業の範囲（「ひな型まで」「構成案まで」「本文ドラフトまで」）、発表枠、ディレクトリ名、タイトルなどを、選択肢から選びます。入力が必要な項目も、候補とテキスト入力の組み合わせで答えられます。

    ![new-slide スキルが作業の範囲を選択肢で尋ねている画面](/images/mccad/image-2.png)

3. 作業ブランチで、ひな型から本文ドラフトまで作られる

    スクリプトが README への追記とひな型の作成を行い、選んだ範囲に応じて Claude Code が構成案や本文を書きます。区切りごとにコミットされるので、途中の差分を追えます。

## aws-diagram スキルで構成図を作る

このセクションでは、aws-diagram スキルの概要と、CDK のコードから AWS 構成図を作る手順を説明します。

### aws-diagram スキルとは

aws-diagram は、AWS 公式のアイコンを使った構成図を SVG で作るスキルです。これも skill-creator で作りました。以下を入力にできます。

- IaC のコード（CDK、CloudFormation）
- Markdown やテキストの設計ドキュメント
- 会話での説明（例えば、「ALB の後ろに EC2 が 2 台」）
- テキストの図（コードブロックに書いた矢印の図など）

アイコンはスキルに同梱せず、作図するときに AWS の公式サイトの Icon package から取り出して使います。AWS が認めているのはアイコンを使った構成図の作成で、アイコンのファイルそのものの再配布ではないためです。取り出したアイコンは SVG の中に埋め込むので、できた構成図は SVG 1 つでどこでも表示できます。

https://aws.amazon.com/architecture/icons/

### CDK のコードから構成図を作る

以下の CDK のコードを例にします。VPC に 2 つの AZ があり、それぞれにパブリックサブネットとプライベートサブネットがあります。

```ts
// lib/cdk-ec2-stack.ts（抜粋）
const vpc = new ec2.Vpc(this, 'Vpc', {
  ipAddresses: ec2.IpAddresses.cidr('172.16.0.0/16'),
  maxAzs: 2,
  subnetConfiguration: [
    { cidrMask: 24, name: 'Public', subnetType: ec2.SubnetType.PUBLIC },
    { cidrMask: 24, name: 'Private', subnetType: ec2.SubnetType.PRIVATE_ISOLATED },
  ],
});
```

1. Claude Code に、CDK のコードから構成図を作るように依頼する

    スキルがコードを読み、図に載せるリソース、入れ子（AWS Cloud、リージョン、VPC、AZ、サブネット）、通信の流れを書き出します。セキュリティグループのインバウンドルールは、通信の矢印として描きます。コードに書かれていない要素は、推測で足しません。

2. 入力にない情報を選択肢で答える

    リージョンと AZ の名前、図の比率、出力の形式（SVG、PNG）、矢印の向きが決まらない通信経路を、選択肢で尋ねられます。リージョンと AZ は、リージョンを決めてから AZ を選ぶ順に、1 つずつ尋ねられます。

3. 配置の下書きを確かめる

    アイコンを使わず、枠と箱と矢印だけで描いた下書きが作られます。何をどこに置くかと、矢印の向きだけを確かめます。配置を先に決めておくことで、清書のあとに配置を直す手戻りを防げます。

    ![枠とノード名の箱と矢印だけで描いた構成図の下書き](/images/mccad/image-3.png)

4. 清書された構成図を確かめる

    下書きの箱が公式のアイコンに置き換わり、アイコンを埋め込んだ SVG ができます。PNG を選んだ場合は、SVG から PNG に変換されます。

    ![AWS 公式アイコンで描いた、2 つの AZ を持つ VPC の構成図](/images/mccad/image-4.png)

できた SVG は、Marp のスライドに `![w:900](./images/cdk-ec2.svg)` のように画像として貼れます。

## 使って見つけた直す点をスキルに戻す

スキルは一度作って終わりではなく、使って見つけた直す点を書き戻すことで育ちます。

このスライドを作る過程では、以下のような指摘をスキルに反映しました。

- はみ出したページは、トピックの区切りでページを分ける
- 扉ページのタイトルは、意味の切れ目で改行する
- 箇条書きを補うコードブロックは、その項目の下にインデントする
- 続くページの見出しは「トピック: 小見出し (n/m)」の形にそろえる

指摘をスキルに反映する手順は以下のとおりです。

1. Claude Code に、スライドの全ページを PNG に書き出して見た目を確かめさせる

    ```bash
    marp --allow-local-files <スライド>.md --images png -o <作業用ディレクトリ>/slide.png
    ```

    Marp は、はみ出した部分を表示せずに切り捨てるため、書き出すまで気づけません。Claude Code は書き出した画像を見て、はみ出しや折り返しを確かめられます。

2. 指摘した点を直してもらう

3. ほかのスライドでも使える直し方を、`SKILL.md` に書き足してもらう

    次にスライドを作るときから、同じ指摘をしなくても済むようになります。

aws-diagram スキルは、claude.ai にも zip でアップロードして使っています[^1]。claude.ai で使って気づいたことを Markdown にまとめて持ち帰り、Claude Code で `SKILL.md` を直して版を上げる、という往復でスキルを育てました。例えば、リージョンや AZ の名前が入力にないときに推測で埋めず、選択肢で尋ねる動きは、この往復の中で足したものです。

[^1]: claude.ai のコード実行環境は接続先が制限されているため、アイコンを自動でダウンロードできません。この場合は、AWS の公式サイトから Icon package の zip をダウンロードし、会話に添付します。

## まとめ

本記事では、Marp と Claude Code のスキルを利用して、AWS 構成図入りのスライド作成を自動化する手法を解説しました。

毎回同じ手作業をスキルとスクリプトに任せ、使って見つけた直す点をスキルに書き戻すことで、登壇の準備にかかる手間を継続的に減らせます。

スキルを含むリポジトリは、以下で公開しています。

https://github.com/JHashimoto0518/slide-deck
