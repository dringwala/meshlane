terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.74, < 7.0"
    }
  }

  # In the platform account's state bucket. Bucket, key and region come from
  # -backend-config (see .github/scripts/foundation-deploy.sh). No "encrypt":
  # with it and no kms_key_id, the backend asks for SSE-S3 and bypasses the
  # bucket's KMS key.
  backend "s3" {
    use_lockfile = true
  }
}
