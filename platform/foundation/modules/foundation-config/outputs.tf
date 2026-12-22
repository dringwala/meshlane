output "org" {
  value = var.config.org
}

output "environment" {
  value = var.config.environment
}

output "region" {
  value = var.config.region
}

output "platform" {
  value = var.config.platform
}

output "governance" {
  value = var.config.governance
}

output "domain" {
  description = "The selected domain, with its name. Null when no domain is selected."
  value       = var.domain == null ? null : merge(local.domains[var.domain], { name = var.domain })
}

output "domain_account_ids" {
  value = toset([for d in values(local.domains) : d.account_id])
}

output "account_ids" {
  description = "Every account of the environment."
  value = toset(concat(
    [var.config.platform.account_id, var.config.governance.account_id],
    [for d in values(local.domains) : d.account_id],
  ))
}

output "products" {
  description = "Products in the form the shared-platform baseline takes."
  value       = local.products
}

output "foundation_subject_prefix" {
  value = var.config.foundation_subject_prefix
}

output "admin_role_name" {
  description = "The role Terraform runs as in every account (a prerequisite)."
  value       = "${var.config.org}-shared-admin"
}
