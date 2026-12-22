# Plans the root with the example configuration against a mocked provider.
mock_provider "aws" {
  override_during = plan

  mock_data "aws_default_tags" {
    defaults = {
      tags = {
        "meshlane:domain"      = "governance"
        "meshlane:product"     = "shared"
        "meshlane:cost-center" = "DATA-PLATFORM"
        "meshlane:environment" = "dev"
      }
    }
  }
  mock_resource "aws_kms_key" {
    defaults = {
      arn    = "arn:aws:kms:us-east-2:111111111111:key/mocked"
      key_id = "mocked"
    }
  }
}

variables {
  config = jsondecode(file("../example.tfvars.json")).config
}

run "example" {
  command = plan
}
