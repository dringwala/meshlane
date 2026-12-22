# Turns one environment's configuration into the inputs of each baseline, so
# that the three roots read the same file (ADR 018). No resources.
locals {
  domains = var.config.domains

  products = flatten([
    for domain_name, domain in local.domains : [
      for product_name, product in domain.products : {
        domain                = domain_name
        product               = product_name
        domain_account_id     = domain.account_id
        github_subject_prefix = product.subject_prefix
      }
    ]
  ])
}
