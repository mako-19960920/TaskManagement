# ネットワーク
#
# - パブリックサブネット（1つ）：EC2 を置く（第1段階）
# - プライベートサブネット（2つ）：RDS を置く（第2段階）
# NAT Gateway は使わない（置いておくだけで料金がかかるため）。

# VPC：AWS の中の、自分用のネットワーク
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# インターネットゲートウェイ：VPC とインターネットをつなぐ出入口
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# パブリックサブネット：インターネットと直接つながる区画。EC2 を置く
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = true # ここに置いた EC2 に、パブリック IPv4 を自動で付ける

  tags = {
    Name = "${var.project_name}-public"
  }
}

# ルートテーブル：通信の行き先を決める表
# 「VPC の外（0.0.0.0/0）への通信は、インターネットゲートウェイへ」と書く
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# パブリックサブネットに、上のルートテーブルを使わせる
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# プライベートサブネット：インターネットとつながらない区画。RDS を置く
#
# RDS は、使うのが 1 つの AZ だけでも、2 つ以上の AZ にサブネットを用意する決まりがある。
# そのため、AZ を分けて 2 つ作る（RDS 本体が動くのは 1 つだけ）。
#
# ルートテーブルは付けない。付けないと VPC の標準のルートテーブル
# （VPC の中だけ通れる）が使われるので、インターネットとはつながらない。
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.11.0/24"
  availability_zone = var.availability_zone

  tags = {
    Name = "${var.project_name}-private-a"
  }
}

resource "aws_subnet" "private_c" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.12.0/24"
  availability_zone = var.secondary_availability_zone

  tags = {
    Name = "${var.project_name}-private-c"
  }
}
