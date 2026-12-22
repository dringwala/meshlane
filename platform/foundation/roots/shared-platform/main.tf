# The platform account's baseline, from the environment's configuration.
module "config" {
  source = "../../modules/foundation-config"

  config = var.config
}

module "labels" {
  source = "../../modules/labels"

  domain      = "platform"
  environment = module.config.environment
  cost_center = module.config.platform.cost_center
}

provider "aws" {
  region              = module.config.region
  allowed_account_ids = [module.config.platform.account_id]

  # Terraform runs as the admin role. The pipeline's foundation role assumes
  # it; locally, your own credentials must be allowed to.
  assume_role {
    role_arn     = "arn:aws:iam::${module.config.platform.account_id}:role/${module.config.admin_role_name}"
    session_name = "meshlane-foundation"
  }

  default_tags {
    tags = module.labels.tags
  }
}

module "baseline" {
  source = "../../shared-platform"

  org                       = module.config.org
  environment               = module.config.environment
  products                  = module.config.products
  governance_subject_prefix = module.config.governance.subject_prefix
  domain_account_ids        = module.config.domain_account_ids
  foundation_subject_prefix = module.config.foundation_subject_prefix
  foundation_account_ids    = module.config.account_ids
}

output "state_bucket" {
  value = module.baseline.state_bucket
}

output "foundation_role_arn" {
  value = module.baseline.foundation_role_arn
}
