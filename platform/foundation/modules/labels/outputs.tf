output "tags" {
  description = "Tags for the AWS provider's default_tags block."
  value       = merge(local.required, local.recommended)
}
