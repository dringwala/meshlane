# Placeholder account IDs and names. Copy and edit.
org         = "acme"
environment = "dev"
region      = "us-east-2"
account_id  = "222222222222"
cost_center = "DATA-PLATFORM"

domain_account_ids        = ["333333333333"]
governance_subject_prefix = "repo:acme@1/mesh-governance@2"

products = [{
  domain                = "warehouse-ops"
  product               = "wms-shipments"
  domain_account_id     = "333333333333"
  github_subject_prefix = "repo:acme@1/wms-shipments@3"
}]
