# Baseline for one domain account in one environment.
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}
data "aws_default_tags" "current" {}

# The IAM role behind the session running Terraform.
data "aws_iam_session_context" "current" {
  arn = data.aws_caller_identity.current.arn
}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  partition  = data.aws_partition.current.partition

  required_tags     = ["meshlane:domain", "meshlane:product", "meshlane:cost-center", "meshlane:environment"]
  platform_root_arn = "arn:${local.partition}:iam::${var.platform_account_id}:root"
  platform_role_arn = "arn:${local.partition}:iam::${var.platform_account_id}:role"

  grants_role_name = "${var.org}-shared-grants"
  deploy_role_names = {
    for product in var.products : product => "${var.org}-${var.domain}-${product}-deploy"
  }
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
      # Applying these settings replaces the administrator list. Leaving out the
      # role running Terraform would lock it out of the account's catalog.
      condition     = contains(var.lake_admin_role_arns, data.aws_iam_session_context.current.issuer_arn)
      error_message = "lake_admin_role_arns must include the role running Terraform."
    }
  }
}

resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_kms_key" "shared" {
  description         = "meshlane shared key for the ${var.domain} domain"
  enable_key_rotation = true
}

resource "aws_kms_alias" "shared" {
  name          = "alias/${var.org}/shared"
  target_key_id = aws_kms_key.shared.key_id
}

# Results can contain restricted data, so they expire. This bucket is never
# registered with Lake Formation.
module "athena_results" {
  source = "../modules/secure-bucket"

  org               = var.org
  purpose           = "athena-results"
  kms_key_arn       = aws_kms_key.shared.arn
  expire_after_days = var.athena_results_retention_days
}

# ------------------------------------------------------------ Lake Formation

resource "aws_lakeformation_data_lake_settings" "this" {
  # Platform-controlled roles only, never the domain team (ADR 017).
  admins = concat(var.lake_admin_role_arns, [aws_iam_role.grants.arn])

  # No create_*_default_permissions blocks: omitting them clears the defaults,
  # so new databases and tables are not opened to IAMAllowedPrincipals.

  parameters = {
    CROSS_ACCOUNT_VERSION = "4"
  }

  depends_on = [terraform_data.preconditions]
}

module "classification_tag" {
  source = "../modules/classification-tag"

  depends_on = [aws_lakeformation_data_lake_settings.this]
}

# Lets RAM share catalog resources for cross-account LF-tag grants. An account
# has one Glue resource policy: this replaces whatever is there.
resource "aws_glue_resource_policy" "ram_sharing" {
  count         = var.manage_catalog_resource_policy ? 1 : 0
  enable_hybrid = "TRUE"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ram.amazonaws.com" }
      Action    = "glue:ShareResource"
      Resource = [
        "arn:${local.partition}:glue:${local.region}:${local.account_id}:table/*/*",
        "arn:${local.partition}:glue:${local.region}:${local.account_id}:database/*",
        "arn:${local.partition}:glue:${local.region}:${local.account_id}:catalog",
      ]
    }]
  })
}

# Role Lake Formation uses to read and write registered product data locations.
resource "aws_iam_role" "lakeformation" {
  name = "${var.org}-shared-lakeformation"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lakeformation.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = { StringEquals = { "aws:SourceAccount" = local.account_id } }
    }]
  })
}

resource "aws_iam_role_policy" "lakeformation" {
  name = "product-data"
  role = aws_iam_role.lakeformation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ListProductDataBuckets"
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = "arn:${local.partition}:s3:::${var.org}-*-data-${local.account_id}-*"
      },
      {
        # Data buckets only. Raw buckets are never an output port.
        Sid      = "ReadWriteProductData"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "arn:${local.partition}:s3:::${var.org}-*-data-${local.account_id}-*/*"
      },
      {
        Sid      = "UseMeshlaneKeys"
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
        Resource = "arn:${local.partition}:kms:${local.region}:${local.account_id}:key/*"
        Condition = {
          "ForAnyValue:StringLike" = { "kms:ResourceAliases" = "alias/${var.org}/*" }
        }
      },
    ]
  })
}

# ------------------------------------------------------------ Grants

# Assumed by the governance repo's pipeline to apply access grants here.
# Trust is on the account plus an exact role ARN, so the platform role does not
# have to exist before this account is applied.
resource "aws_iam_role" "grants" {
  name = local.grants_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = local.platform_root_arn }
      Action    = "sts:AssumeRole"
      Condition = { ArnEquals = { "aws:PrincipalArn" = "${local.platform_role_arn}/${local.grants_role_name}" } }
    }]
  })
}

# It is a Lake Formation administrator, so its IAM policy is what limits it:
# no changes to lake settings or tag definitions.
resource "aws_iam_role_policy" "grants" {
  name = "grant-access"
  role = aws_iam_role.grants.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "lakeformation:GrantPermissions",
        "lakeformation:RevokePermissions",
        "lakeformation:BatchGrantPermissions",
        "lakeformation:BatchRevokePermissions",
        "lakeformation:ListPermissions",
        "lakeformation:GetDataLakeSettings",
        "lakeformation:GetLFTag",
        "lakeformation:ListLFTags",
        "lakeformation:GetResourceLFTags",
        "lakeformation:SearchDatabasesByLFTags",
        "lakeformation:SearchTablesByLFTags",
        "glue:GetCatalog",
        "glue:GetDatabase",
        "glue:GetDatabases",
        "glue:GetTable",
        "glue:GetTables",
        "ram:CreateResourceShare",
        "ram:AssociateResourceShare",
        "ram:DisassociateResourceShare",
        "ram:DeleteResourceShare",
        "ram:GetResourceShares",
        "ram:GetResourceShareAssociations",
        "organizations:DescribeOrganization",
        "organizations:DescribeOrganizationalUnit",
      ]
      Resource = "*"
    }]
  })
}

# ------------------------------------------------------------ Product deploys

# One role per product, assumed by the same-named role in the platform account.
resource "aws_iam_role" "deploy" {
  for_each = local.deploy_role_names

  name                 = each.value
  permissions_boundary = var.product_permissions_boundary_arn

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = local.platform_root_arn }
      Action    = "sts:AssumeRole"
      Condition = { ArnEquals = { "aws:PrincipalArn" = "${local.platform_role_arn}/${each.value}" } }
    }]
  })

  tags = {
    "meshlane:product" = each.key
  }
}

# IAM permissions come from the port modules, which do not exist yet.
resource "aws_iam_role_policy_attachment" "deploy" {
  for_each = {
    for pair in setproduct(var.products, var.product_deploy_policy_arns) :
    "${pair[0]}|${pair[1]}" => { product = pair[0], policy_arn = pair[1] }
  }

  role       = aws_iam_role.deploy[each.value.product].name
  policy_arn = each.value.policy_arn
}

resource "aws_lakeformation_permissions" "deploy_create_database" {
  for_each = local.deploy_role_names

  principal        = aws_iam_role.deploy[each.key].arn
  permissions      = ["CREATE_DATABASE"]
  catalog_resource = true

  depends_on = [aws_lakeformation_data_lake_settings.this]
}

# Products set the classification of their own tables from their contracts.
resource "aws_lakeformation_permissions" "deploy_classify" {
  for_each = local.deploy_role_names

  principal   = aws_iam_role.deploy[each.key].arn
  permissions = ["ASSOCIATE", "DESCRIBE"]

  lf_tag {
    key    = module.classification_tag.key
    values = module.classification_tag.values
  }
}
