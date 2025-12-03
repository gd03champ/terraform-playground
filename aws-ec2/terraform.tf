terraform {
  required_version = ">= 1.14.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # uncomment this block only after s3 is created - chicken and egg problem
  #backend "s3" {
  #  bucket = "gd-terraform-playground-state-2025"
  #  key    = "playground/terraform.tfstate"
  #  region = "us-east-2"
  #}
}

