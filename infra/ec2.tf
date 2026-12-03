# EC2（サーバー）と、そのまわりの設定
#
# 第1段階では、EC2 を作って SSH と 80 番（nginx）につながるかを確かめるところまで。
# 起動したときに、必要なソフト（Java・Node.js・nginx・git）を user_data.sh で自動で入れる。
# アプリ（画面と API）を入れるのは、最後の段階で行う。
#
# 通信の流れ：ブラウザ → 80 番（nginx）→ 画面のファイル
#                              └ /api/ → 8080 番（Spring Boot。EC2 の中だけ）

# セキュリティグループ：EC2 に通す通信を決める
resource "aws_security_group" "ec2" {
  name        = "${var.project_name}-ec2-sg"
  description = "Allow SSH and HTTP only from my home IP"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-ec2-sg"
  }
}

# 入ってくる通信：自宅の IP からの 22 番（SSH）
resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.ec2.id
  description       = "SSH from my home IP"
  cidr_ipv4         = var.my_ip_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

# 入ってくる通信：自宅の IP からの 80 番（nginx。画面と API の入口）
# 8080 番（Spring Boot）は nginx が EC2 の中で使うだけなので、外には開けない
resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTP (nginx) from my home IP"
  cidr_ipv4         = var.my_ip_cidr
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

# 出ていく通信：すべて許可（ソフトのインストールなどで、EC2 からインターネットに出るため）
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.ec2.id
  description       = "Allow all outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1" # すべての種類の通信
}

# キーペア：SSH でつなぐための鍵
# PC で作った公開鍵（.pub）だけを AWS に登録する。秘密鍵は PC から出さない。
resource "aws_key_pair" "main" {
  key_name   = "${var.project_name}-key"
  public_key = file(pathexpand(var.public_key_path))
}

# EC2 で使う OS：Amazon Linux 2023 の最新版（x86_64）を探す
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# EC2 本体
resource "aws_instance" "app" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  key_name               = aws_key_pair.main.key_name

  # 初めて起動したときに、必要なソフトを自動で入れる（中身は user_data.sh）
  user_data = file("${path.module}/user_data.sh")
  # user_data.sh を直したら、EC2 を作り直す（user_data は最初の起動のときしか動かないため）
  # 作り直すと、ディスクの中身は消え、パブリック IP も変わる
  user_data_replace_on_change = true

  # ディスク：gp3 20GB（講座の指定）。EC2 を消したら、ディスクも一緒に消す
  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  # t3 は、CPU をたくさん使うと追加の料金がかかる設定（unlimited）が標準。
  # standard にして、追加の料金がかからないようにする。
  credit_specification {
    cpu_credits = "standard"
  }

  # インスタンスの情報を読むしくみ（メタデータ）を、安全な方式（IMDSv2）だけにする
  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "${var.project_name}-app"
  }
}
