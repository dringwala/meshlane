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
  org = "acme"
}

run "baseline" {
  command = plan

  assert {
    condition     = aws_kms_alias.shared.name == "alias/acme/shared"
    error_message = "Key alias does not follow ADR 016."
  }
}

run "refuses_missing_default_tags" {
  command = plan

  override_data {
    target          = data.aws_default_tags.current
    values          = { tags = {} }
    override_during = plan
  }

  expect_failures = [terraform_data.preconditions]
}
