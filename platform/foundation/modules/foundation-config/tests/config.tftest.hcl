# No provider and no resources: checks how the configuration is read.
variables {
  config = jsondecode(file("../../roots/example.tfvars.json")).config
}

run "example" {
  command = plan

  assert {
    condition     = output.domain == null
    error_message = "No domain is selected unless one is asked for."
  }
  assert {
    condition     = join(",", sort(output.account_ids)) == "111111111111,222222222222,333333333333"
    error_message = "account_ids must list every account of the environment."
  }
  assert {
    condition     = output.products == [{ domain = "warehouse-ops", product = "wms-shipments", domain_account_id = "333333333333", github_subject_prefix = "repo:acme@1/wms-shipments@3" }]
    error_message = "Products are not in the shared-platform baseline's form."
  }
  assert {
    condition     = output.admin_role_name == "acme-shared-admin"
    error_message = "Unexpected admin role name."
  }
}

run "selects_a_domain" {
  command = plan

  variables {
    domain = "warehouse-ops"
  }

  assert {
    condition     = output.domain.name == "warehouse-ops" && output.domain.account_id == "333333333333"
    error_message = "The selected domain is wrong."
  }
}

run "refuses_an_unknown_domain" {
  command = plan

  variables {
    domain = "transport"
  }

  expect_failures = [var.domain]
}

run "refuses_a_shared_account" {
  command = plan

  variables {
    config = merge(jsondecode(file("../../roots/example.tfvars.json")).config, {
      domains = {
        warehouse-ops = { account_id = "222222222222", cost_center = "WH-OPS" }
      }
    })
  }

  expect_failures = [var.config]
}

run "optional_parts_may_be_left_out" {
  command = plan

  variables {
    config = {
      org         = "acme"
      environment = "dev"
      region      = "us-east-2"
      platform    = { account_id = "222222222222", cost_center = "DATA-PLATFORM" }
      governance  = { account_id = "111111111111", cost_center = "DATA-PLATFORM" }
    }
  }

  assert {
    condition     = length(output.products) == 0 && output.foundation_subject_prefix == null
    error_message = "Missing optional parts must default to empty."
  }
}
