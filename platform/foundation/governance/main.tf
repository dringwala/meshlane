# Baseline for the governance account of one environment. It holds no Glue
# catalog and enforces nothing (ADR 017). The business catalog is a separate
# module under platform/catalog.
data "aws_default_tags" "current" {}

locals {
  required_tags = ["meshlane:domain", "meshlane:product", "meshlane:cost-center", "meshlane:environment"]
}

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = alltrue([for k in local.required_tags : contains(keys(data.aws_default_tags.current.tags), k)])
      error_message = "Set the provider's default_tags from the labels module (ADR 016)."
    }
  }
}

resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  depends_on = [terraform_data.preconditions]
}

resource "aws_kms_key" "shared" {
  description         = "meshlane shared key for the governance account"
  enable_key_rotation = true

  depends_on = [terraform_data.preconditions]
}

resource "aws_kms_alias" "shared" {
  name          = "alias/${var.org}/shared"
  target_key_id = aws_kms_key.shared.key_id
}
