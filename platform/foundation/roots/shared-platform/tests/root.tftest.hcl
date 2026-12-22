# Plans the root with the example configuration against a mocked provider,
# to check how the configuration reaches the baseline.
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
  config = jsondecode(file("../example.tfvars.json")).config
}

run "example" {
  command = plan

  assert {
    condition     = output.state_bucket == "acme-tfstate-222222222222-us-east-2-an"
    error_message = "The state bucket is not where the deploy script looks for it."
  }
  assert {
    condition     = output.foundation_role_arn != null
    error_message = "The example configuration should create the foundation role."
  }
}
