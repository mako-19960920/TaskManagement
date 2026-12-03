# RDS（PostgreSQL）と、そのまわりの設定（第2段階）
#
# - RDS はプライベートサブネットに置き、インターネットからは見えないようにする
# - RDS に入れるのは、EC2 のセキュリティグループが付いたもの（＝EC2）からの 5432 番だけ
#
# 通信の流れ：EC2 → 5432 番 → RDS（自宅の PC からは、直接つながらない）

# セキュリティグループ：RDS に通す通信を決める
resource "aws_security_group" "rds" {
  name        = "${var.project_name}-rds-sg"
  description = "Allow PostgreSQL only from the EC2 security group"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-rds-sg"
  }
}

# 入ってくる通信：EC2 のセキュリティグループからの 5432 番（PostgreSQL）だけ
# IP アドレスではなく「EC2 のセキュリティグループ」で指定するので、
# EC2 を作り直して IP が変わっても、設定を直さなくてよい
resource "aws_vpc_security_group_ingress_rule" "rds_from_ec2" {
  security_group_id            = aws_security_group.rds.id
  description                  = "PostgreSQL from EC2"
  referenced_security_group_id = aws_security_group.ec2.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# 出ていく通信のルールは作らない（RDS から外へ通信を始めることはないため）

# DB サブネットグループ：RDS を置いてよいサブネットの組
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_c.id]

  tags = {
    Name = "${var.project_name}-db-subnet"
  }
}

# RDS のパスワード：Terraform が自動で作る
# - チャットやファイルに手で書かなくて済む
# - 値は terraform.tfstate の中に入る（state は Git に入れない）
# - 見るときは terraform output -raw db_password
# - Secrets Manager は使わない（1 つにつき月額の料金がかかるため）
resource "random_password" "db" {
  length  = 24
  special = false # RDS で使えない記号（/ @ " など）が入らないように、英数字だけにする
}

# RDS 本体
resource "aws_db_instance" "main" {
  identifier     = "${var.project_name}-db"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  # ディスク。max_allocated_storage は書かない（自動で増えて料金が上がらないように）
  allocated_storage = var.db_allocated_storage
  storage_type      = var.db_storage_type
  storage_encrypted = true

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result

  # 置く場所と、通す通信
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false                 # インターネットからは見えない
  multi_az               = false                 # 1 台だけ（2 台にすると料金が 2 倍）
  availability_zone      = var.availability_zone # EC2 と同じ AZ（AZ をまたぐ通信の料金を避ける）

  # 学習用なので、自動バックアップは取らない（0 日）
  backup_retention_period = 0
  # terraform destroy のとき、最後のスナップショットを残さない（残すと料金がかかり続ける）
  skip_final_snapshot = true
  deletion_protection = false

  tags = {
    Name = "${var.project_name}-db"
  }
}
