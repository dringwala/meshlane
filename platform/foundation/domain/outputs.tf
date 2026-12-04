output "kms_key_arn" {
  value = aws_kms_key.shared.arn
}

output "lakeformation_role_arn" {
  description = "Port modules register product data locations with this role."
  value       = aws_iam_role.lakeformation.arn
}

output "grants_role_arn" {
  value = aws_iam_role.grants.arn
}

output "deploy_role_arns" {
  value = { for k, r in aws_iam_role.deploy : k => r.arn }
}

output "athena_results_bucket" {
  value = module.athena_results.name
}

output "classification_values" {
  value = module.classification_tag.values
}
