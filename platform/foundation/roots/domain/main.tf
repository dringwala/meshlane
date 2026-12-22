# One domain account's baseline, from the environment's configuration. The
# same root applies every domain, each with its own state key.
module "config" {
  source = "../../modules/foundation-config"

  config = var.config
  domain = var.domain
}

locals {
  domain         = module.config.domain
  admin_role_arn = "arn:aws:iam::${local.domain.account_id}:role/${module.config.admin_role_name}"
}

module "labels" {
  source = "../../modules/labels"

  domain      = local.domain.name
  environment = module.config.environment
  cost_center = local.domain.cost_center
}

provider "aws" {
  region              = module.config.region
  allowed_account_ids = [local.domain.account_id]

  assume_role {
    role_arn     = local.admin_role_arn
    session_name = "meshlane-foundation"
  }

  default_tags {
    tags = module.labels.tags
  }
}

module "baseline" {
  source = "../../domain"

  org                  = module.config.org
  domain               = local.domain.name
  environment          = module.config.environment
  platform_account_id  = module.config.platform.account_id
  lake_admin_role_arns = [local.admin_role_arn]
  products             = toset(keys(local.domain.products))
}
