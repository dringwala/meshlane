variable "org" { type = string }
variable "environment" { type = string }
variable "region" { type = string }
variable "account_id" {
  description = "Guards against applying to the wrong account."
  type        = string
}
variable "cost_center" { type = string }
