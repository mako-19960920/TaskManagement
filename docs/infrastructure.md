# インフラ概要（AWS）

タスクボードを AWS で動かすときの、構成・設計方針・アクセス制限をまとめる。AWS のリソースは Terraform（`infra/`）で作る。細かい設定値（CIDR・インスタンスの種類・ディスクの大きさなど）は `infra/` のコードが正しい値なので、この文書には書かない。

学習のための環境なので、使うときだけ作り、使い終わったら消す。ふだんの開発は PC（Docker の PostgreSQL）で行う（[README](../README.md) の「はじめかた」）。

## 1. 構成図

```mermaid
flowchart LR
  user["自宅の PC<br>（ブラウザ・SSH）"]

  subgraph aws["AWS 東京リージョン"]
    subgraph vpc["VPC（新しく作る）"]
      igw["インターネット<br>ゲートウェイ"]
      subgraph pub["パブリックサブネット"]
        subgraph ec2["EC2（Amazon Linux 2023）"]
          nginx["Nginx<br>80 番<br>画面のファイルを配る"]
          api["Spring Boot<br>8080 番（EC2 の中だけ）"]
        end
      end
      subgraph priv["プライベートサブネット（2つの AZ）"]
        rds[("RDS for PostgreSQL<br>5432 番")]
      end
    end
  end

  user -- "80 番・22 番<br>（自宅の IP からだけ）" --> igw --> nginx
  nginx -- "/api/ を渡す" --> api
  api -- "5432 番（SSL）<br>EC2 からだけ" --> rds
```

1. ブラウザは EC2 の 80 番（Nginx）を開く。Nginx が画面のファイル（`npm run build` で作ったもの）を返す
2. 画面が `/api/...` を呼ぶと、Nginx が同じ EC2 の Spring Boot（8080 番）へ渡す
3. Spring Boot は RDS の PostgreSQL を読み書きする

## 2. 部品の役割

| 部品 | 役割 | コード |
| --- | --- | --- |
| VPC | AWS の中の、このアプリ専用のネットワーク | `infra/network.tf` |
| インターネットゲートウェイ | VPC とインターネットをつなぐ出入口 | `infra/network.tf` |
| パブリックサブネット（1つ） | インターネットとつながる区画。EC2 を置く | `infra/network.tf` |
| プライベートサブネット（2つ） | インターネットとつながらない区画。RDS を置く。RDS の決まりで 2 つの AZ に用意するが、RDS が動くのは 1 つだけ | `infra/network.tf` |
| EC2 | 画面と API を動かすサーバー。起動したときに、必要なソフトを自動で入れる | `infra/ec2.tf`、`infra/user_data.sh` |
| Nginx（EC2 の中） | 画面のファイルを 80 番で配り、`/api/` を Spring Boot へ渡す | `infra/user_data.sh` |
| RDS for PostgreSQL | データベース。手元の Docker と同じ PostgreSQL 17 | `infra/rds.tf` |
| セキュリティグループ（EC2 用・RDS 用） | 通してよい通信を決める（「4. アクセス制限」） | `infra/ec2.tf`、`infra/rds.tf` |
| キーペア | SSH でつなぐための鍵。PC で作った公開鍵だけを登録する | `infra/ec2.tf` |

## 3. 設計方針

| 方針 | 理由 |
| --- | --- |
| すべて Terraform で作り、Terraform で消す | 同じ構成を、何度でも同じように作り直せる。消し忘れを防ぐ |
| state（何を作ったかの記録）は PC の `infra/` に置く（S3 は使わない） | 使う人が 1 人なので、共有のしくみが要らない。state は Git に入れない |
| EC2 1 台・RDS 1 台・1 つの AZ | 学習用なので、止まらない作り（冗長化）より、安さと分かりやすさを選ぶ |
| NAT Gateway・Elastic IP・ロードバランサーは使わない | 置いておくだけで料金がかかるため。RDS はインターネットに出る必要がない |
| 画面と API を、同じ EC2 の同じ入口（80 番）から出す | ブラウザから見て、画面と API が同じ場所になる。API の CORS の設定（5173 だけを許可）を変えずに済む |
| PC の Java 21 でビルドし、EC2 の Java 25 で動かす | アプリは Java 21・Gradle 8.14 のまま。EC2 は講師の環境に合わせて Java 25 にする。新しい Java は、古い Java で作ったものを動かせる |
| EC2 には Node.js 22・git も入れる | 講師の環境に合わせるため。今のデプロイの流れでは、画面は PC でビルドするので使っていない |
| 使うときだけ作り、使い終わったら消す | 動かしている時間だけ料金がかかるため（「8. 費用と注意」） |

## 4. アクセス制限

### 通してよい通信

| 通信 | 許可するもの | 決めている場所 |
| --- | --- | --- |
| インターネット → EC2 の 22 番（SSH） | 自宅の IP アドレス（`/32`）だけ。鍵で認証する | `infra/ec2.tf`（自宅の IP は `terraform.tfvars` の `my_ip_cidr`） |
| インターネット → EC2 の 80 番（HTTP） | 自宅の IP アドレス（`/32`）だけ | `infra/ec2.tf` |
| EC2 の 8080 番（Spring Boot） | 外には開けない。EC2 の中（`127.0.0.1`）からだけ受ける | `infra/ec2.tf`（開けていない）、EC2 の接続設定ファイル（`SERVER_ADDRESS`） |
| EC2 → RDS の 5432 番 | EC2 のセキュリティグループが付いたものからだけ。SSL を使う | `infra/rds.tf`、接続先（`DB_URL` の `sslmode=require`） |
| 自宅の PC → RDS | つながらない（パブリックアクセスなし、プライベートサブネット） | `infra/rds.tf`、`infra/network.tf` |
| EC2 → インターネット | すべて許可（ソフトのインストールなどのため） | `infra/ec2.tf` |

RDS への通信は、IP アドレスではなく「EC2 のセキュリティグループ」で許可している。EC2 を作り直して IP アドレスが変わっても、設定を直さなくてよい。

### そのほかの守り

- EC2 のディスクと RDS のディスクは、暗号化する
- EC2 の情報を読むしくみ（メタデータ）は、安全な方式（IMDSv2）だけにする
- API は、ログインできない専用のユーザーで動かす。jar と接続設定ファイルは、root とそのユーザーだけが読める
- RDS のパスワードは Terraform が自動で作る（`random_password`）。画面やチャットに出さず、`terraform output -raw db_password` を SSH の標準入力で EC2 に渡して、接続設定ファイルに書く
- SSH の秘密鍵は PC から出さない。AWS には公開鍵だけを登録する

### Git に入れないもの

| ファイル | 入っているもの |
| --- | --- |
| `infra/terraform.tfvars` | 自宅の IP アドレス。`infra/terraform.tfvars.example` をコピーして作る |
| `infra/terraform.tfstate`、`infra/terraform.tfstate.backup` | 作ったものの記録。RDS のパスワードも入る |
| `infra/.terraform/` | Terraform がダウンロードした部品 |

どれも `infra/.gitignore` で除外している。`infra/.terraform.lock.hcl`（provider の版の固定）は Git に入れる。

## 5. 認証と権限

- Terraform と AWS CLI は、`aws configure` で PC に保存した default プロファイルを使う。アクセスキーはコードにも Git にも書かない
- IAM ユーザーの権限は、メンターの指示で AdministratorAccess を付けている
- AWS アカウントは無料プランで使う。有料プランへの切り替えはしない

## 6. 作り方・消し方

`infra` フォルダで実行する。

| やること | コマンド |
| --- | --- |
| 最初の 1 回だけ：自宅の IP を書く | `terraform.tfvars.example` をコピーして `terraform.tfvars` を作り、`my_ip_cidr` に自宅の IP アドレス（最後に `/32`）を書く |
| 最初の 1 回だけ：部品を入れる | `terraform init` |
| 書き方を確かめる | `terraform fmt -check` → `terraform validate` |
| 何が作られるかを確かめる | `terraform plan` |
| 作る | `terraform apply` |
| 消す | `terraform destroy` |

- `terraform apply` のあとに、EC2 の IP アドレスや RDS の接続先が出る（`infra/outputs.tf`）。パスワードは出ない
- 作り直すと、EC2 の IP アドレスは変わる。自宅の IP アドレスが変わったときは、`terraform.tfvars` を直して `terraform apply` する

## 7. デプロイの流れ（要点）

今は、PC と SSH の手作業で行う。

1. PC でテストとビルドをする（`backend` で `gradlew.bat check` と `gradlew.bat bootJar`、`frontend` で `npm run build`）
2. jar と画面のファイル（`frontend/dist`）を、`scp` で EC2 に送る
3. EC2 で、jar を API 用のフォルダに、画面のファイルを Nginx が配るフォルダに置く
4. RDS の接続先（`DB_URL`・`DB_USERNAME`・`DB_PASSWORD`）を接続設定ファイルに書き、systemd のサービスとして API を起動する（EC2 を再起動しても自動で起動する）
5. ブラウザで `http://<EC2 のパブリック IP>/` を開いて確かめる

テーブルと初期データは、API を起動したときに Flyway が作る（[database-design.md](database-design.md)）。`terraform destroy` で消すと、EC2 の中身も RDS のデータも消えるので、作り直したときは 1 からやり直す。

## 8. 費用と注意

- EC2・EBS・RDS・パブリック IPv4 アドレスは、動かしている時間だけ料金がかかる。無料プランでは、クレジットから引かれる
- 使い終わったら `terraform destroy` で消す。消したあとは、EC2・RDS・スナップショットが残っていないかを確かめる
- RDS は、自動バックアップを取らず、消すときに最後のスナップショットも残さない（残すと料金がかかり続ける）。消すとデータも消える
- EC2（t3）は、CPU を使いすぎても追加の料金がかからない設定（`standard`）にしている
- HTTPS・独自ドメイン・冗長化は、今は行わない（[requirements.md](requirements.md) の「10. 対象外」）
