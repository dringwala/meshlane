variables {
  domain      = "warehouse-ops"
  environment = "dev"
  cost_center = "WH-OPS"
}

run "required_tags" {
  command = plan

  assert {
    condition     = alltrue([for k in ["meshlane:domain", "meshlane:product", "meshlane:cost-center", "meshlane:environment"] : contains(keys(output.tags), k)])
    error_message = "All four required tags must be present (ADR 016)."
  }
  assert {
    condition     = output.tags["meshlane:product"] == "shared"
    error_message = "Resources not owned by a product are tagged shared."
  }
}

run "refuses_unknown_environment" {
  command = plan

  variables {
    environment = "staging"
  }

  expect_failures = [var.environment]
}

run "refuses_cost_center_with_space" {
  command = plan

  variables {
    cost_center = "WH OPS"
  }

  expect_failures = [var.cost_center]
}
