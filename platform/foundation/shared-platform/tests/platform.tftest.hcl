# Runs against a mocked provider: no AWS account or credentials are used.
mock_provider "aws" {
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = { account_id = "222222222222" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-2" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_default_tags" {
    defaults = {
      tags = {
        "meshlane:domain"      = "platform"
        "meshlane:product"     = "shared"
        "meshlane:cost-center" = "DATA-PLATFORM"
        "meshlane:environment" = "dev"
      }
    }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::222222222222:oidc-provider/token.actions.githubusercontent.com" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::222222222222:role/mocked" }
  }
  mock_resource "aws_kms_key" {
    defaults = {
      arn    = "arn:aws:kms:us-east-2:222222222222:key/mocked"
      key_id = "mocked"
    }
  }
}

variables {
  org                       = "acme"
  environment               = "dev"
  domain_account_ids        = ["333333333333"]
  governance_subject_prefix = "repo:acme@1/mesh-governance@2"
  foundation_subject_prefix = "repo:acme@1/meshlane@4"
  foundation_account_ids    = ["111111111111", "222222222222", "333333333333"]
  products = [{
    domain                = "warehouse-ops"
    product               = "wms-shipments"
    domain_account_id     = "333333333333"
    github_subject_prefix = "repo:acme@1/wms-shipments@3"
  }]
}

run "baseline" {
  command = plan

  assert {
    condition     = output.state_bucket == "acme-tfstate-222222222222-us-east-2-an"
    error_message = "State bucket name does not follow ADR 016."
  }
  assert {
    condition     = jsondecode(aws_iam_role.deploy["warehouse-ops/wms-shipments"].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == "repo:acme@1/wms-shipments@3:environment:dev"
    error_message = "A deploy role must trust exactly one repository and environment."
  }
  assert {
    condition     = join(",", keys(jsondecode(aws_iam_role.deploy["warehouse-ops/wms-shipments"].assume_role_policy).Statement[0].Condition)) == "StringEquals"
    error_message = "Trust conditions must be exact matches, not patterns."
  }
  assert {
    condition     = [for s in jsondecode(aws_iam_role_policy.deploy["warehouse-ops/wms-shipments"].policy).Statement : s.Resource if s.Sid == "DeployIntoOwnDomain"][0] == "arn:aws:iam::333333333333:role/acme-warehouse-ops-wms-shipments-deploy"
    error_message = "A deploy role may assume only its own role in its own domain."
  }
  assert {
    condition     = endswith([for s in jsondecode(aws_iam_role_policy.deploy["warehouse-ops/wms-shipments"].policy).Statement : s.Resource if s.Sid == "ReadWriteOwnState"][0], "/warehouse-ops/wms-shipments/terraform.tfstate*")
    error_message = "A product may only touch its own state."
  }
  assert {
    condition     = jsondecode(aws_iam_role.grants[0].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == "repo:acme@1/mesh-governance@2:environment:dev"
    error_message = "The grants role must trust only the governance repository."
  }
  assert {
    condition     = jsondecode(aws_iam_role.foundation[0].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == "repo:acme@1/meshlane@4:environment:dev"
    error_message = "The foundation role must trust only the foundation repository and environment."
  }
  assert {
    condition     = join(",", [for s in jsondecode(aws_iam_role_policy.foundation[0].policy).Statement : s.Resource if s.Sid == "AssumeAdminRoles"][0]) == "arn:aws:iam::111111111111:role/acme-shared-admin,arn:aws:iam::222222222222:role/acme-shared-admin,arn:aws:iam::333333333333:role/acme-shared-admin"
    error_message = "The foundation role may assume only the admin roles of this environment's accounts."
  }
  assert {
    condition     = endswith([for s in jsondecode(aws_iam_role_policy.foundation[0].policy).Statement : s.Resource if s.Sid == "ReadWriteFoundationState"][0], "/platform/foundation/*")
    error_message = "The foundation role may only touch the foundation's state."
  }
}

run "no_grants_role_without_a_governance_repository" {
  command = plan

  variables {
    governance_subject_prefix = null
  }

  assert {
    condition     = length(aws_iam_role.grants) == 0
    error_message = "Expected no grants role."
  }
}

run "refuses_wildcard_repository" {
  command = plan

  variables {
    products = [{
      domain                = "warehouse-ops"
      product               = "wms-shipments"
      domain_account_id     = "333333333333"
      github_subject_prefix = "repo:acme/*"
    }]
  }

  expect_failures = [var.products]
}

run "refuses_prefix_that_already_names_a_ref" {
  command = plan

  variables {
    governance_subject_prefix = "repo:acme/mesh-governance:ref:refs/heads/main"
  }

  expect_failures = [var.governance_subject_prefix]
}

run "accepts_the_older_name_only_format" {
  command = plan

  variables {
    governance_subject_prefix = "repo:acme/mesh-governance"
  }
}

run "no_foundation_role_without_a_foundation_repository" {
  command = plan

  variables {
    foundation_subject_prefix = null
  }

  assert {
    condition     = length(aws_iam_role.foundation) == 0
    error_message = "Expected no foundation role."
  }
}

run "foundation_accounts_must_include_this_one" {
  command = plan

  variables {
    foundation_account_ids = ["111111111111", "333333333333"]
  }

  expect_failures = [terraform_data.preconditions]
}
