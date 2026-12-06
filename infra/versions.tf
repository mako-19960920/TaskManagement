# Terraform 本体と、AWS とつなぐ部品（provider）の設定
#
# state（Terraform が「何を作ったか」を覚えるファイル）は、
# S3 を使わず、このフォルダの terraform.tfstate に保存する（local backend）。
# state は Git に入れない（.gitignore で除外している）。

terraform {
  required_version = ">= 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # 6.x の中で新しいものを使う
    }
    # RDS のパスワードを自動で作る部品（AWS には接続しない）
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# 認証の鍵はここに書かない。
# aws configure で PC に保存した default プロファイルの設定を、自動で使う。
provider "aws" {
  region = var.region

  # Terraform で作るすべてのものに、同じタグ（目印）を付ける。
  # マネジメントコンソールで「Terraform で作ったもの」を見つけやすくするため。
  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}
