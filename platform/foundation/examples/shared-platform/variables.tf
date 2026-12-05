variable "org" { type = string }
variable "environment" { type = string }
variable "region" { type = string }
variable "account_id" {
  description = "Guards against applying to the wrong account."
  type        = string
}
variable "cost_center" { type = string }
variable "products" {
  type = list(object({
    domain                = string
    product               = string
    domain_account_id     = string
    github_subject_prefix = string
  }))
}
variable "governance_subject_prefix" { type = string }
variable "domain_account_ids" { type = set(string) }
