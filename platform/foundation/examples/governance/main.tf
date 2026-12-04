module "labels" {
  source = "../../modules/labels"

  domain      = "governance"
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
  source = "../../governance"

  org = var.org
}
