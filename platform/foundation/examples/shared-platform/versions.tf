terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.74, < 7.0"
    }
  }

  # State goes in the platform account's state bucket (see the README):
  # backend "s3" {
  #   use_lockfile = true
  #   encrypt      = true
  # }
}
