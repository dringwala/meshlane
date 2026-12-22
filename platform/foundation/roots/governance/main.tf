# The governance account's baseline, from the environment's configuration.
module "config" {
  source = "../../modules/foundation-config"

  config = var.config
}

module "labels" {
  source = "../../modules/labels"

  domain      = "governance"
  environment = module.config.environment
  cost_center = module.config.governance.cost_center
}

provider "aws" {
  region              = module.config.region
  allowed_account_ids = [module.config.governance.account_id]

  assume_role {
    role_arn     = "arn:aws:iam::${module.config.governance.account_id}:role/${module.config.admin_role_name}"
    session_name = "meshlane-foundation"
  }

  default_tags {
    tags = module.labels.tags
  }
}

module "baseline" {
  source = "../../governance"

  org = module.config.org
}
