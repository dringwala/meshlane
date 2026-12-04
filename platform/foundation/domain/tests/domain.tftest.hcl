# Runs against a mocked provider: no AWS account or credentials are used.
mock_provider "aws" {
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "333333333333"
      arn        = "arn:aws:sts::333333333333:assumed-role/acme-shared-admin/session"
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
  org                  = "acme"
  domain               = "warehouse-ops"
  environment          = "dev"
  platform_account_id  = "222222222222"
  lake_admin_role_arns = ["arn:aws:iam::333333333333:role/acme-shared-admin"]
  products             = ["wms-shipments"]
}

run "baseline" {
  command = plan

  assert {
    condition     = length(aws_lakeformation_data_lake_settings.this.create_database_default_permissions) == 0 && length(aws_lakeformation_data_lake_settings.this.create_table_default_permissions) == 0
    error_message = "Default permissions must be cleared, or IAM alone controls new tables."
  }
  assert {
    condition     = aws_lakeformation_data_lake_settings.this.parameters["CROSS_ACCOUNT_VERSION"] == "4"
    error_message = "Organizational unit grants need cross-account version 3 or later."
  }
  assert {
    condition     = join(",", sort(output.classification_values)) == "confidential,internal,public,restricted"
    error_message = "Changing the classification values revokes access. See ADR 017 before editing."
  }
  assert {
    condition     = output.athena_results_bucket == "acme-athena-results-333333333333-us-east-2-an"
    error_message = "Bucket name does not follow ADR 016."
  }
  assert {
    condition     = aws_iam_role.deploy["wms-shipments"].name == "acme-warehouse-ops-wms-shipments-deploy"
    error_message = "Deploy role name does not follow ADR 016."
  }
  assert {
    condition     = jsondecode(aws_iam_role.deploy["wms-shipments"].assume_role_policy).Statement[0].Condition.ArnEquals["aws:PrincipalArn"] == "arn:aws:iam::222222222222:role/acme-warehouse-ops-wms-shipments-deploy"
    error_message = "Only the same-named platform role may assume a deploy role."
  }
  assert {
    condition     = jsondecode(aws_iam_role.grants.assume_role_policy).Statement[0].Condition.ArnEquals["aws:PrincipalArn"] == "arn:aws:iam::222222222222:role/acme-shared-grants"
    error_message = "Only the platform grants role may assume the grants role."
  }
  assert {
    condition = alltrue([
      for a in jsondecode(aws_iam_role_policy.grants.policy).Statement[0].Action :
      !contains(["lakeformation:*", "lakeformation:PutDataLakeSettings", "lakeformation:CreateLFTag", "lakeformation:UpdateLFTag", "lakeformation:DeleteLFTag"], a)
    ])
    error_message = "The grants role must not change lake settings or tag definitions."
  }
  assert {
    condition     = length(aws_iam_role_policy_attachment.deploy) == 0
    error_message = "Deploy roles get no IAM policies unless they are passed in."
  }
}

run "global_namespace_where_regional_is_unavailable" {
  command = plan

  override_data {
    target          = module.athena_results.data.aws_region.current
    values          = { region = "me-central-1" }
    override_during = plan
  }

  assert {
    condition     = output.athena_results_bucket == "acme-athena-results-333333333333"
    error_message = "me-central-1 needs the global namespace fallback."
  }
}

run "refuses_to_lock_out_the_caller" {
  command = plan

  variables {
    lake_admin_role_arns = ["arn:aws:iam::333333333333:role/someone-else"]
  }

  expect_failures = [terraform_data.preconditions]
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

run "refuses_environment_tag_mismatch" {
  command = plan

  variables {
    environment = "prod"
  }

  expect_failures = [terraform_data.preconditions]
}

run "refuses_reserved_domain" {
  command = plan

  variables {
    domain = "platform"
  }

  expect_failures = [var.domain]
}
