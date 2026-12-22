# Baseline for the shared platform account of one environment: Terraform state,
# GitHub OIDC and the deploy roles. MWAA is in platform/orchestration.
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_default_tags" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  required_tags = ["meshlane:domain", "meshlane:product", "meshlane:cost-center", "meshlane:environment"]
  oidc_host     = "token.actions.githubusercontent.com"
  oidc_arn      = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : var.existing_oidc_provider_arn

  products = {
    for p in var.products : "${p.domain}/${p.product}" => merge(p, {
      role_name = "${var.org}-${p.domain}-${p.product}-deploy"
    })
  }
  grants_role_name     = "${var.org}-shared-grants"
  foundation_role_name = "${var.org}-shared-foundation-deploy"

  # "platform" is a reserved domain name, so no product's state key starts
  # with it (ADR 016).
  foundation_state_prefix = "platform/foundation"
}

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = alltrue([for k in local.required_tags : contains(keys(data.aws_default_tags.current.tags), k)])
      error_message = "Set the provider's default_tags from the labels module (ADR 016)."
    }
    precondition {
      condition     = lookup(data.aws_default_tags.current.tags, "meshlane:environment", "") == var.environment
      error_message = "The meshlane:environment default tag does not match var.environment."
    }
    precondition {
      condition     = var.create_oidc_provider || var.existing_oidc_provider_arn != null
      error_message = "Set existing_oidc_provider_arn when create_oidc_provider is false."
    }
    precondition {
      # The pipeline applies this baseline too; without its own account it
      # could not update it.
      condition     = var.foundation_subject_prefix == null || contains(var.foundation_account_ids, local.account_id)
      error_message = "foundation_account_ids must include this account when foundation_subject_prefix is set."
    }
  }
}

resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  depends_on = [terraform_data.preconditions]
}

resource "aws_kms_key" "shared" {
  description         = "meshlane shared key for the platform account"
  enable_key_rotation = true

  depends_on = [terraform_data.preconditions]
}

resource "aws_kms_alias" "shared" {
  name          = "alias/${var.org}/shared"
  target_key_id = aws_kms_key.shared.key_id
}

# Versioned so that a bad apply can be recovered. Locking uses the S3 backend's
# lock file (use_lockfile), so no DynamoDB table is needed.
module "state" {
  source = "../modules/secure-bucket"

  org         = var.org
  purpose     = "tfstate"
  kms_key_arn = aws_kms_key.shared.arn
  versioned   = true
}

# An AWS account can hold only one provider per URL.
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"]

  depends_on = [terraform_data.preconditions]
}

# ------------------------------------------------------------ Product deploys

# Only jobs running in the repository's GitHub environment of the same name can
# assume the role. Pull request runs cannot.
resource "aws_iam_role" "deploy" {
  for_each = local.products

  name = each.value.role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = local.oidc_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.oidc_host}:aud" = "sts.amazonaws.com"
          "${local.oidc_host}:sub" = "${each.value.github_subject_prefix}:environment:${var.environment}"
        }
      }
    }]
  })

  tags = {
    "meshlane:domain"  = each.value.domain
    "meshlane:product" = each.value.product
  }
}

resource "aws_iam_role_policy" "deploy" {
  for_each = local.products

  name = "deploy"
  role = aws_iam_role.deploy[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "DeployIntoOwnDomain"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = "arn:${local.partition}:iam::${each.value.domain_account_id}:role/${each.value.role_name}"
      },
      {
        Sid       = "ListOwnState"
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = module.state.arn
        Condition = { StringLike = { "s3:prefix" = "${each.key}/*" } }
      },
      {
        # Covers the state file and its .tflock lock file.
        Sid      = "ReadWriteOwnState"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${module.state.arn}/${each.key}/terraform.tfstate*"
      },
      {
        Sid      = "UseStateKey"
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.shared.arn
      },
    ]
  })
}

# ------------------------------------------------------------ Grants

resource "aws_iam_role" "grants" {
  count = var.governance_subject_prefix == null ? 0 : 1

  name = local.grants_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = local.oidc_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.oidc_host}:aud" = "sts.amazonaws.com"
          "${local.oidc_host}:sub" = "${var.governance_subject_prefix}:environment:${var.environment}"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "grants" {
  count = var.governance_subject_prefix == null ? 0 : 1

  name = "grants"
  role = aws_iam_role.grants[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      length(var.domain_account_ids) == 0 ? [] : [{
        Sid      = "ApplyGrantsInDomains"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = [for id in var.domain_account_ids : "arn:${local.partition}:iam::${id}:role/${local.grants_role_name}"]
      }],
      [
        {
          Sid       = "ListGrantState"
          Effect    = "Allow"
          Action    = "s3:ListBucket"
          Resource  = module.state.arn
          Condition = { StringLike = { "s3:prefix" = "governance/*" } }
        },
        {
          Sid      = "ReadWriteGrantState"
          Effect   = "Allow"
          Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
          Resource = "${module.state.arn}/governance/*"
        },
        {
          Sid      = "UseStateKey"
          Effect   = "Allow"
          Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
          Resource = aws_kms_key.shared.arn
        },
      ],
    )
  })
}

# ------------------------------------------------------------ Foundation deploys

# The pipeline that applies these baselines (ADR 018). Apart from its own state
# it has no permissions: it assumes the admin role in each account, whose trust
# policy must allow it. Like the other roles, it trusts one repository and one
# GitHub environment, so restrict that environment to the main branch.
resource "aws_iam_role" "foundation" {
  count = var.foundation_subject_prefix == null ? 0 : 1

  name = local.foundation_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = local.oidc_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.oidc_host}:aud" = "sts.amazonaws.com"
          "${local.oidc_host}:sub" = "${var.foundation_subject_prefix}:environment:${var.environment}"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "foundation" {
  count = var.foundation_subject_prefix == null ? 0 : 1

  name = "foundation"
  role = aws_iam_role.foundation[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AssumeAdminRoles"
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = [for id in sort(tolist(var.foundation_account_ids)) : "arn:${local.partition}:iam::${id}:role/${var.org}-shared-admin"]
      },
      {
        Sid       = "ListFoundationState"
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = module.state.arn
        Condition = { StringLike = { "s3:prefix" = "${local.foundation_state_prefix}/*" } }
      },
      {
        Sid      = "ReadWriteFoundationState"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${module.state.arn}/${local.foundation_state_prefix}/*"
      },
      {
        Sid      = "UseStateKey"
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.shared.arn
      },
    ]
  })
}
