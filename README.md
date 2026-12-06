# タスクボード

[![CI](https://github.com/mako-19960920/TaskManagement/actions/workflows/ci.yml/badge.svg)](https://github.com/mako-19960920/TaskManagement/actions/workflows/ci.yml)

Trello のように、タスクをカードにして「やること」「進行中」「完了」の3列で管理する Web アプリです。カードは追加・削除・ドラッグで動かせ、並びはデータベースに保存されるので、ページを開き直しても残ります。

## 目次

- [できること](#できること)
- [技術スタック](#技術スタック)
- [しくみ](#しくみ)
- [はじめかた](#はじめかた)
- [テスト・Lint・型チェック・ビルド](#テストlint型チェックビルド)
- [API](#api)
- [AWS で動かす](#aws-で動かす)
- [フォルダ構成](#フォルダ構成)
- [ドキュメント](#ドキュメント)
- [困ったとき](#困ったとき)
- [開発の進め方](#開発の進め方)

## できること

ボードは1枚で、ログインはありません。このサーバーを開くブラウザは、みな同じボードを見ます。

| 列 | 意味 |
| --- | --- |
| **やること** | まだ手を付けていないタスク |
| **進行中** | 今やっているタスク |
| **完了** | 終わったタスク |

### カードの操作

- 「やること」にカードを追加する。期限の日付も入れられる（空でもよい）
- カードの日付をあとから変える
- カードを削除する（「削除していいですか？」と確認してから消す）
- カードを押すと「タスク詳細」の画面が開く。ステータスの切り替え、説明・優先度・期限・作成日・更新日の確認、編集（タイトル・説明・優先度・期限）、削除ができる
- カードを非表示にする。非表示にしたカードは、ボードの下の「非表示のタスク」欄に集まり、「表示に戻す」で元の位置に戻る
- 「進行中へ」「完了へ」などのボタンで、別の列の末尾へ移す
- カードをドラッグして、別の列や同じ列の好きな位置へ移す（マウス、タッチ、キーボードで動く。ドラッグ中は入る場所が見える）
- 操作するたびに自動で保存され、ページを開き直しても最後の並びが残る

### 検索

- 画面上部の検索フォームで、キーワード・状態・優先度・期限の範囲からタスクを探す。結果は3列のボードに出る
- 非表示のタスクも検索結果に出る（「非表示」の印が付く）
- 検索中も、ボタンやドラッグで列を移したり、非表示にしたり、削除したりできる。結果は保存され、検索結果にもすぐ反映される
- 追加と日付の変更は、検索を解除してから行う
- 「解除」で、いつものボードに戻る

## 技術スタック

| 層 | 役割 | 技術 | バージョン |
| --- | --- | --- | --- |
| フロントエンド | 言語 | TypeScript | 7.0.2 |
| フロントエンド | UI ライブラリ | React | 19.3.1 |
| フロントエンド | ビルドツール・開発サーバー | Vite | 8.3.8 |
| フロントエンド | 実行環境 | Node.js | 24.20.0 |
| フロントエンド | パッケージ管理 | npm | 11.19.0 |
| バックエンド | 言語 | Java | 21 |
| バックエンド | フレームワーク | Spring Boot | 4.1.2 |
| バックエンド | ビルドツール | Gradle | 8.14.3 |
| データベース | DBMS | PostgreSQL（Docker） | 17.11 |
| 開発環境 | コンテナ | Docker | 29.9.2 |

カードのドラッグには [dnd-kit](https://dndkit.com/)（`@dnd-kit/core`、`@dnd-kit/sortable`）を使っています。使っている部品と理由は [docs/tech-stack.md](docs/tech-stack.md) の「ドラッグ」にあります。

ライブラリごとの細かいバージョン（Hibernate、Jackson、JUnit など）は [docs/tech-stack.md](docs/tech-stack.md) にまとめています。

## しくみ

```mermaid
flowchart LR
  browser["ブラウザ<br>http://localhost:5173"]
  vite["画面<br>Vite + React<br>ポート 5173"]
  api["API<br>Spring Boot<br>ポート 8080"]
  db[("データベース<br>PostgreSQL（Docker）<br>ポート 5433")]

  browser --> vite
  vite -- "/api を転送" --> api
  api --> db
```

1. ブラウザは画面（5173）を開く
2. 画面が `/api/...` を呼ぶと、Vite がそれを API（8080）へ転送する（`frontend/vite.config.ts` の proxy）
3. API はデータベース（5433）を読み書きして、JSON で返す

ページを開いたときは `GET /api/tasks` で全カードを読みます。操作するたびに、そのタスク1件だけを保存します（追加は `POST`、移動・日付・非表示・編集は `PUT /api/tasks/{id}/…`、削除は `DELETE`）。ほかのタスクは送らないので、2つのタブで同時に使っても、ほかのタブで追加したカードは消えません。書き込みは1つずつ順番に送り、保存に失敗したときは最新の内容を読み直します。

## はじめかた

### 必要なもの

| ツール | 用途 |
| --- | --- |
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) | PostgreSQL を動かす |
| Java 21（JDK） | バックエンドを動かす |
| [Node.js](https://nodejs.org/)（npm 付き） | フロントエンドを動かす |

Gradle は `gradlew.bat`（Gradle Wrapper）が自動で用意するので、別に入れる必要はありません。

### 1. 最初の1回だけ：フロントエンドの部品を入れる

```
cd frontend
npm install
```

### 2. まとめて起動する（おすすめ）

`TaskManagement` フォルダで次を実行すると、DB・API・画面を順に起動します。

```
powershell -ExecutionPolicy Bypass -File scripts\start-servers.ps1
```

- 使うポートは下の表で決まっています。ポートが使用中なら、そのプロセスを止めてから同じポートで起動します
- 起動のログは `logs/` に日時付きで残ります

起動できたら、ブラウザで http://localhost:5173 を開きます。

### ポート（変えないこと）

| 役割 | ポート | 個別に起動するとき |
| --- | --- | --- |
| DB（PostgreSQL / Docker） | 5433 | `docker compose up -d` |
| API（Spring Boot） | 8080 | `cd backend` → `gradlew.bat bootRun` |
| 画面（Vite + React） | 5173 | `cd frontend` → `npm run dev` |

ポートを変えると、アプリが動かなくなります。

- 画面の `/api` は 8080 へ転送する設定になっている（`frontend/vite.config.ts`）
- API は 5173 からのアクセスだけを許可している（CORS、`backend/src/main/java/com/taskmanagement/config/WebConfig.java`）
- Vite は `strictPort: true` なので、5173 が使用中だと別のポートにずれず、エラーで止まる

### データベースの接続情報

| 項目 | 値 |
| --- | --- |
| ホスト / ポート | `localhost:5433` |
| データベース名 | `taskboard` |
| ユーザー | `taskboard` |
| パスワード | `taskboard` |

**開発環境専用の値です。** 本番環境では、推測されにくいパスワードを使い、設定ファイルに直接書かずに環境変数で渡してください。API は、環境変数 `DB_URL`・`DB_USERNAME`・`DB_PASSWORD` があればそれを使い、無ければ上の値を使います。設定は `docker-compose.yml` と `backend/src/main/resources/application.yml` にあります。

### 初期データとテストデータ

- テーブルは Flyway が作ります（`backend/src/main/resources/db/migration/` の `V1__…sql`、`V2__…sql`）。API を起動すると、まだ流していない版だけを順に流します。詳しくは [docs/database-design.md](docs/database-design.md) の「3. テーブルの作成と初期データ」にあります
- `tasks` テーブルが空のまま API を起動すると、`backend/src/main/resources/db/migration/afterMigrate.sql` が各列2件ずつ、計6件のカードを入れます
- 検索を試すためのテストデータは `backend/db/test-data.sql` にあります。何回流しても同じタイトルは二重に入りません。`TaskManagement` フォルダで次を実行します

```
docker compose exec -T db psql -U taskboard -d taskboard < backend/db/test-data.sql
```

## テスト・Lint・型チェック・ビルド

| やること | 場所 | コマンド |
| --- | --- | --- |
| バックエンドのテスト | `backend` | `gradlew.bat test` |
| バックエンドのチェック（テスト・Checkstyle・整形・コンパイラの警告） | `backend` | `gradlew.bat check` |
| バックエンドの整形（Spotless） | `backend` | `gradlew.bat format` |
| フロントエンドのテスト（Vitest） | `frontend` | `npm test` |
| 画面の E2E テスト（Playwright） | `TaskManagement` | `powershell -ExecutionPolicy Bypass -File scriptse2e.ps1` |
| フロントエンドの Lint（Oxlint） | `frontend` | `npm run lint` |
| フロントエンドの整形（Prettier） | `frontend` | `npm run format`（確かめるだけなら `npm run format:check`） |
| フロントエンドの型チェック | `frontend` | `npm run typecheck` |
| フロントエンドのビルド（型チェック込み） | `frontend` | `npm run build` |

整形（フォーマッター）は、空白・改行・引用符などの見た目を、コマンド1つで自動でそろえる道具です。コードを書いたら `npm run format` と `gradlew.bat format` で整えてからコミットします。整っていないと、CI の確認で ❌ になります。

E2E テストは、本物のブラウザ（Edge）で画面を操作し、追加・移動ボタン・ドラッグ・詳細と編集・非表示・削除・検索・2つのタブを確かめます（`frontend/e2e/`）。`scriptse2e.ps1` は、E2E 用のデータベース（`taskboard_e2e`）を作り直し、そこにつないでサーバーを起動してからテストを動かし、最後にいつものデータベースで起動し直します。いつものデータは書き換えません（間違っていつものデータベースにつないだまま動かしても、テストの前に止まります）。失敗したときは、`frontend` で `npx playwright show-report` を打つと、画面の写真と操作の記録を見られます。

Lint は、コードを動かす前に読んで、標準から外れた書き方やバグになりやすい書き方を見つける道具です。指摘が0件の状態を保ちます。使っているルールと、ESLint ではなく Oxlint にした理由は [docs/tech-stack.md](docs/tech-stack.md) の「Lint」にあります。

PR を作ったとき・更新したときと、`main` にマージしたときは、GitHub Actions（`.github/workflows/ci.yml`）が上のチェック（E2E テストも含む）を自動で動かし、結果を PR に ✅ / ❌ で出します。❌ のときは、PR の「Checks」タブで、どの手順で失敗したかを見られます。

バックエンドのテストは、ほとんどがデータベースを使わずに動きます（Controller は `@WebMvcTest`、Service は Mockito）。`TaskDatabaseIntegrationTest` だけは、Testcontainers で使い捨ての PostgreSQL 17 を Docker で立て、Flyway の SQL・初期データ・移動や削除のあとの並び・検索・CHECK 制約を、本物のデータベースで確かめます。開発用のデータベース（5433）には触りません。Docker Desktop が動いていないときは、このテストだけ飛ばします（CI では必ず動きます）。フロントエンドのテストは、ボードを組み替える関数（`src/lib/board.ts`）を、ブラウザを使わずに確かめます（`src/lib/board.test.ts`）。ビルドの結果は `frontend/dist/` にできます（Git では管理しません）。

## API

すべて `http://localhost:8080/api/tasks` の下にあります。

| メソッド | パス | 内容 |
| --- | --- | --- |
| GET | `/api/tasks` | 全件を、列と並びの順で返す |
| GET | `/api/tasks/{id}` | 1件を返す。無ければ 404 |
| GET | `/api/tasks/status/{status}` | その列のカードを返す。`status` は `todo` / `in_progress` / `done`。それ以外は 400 |
| GET | `/api/tasks/search` | 条件に合うタスクを返す（下の表） |
| POST | `/api/tasks` | タスクを1件登録する。必須は `title` だけ。「やること」の末尾に入り、201 を返す。値が正しくないときは 400 |
| PUT | `/api/tasks/{id}` | タスクを1件編集する（タイトル・説明・優先度・期限）。無ければ 404、値が正しくないときは 400 |
| PUT | `/api/tasks/{id}/position` | 1件を別の列や別の位置へ移す。本体は `{ "status": "in_progress", "beforeId": 7 }`（`beforeId` のタスクの前。null なら末尾） |
| PUT | `/api/tasks/{id}/due-date` | 期限だけを変える。本体は `{ "dueDate": "2026-12-01" }`（null で期限なし） |
| PUT | `/api/tasks/{id}/hidden` | 非表示かどうかだけを変える。本体は `{ "hidden": true }` |
| DELETE | `/api/tasks/{id}` | 1件を削除する。204 を返す。無ければ 404 |

`GET /api/tasks/search` の条件は、どれも省略できます。指定したものをすべて満たすタスクだけを返します。

| パラメータ | 意味 | 例 |
| --- | --- | --- |
| `keyword` | タイトルか説明に含む文字（部分一致、大文字小文字を区別しない） | `keyword=メール` |
| `status` | 状態：`todo` / `in_progress` / `done` | `status=todo` |
| `priority` | 優先度：`high` / `medium` / `low` | `priority=high` |
| `dueFrom` / `dueTo` | 期限の範囲（`YYYY-MM-DD`、両端を含む。期限のないタスクは除かれる） | `dueFrom=2026-11-01&dueTo=2026-11-30` |

値が正しくないときや、`dueFrom` が `dueTo` より後のときは 400 を返します。

エラーのときは、[RFC 9457](https://www.rfc-editor.org/rfc/rfc9457)（Problem Details）の形で、理由を日本語で返します（`Content-Type: application/problem+json`）。詳しくは [docs/functional-requirements.md](docs/functional-requirements.md) の「2.9 エラーの応答」にあります。

```json
{ "title": "入力した値が正しくありません", "status": 400, "detail": "タイトルは必須です", "instance": "/api/tasks", "field": "title" }
```

例：

```
curl "http://localhost:8080/api/tasks/search?keyword=メール&priority=high"
```

1件登録の例（Windows のコマンドで日本語を送ると文字コードがずれることがあるので、本体は UTF-8 のファイルに書いて送ると確実です）：

```
curl -X POST http://localhost:8080/api/tasks -H "Content-Type: application/json" --data-binary @task.json
```

JSON の形は [docs/functional-requirements.md](docs/functional-requirements.md) の「2. API」に書いています。

## AWS で動かす

学習のため、AWS の EC2 と RDS でも動かせるようにしています。AWS のリソースは Terraform（`infra/`）で作ります。構成図・設計方針・アクセス制限・作り方と消し方は [docs/infrastructure.md](docs/infrastructure.md) にあります。

| 項目 | 内容 |
| --- | --- |
| 構成 | EC2 1台（Nginx が画面のファイルを配り、`/api` を Spring Boot へ渡す）と、RDS for PostgreSQL 1台 |
| 入れる人 | 自宅の IP アドレスからだけ（80 番と 22 番）。RDS はインターネットから見えず、EC2 からだけつながる |
| 作る・消す | `infra` で `terraform plan` → `terraform apply`。使い終わったら `terraform destroy` |
| 料金 | 動かしている時間だけかかる。使うときだけ作り、使い終わったら消す |

自宅の IP アドレスを書く `infra/terraform.tfvars` と、作ったものの記録（`terraform.tfstate`。RDS のパスワードも入る）は、Git に入れません。

## フォルダ構成

```
TaskManagement/
├── README.md               … このファイル
├── .github/workflows/ci.yml … 自動チェック（CI）の設定
├── .github/dependabot.yml … 依存パッケージの更新のお知らせ（Dependabot）の設定
├── .claude/skills/quality-check/SKILL.md … Claude Code の品質チェックスキル（フロントエンド・バックエンド・Terraform）
├── docker-compose.yml      … PostgreSQL の起動設定
├── docs/                   … 設計書（要件、機能、画面、テーブル、技術、インフラ）
├── infra/                  … AWS の構成（Terraform）
│   ├── *.tf                … ネットワーク・EC2・RDS・出力する値など
│   ├── user_data.sh        … EC2 の起動時に、Java・Nginx などを入れる
│   └── terraform.tfvars.example … 自宅の IP アドレスを書くファイルのひな形
├── scripts/
│   ├── start-servers.ps1   … DB・API・画面をまとめて起動する
│   └── e2e.ps1             … E2E 用のデータベースで、画面の E2E テストを動かす
├── logs/                   … 起動のログ（Git では管理しない）
├── backend/                … API（Spring Boot）
│   ├── build.gradle.kts    … 使うライブラリとバージョン、Checkstyle とコンパイラの警告の設定
│   ├── config/checkstyle/checkstyle.xml … Checkstyle のルール
│   ├── config/eclipse-formatter.prefs … Java の整形の決まり（Spotless）
│   ├── db/test-data.sql    … 検索を試すためのテストデータ
│   └── src/
│       ├── main/java/com/taskmanagement/
│       │   ├── config/      … CORS の設定
│       │   ├── controller/  … API の受け口（URL、@Valid による入力のチェック、エラーの応答）
│       │   ├── dto/         … API で受け取る・返すデータの形と、入力の決まり
│       │   ├── service/     … 処理の中身（保存、検索、期限の日付のチェック）
│       │   ├── repository/  … データベースの読み書き
│       │   └── entity/      … テーブルに対応するクラス
│       ├── main/resources/
│       │   ├── application.yml … DB の接続先とポート
│       │   └── db/migration/ … テーブルを作る SQL（Flyway の V1、V2 …）と初期データ（afterMigrate.sql）
│       └── test/            … テスト
├── frontend/               … 画面（React + TypeScript）
│   ├── package.json        … 使うパッケージとバージョン、npm のコマンド
│   ├── .oxlintrc.json      … Lint（Oxlint）のルール
│   ├── .prettierrc.json    … 整形（Prettier）の決まり
│   ├── vite.config.ts      … ポートと /api の転送の設定
│   ├── scripts/vitest.mjs  … npm test から Vitest を動かす（Windows のドライブ名の大文字・小文字をそろえる）
│   ├── playwright.config.ts … E2E テスト（Playwright）の設定
│   ├── e2e/                … E2E テスト（*.e2e.ts）
│   └── src/
│       ├── main.tsx         … 画面の入口
│       ├── App.tsx          … 画面全体。部品と hooks を組み合わせ、検索中の移動をまとめる
│       ├── App.css          … 見た目
│       ├── config.ts        … 画面の設定（削除の確認の出し方）
│       ├── components/      … 画面の部品
│       │   ├── SearchForm.tsx  … 検索フォーム
│       │   ├── Board.tsx       … 3列を横に並べる
│       │   ├── Column.tsx      … 列1つ
│       │   ├── TaskCard.tsx    … カード1枚（日付、詳細、非表示、削除、移動）
│       │   ├── AddCardForm.tsx … やることの追加欄
│       │   ├── ConfirmDialog.tsx … 削除の確認画面
│       │   ├── HiddenPanel.tsx … ボードの下の非表示欄
│       │   └── TaskDetail.tsx  … タスク詳細の画面（見る・編集）
│       ├── hooks/           … 画面の状態と動き
│       │   ├── useBoard.ts     … ボードの読み込みと保存（書き込みは1つずつ順番に送る）
│       │   ├── useSearch.ts    … 検索の条件と結果
│       │   ├── useConfirm.tsx  … 確認を出して答えを待つ
│       │   └── useCardDrag.ts  … カードのドラッグ（dnd-kit）
│       ├── api/taskApi.ts   … API の呼び出し
│       ├── lib/board.ts     … ボードを組み替える処理（React に依存しない）
│       ├── lib/board.test.ts … board.ts のテスト（Vitest）
│       └── types/task.ts    … 型
└── prototype/              … サーバーへ保存する前の静的な試作（HTML / CSS / JS）
```

## ドキュメント

設計書はすべて `docs/` にあります。同じ内容を2か所に書かず、それぞれの文書が自分の担当だけを書きます。

| ファイル | 内容 |
| --- | --- |
| [docs/requirements.md](docs/requirements.md) | 要件定義。目的、利用者、データの流れ、非機能要件（実行環境を含む）、技術選定、対象外 |
| [docs/functional-requirements.md](docs/functional-requirements.md) | 機能要件の一覧（F-01〜F-27）、API の仕様と JSON の形、削除の決まり（削除 API の設計を含む）、非表示の決まり、タスク詳細の決まり |
| [docs/screen-design.md](docs/screen-design.md) | 画面の構成と流れ、寸法と色、入力チェック、ドラッグの手順 |
| [docs/database-design.md](docs/database-design.md) | ER 図、テーブル定義、初期データ、接続先 |
| [docs/tech-stack.md](docs/tech-stack.md) | 使う技術と、各技術のバージョン |
| [docs/infrastructure.md](docs/infrastructure.md) | AWS の構成図、部品の役割、設計方針、アクセス制限、作り方と消し方、デプロイの流れ、費用と注意 |

## 困ったとき

まず `logs/` の新しいログを見ます。起動のたびに次の3つができます。

| ファイル | 中身 |
| --- | --- |
| `日時-start.log` | 起動スクリプトの記録（どのポートを空けたか、など） |
| `日時-backend.log` | API（Spring Boot）の出力 |
| `日時-frontend.log` | 画面（Vite）の出力 |

| 困りごと | 確かめること |
| --- | --- |
| http://localhost:5173 が開けない | 起動スクリプトをもう一度実行する。`日時-frontend.log` にエラーが出ていないか |
| 「ボードを読み込めませんでした」「保存できませんでした」と出る | API が動いているか（http://localhost:8080/api/tasks が開けるか）。`日時-backend.log` を見る |
| 「検索できませんでした」と出る | 期限の範囲が逆（開始日が終了日より後）になっていないか |
| API が DB につながらない | Docker Desktop が起動しているか。`docker compose ps` で `db` が `running` か |
| ポートが使われている | 起動スクリプトが、そのプロセスを止めてから起動し直す。ポートは変えない |

## 開発の進め方

- 作業ごとに GitHub でイシューを作り、`<イシュー番号>-<内容>` のブランチで作業する（`main` へ直接コミットしない）
- プルリクエストの本文に `Closes #イシュー番号` を書いて、マージする
- コミットの前に、Claude Code の品質チェックスキル（`.claude/skills/quality-check/SKILL.md`）で確かめる。「品質チェックして」と頼むと、変わったところに合わせて、フロントエンド（整形・Lint・型・テスト・ビルド）、バックエンド（`gradlew.bat check`）、Terraform（整形・`validate`、セキュリティグループ・セキュリティ設定・ドキュメントとの整合性のレビュー）を確かめ、結果を表で報告する。「全体」と頼むと E2E テストも動かす。AWS には接続せず、見つけた問題は直さずに報告する
- `main` には保護のルールがある。プルリクエストを通さないとマージできず、CI（GitHub Actions）の2つのチェック（`backend（テスト・Checkstyle）` と `frontend（Lint・型・テスト・ビルド）`）が ✅ になるまでマージできない。管理者も同じ
- 依存パッケージのバージョンを上げたときは、[docs/tech-stack.md](docs/tech-stack.md) の表も直す
- 依存パッケージに新しい版が出ると、Dependabot（`.github/dependabot.yml`）が毎週月曜の朝に更新の PR を作る。CI が ✅ になるのを確かめ、同じブランチで [docs/tech-stack.md](docs/tech-stack.md) の表も直してからマージする
