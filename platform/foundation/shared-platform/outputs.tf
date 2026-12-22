output "state_bucket" {
  value = module.state.name
}

output "kms_key_arn" {
  value = aws_kms_key.shared.arn
}

output "oidc_provider_arn" {
  value = local.oidc_arn
}

output "deploy_role_arns" {
  value = { for k, r in aws_iam_role.deploy : k => r.arn }
}

output "grants_role_arn" {
  value = one(aws_iam_role.grants[*].arn)
}

output "foundation_role_arn" {
  value = one(aws_iam_role.foundation[*].arn)
}
