# Cost-allocation tags (ADR 016). Account root modules pass `tags` to the AWS
# provider's default_tags; the account baselines refuse to plan without them.
locals {
  required = {
    "meshlane:domain"      = var.domain
    "meshlane:product"     = var.product
    "meshlane:cost-center" = var.cost_center
    "meshlane:environment" = var.environment
  }
  recommended = merge(
    { "meshlane:managed-by" = "terraform" },
    var.repository == null ? {} : { "meshlane:repository" = var.repository },
  )
}
