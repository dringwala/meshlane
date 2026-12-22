# Plans the root with the example configuration against a mocked provider. The
# domain baseline refuses to plan unless the role running Terraform is a Lake
# Formation administrator, so this also checks the admin role's ARN.
mock_provider "aws" {
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "333333333333"
      arn        = "arn:aws:sts::333333333333:assumed-role/acme-shared-admin/meshlane-foundation"
    }
  }
  mock_data "aws_iam_session_context" {
    defaults = { issuer_arn = "arn:aws:iam::333333333333:role/acme-shared-admin" }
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
        "meshlane:domain"      = "warehouse-ops"
        "meshlane:product"     = "shared"
        "meshlane:cost-center" = "WH-OPS"
        "meshlane:environment" = "dev"
      }
    }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::333333333333:role/mocked" }
  }
  mock_resource "aws_kms_key" {
    defaults = {
      arn    = "arn:aws:kms:us-east-2:333333333333:key/mocked"
      key_id = "mocked"
    }
  }
}

variables {
  config = jsondecode(file("../example.tfvars.json")).config
  domain = "warehouse-ops"
}

run "example" {
  command = plan
}
