module "labels" {
  source = "../../modules/labels"

  domain      = var.domain
  environment = var.environment
  cost_center = var.cost_center
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]

  default_tags {
    tags = module.labels.tags
  }
}

module "baseline" {
  source = "../../domain"

  org                  = var.org
  domain               = var.domain
  environment          = var.environment
  platform_account_id  = var.platform_account_id
  lake_admin_role_arns = ["arn:aws:iam::${var.account_id}:role/${var.org}-shared-admin"]
  products             = var.products
}
