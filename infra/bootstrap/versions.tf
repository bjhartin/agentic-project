terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Chicken-and-egg: this root creates the remote state bucket, so its own state stays local (gitignored).
  # It changes rarely; keep the state file safe (it holds no secrets).
  backend "local" {}
}

provider "aws" {
  region = var.region
}
