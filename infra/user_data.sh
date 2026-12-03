#!/bin/bash
# EC2 を初めて起動したときに、1 回だけ自動で動くスクリプト（user_data）。root で動く。
#
# することは「アプリを動かすためのソフトを入れる」ところまで。
# アプリ本体（画面と API）を入れて起動するのは、最後の段階で行う。
#
# 動いた結果（ログ）は、EC2 の中の /var/log/cloud-init-output.log で見られる。

# 途中でエラーが出たら、そこで止める。実行したコマンドをログに残す
set -euxo pipefail

# 1. ソフトを入れる
#    講師の環境に合わせて、Java 25・Node.js 22・nginx にする
#    - java-25-amazon-corretto-devel : Java 25 の JDK（バックエンドのビルドと起動）
#    - nodejs22 / nodejs22-npm       : Node.js 22 と npm（フロントエンドのビルド）
#    - nginx                         : 画面を 80 番で配る Web サーバー
#    - git                           : アプリのコードを取ってくる
dnf install -y \
  java-25-amazon-corretto-devel \
  nodejs22 nodejs22-npm \
  nginx \
  git

# Amazon Linux 2023 の Node.js は、node-22 という名前で入る。
# node・npm という名前で Node.js 22 が動くようにする
alternatives --set node /usr/bin/node-22

# 2. 画面のファイルを置く場所を作る
#    あとで ec2-user がファイルを置けるように、持ち主を ec2-user にする
mkdir -p /var/www/taskboard
chown ec2-user:ec2-user /var/www/taskboard

# アプリを入れるまでの仮のページ（80 番で配れているかを確かめるため）
cat > /var/www/taskboard/index.html <<'EOF'
<!doctype html>
<html lang="ja">
<head><meta charset="utf-8"><title>taskboard</title></head>
<body><p>nginx は動いています。アプリはまだ入っていません。</p></body>
</html>
EOF
chown ec2-user:ec2-user /var/www/taskboard/index.html

# 3. nginx の設定（元の設定ファイルを、この内容で置き換える）
#    - 80 番で /var/www/taskboard の画面のファイルを配る
#    - /api/ で始まる通信は、同じ EC2 の Spring Boot（8080 番）へ渡す
cat > /etc/nginx/nginx.conf <<'EOF'
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log;
pid /run/nginx.pid;

include /usr/share/nginx/modules/*.conf;

events {
    worker_connections 1024;
}

http {
    include       /etc/nginx/mime.types;
    default_type  application/octet-stream;
    access_log    /var/log/nginx/access.log;
    sendfile      on;

    server {
        listen      80;
        server_name _;
        root        /var/www/taskboard;
        index       index.html;

        # API は Spring Boot（8080 番）へ渡す
        location /api/ {
            proxy_pass http://127.0.0.1:8080;
            # ブラウザが見ているホスト名を、そのまま Spring Boot に伝える
            proxy_set_header Host              $host;
            proxy_set_header X-Real-IP         $remote_addr;
            proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }

        # それ以外は画面のファイル。見つからなければ index.html を返す
        location / {
            try_files $uri $uri/ /index.html;
        }
    }
}
EOF

# 設定の書き方が正しいかを確かめてから、nginx を起動する（再起動しても自動で起動する）
nginx -t
systemctl enable --now nginx

# 4. 入ったソフトの版をログに残す
java -version
node --version
npm --version
nginx -v
git --version
