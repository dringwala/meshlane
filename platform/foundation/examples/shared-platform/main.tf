module "labels" {
  source = "../../modules/labels"

  domain      = "platform"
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
  source = "../../shared-platform"

  org                       = var.org
  environment               = var.environment
  products                  = var.products
  governance_subject_prefix = var.governance_subject_prefix
  domain_account_ids        = var.domain_account_ids
}
