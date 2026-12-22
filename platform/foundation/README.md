# platform/foundation

Account baselines for one environment. Dev and prod each have a complete, separate set of accounts ([ADR 014](../../docs/adr/014-separate-dev-prod-accounts.md)), so you apply everything here once per environment. The whole mesh runs in one region ([ADR 015](../../docs/adr/015-single-region.md)). Sandbox accounts are a dev environment.

> **Status: not yet applied to a real AWS account.** The modules and roots pass `terraform validate` and tests against a mocked provider. See [Not verified](#not-verified).

## Modules

| Module | Apply to | Creates |
| --- | --- | --- |
| [`shared-platform`](shared-platform/) | Platform account | Terraform state bucket, KMS key, GitHub OIDC provider, product deploy roles, grants role, foundation deploy role |
| [`domain`](domain/) | Each domain account | KMS key, Lake Formation settings, `classification` LF-tag, Athena results bucket, Lake Formation data access role, grants role, product deploy roles |
| [`governance`](governance/) | Governance account | KMS key. It holds no Glue catalog ([ADR 017](../../docs/adr/017-per-domain-catalog-and-lf-tags.md)); the business catalog is a separate module |

All three also block S3 public access for the account. Shared pieces are in [`modules/`](modules/).

[`roots/`](roots/) has one root configuration per baseline. All three read the same configuration file, and each assumes `<org>-shared-admin` in its own account. The [`foundation-cd`](../../.github/workflows/foundation-cd.yml) workflow applies them ([ADR 018](../../docs/adr/018-foundation-deployment-pipeline.md)).

MWAA is in [`platform/orchestration`](../orchestration/). Per-product buckets, databases and IAM permissions come with the port modules.

## Before you start

The blueprint assumes an AWS Organization ([ADR 001](../../docs/adr/001-existing-aws-organization.md)). You also need:

1. **An admin role named `<org>-shared-admin` in every account**, which Terraform runs as. In domain accounts it becomes a Lake Formation administrator. Your own credentials must be allowed to assume it in the platform account, for the [bootstrap](#bootstrap-the-platform-account).
2. **New domain accounts.** Clearing the Lake Formation defaults affects only databases and tables created afterwards. Existing ones keep their `IAMAllowedPrincipals` grants.
3. **Sharing with AWS Organizations enabled in AWS RAM**, from the management account.
4. **Separate organizational units for dev and prod**, so automatic grants cannot cross environments.
5. **The service control policy** in [`scp/protect-lake-formation.json`](scp/protect-lake-formation.json), with `ORG` replaced by your prefix, attached to the domain accounts' OUs. Create the admin role first. Without it, an administrator of a domain account can change classifications.
6. **Cost allocation tags** activated for the four `meshlane:` tags.

## Configuration

One JSON file per environment describes its accounts, domains and products. Copy [`roots/example.tfvars.json`](roots/example.tfvars.json) and fill it in. Keep the copy outside this repository: it holds account IDs, and git ignores `*.tfvars.json` files other than the example.

- `foundation_subject_prefix` is this repository's [GitHub subject prefix](#github-subject-prefix). Leave it out to create no foundation deploy role.
- `governance.subject_prefix` is the governance repository's prefix, for the grants role.
- Each product's `subject_prefix` is its repository's prefix, for its deploy role.

The pipeline keeps state in the platform account's bucket, under `platform/foundation/`: one key for the platform, one for governance and one per domain.

## Bootstrap the platform account

The pipeline needs the state bucket, the OIDC provider and its own role, and the platform baseline creates all three. So apply it once by hand, with local state, then move the state into the bucket. Run these from the repository root with credentials for the platform account:

```bash
printf 'terraform {\n  backend "local" {}\n}\n' > platform/foundation/roots/shared-platform/backend_override.tf
```

```bash
terraform -chdir=platform/foundation/roots/shared-platform init
```

```bash
terraform -chdir=platform/foundation/roots/shared-platform apply -var-file=/absolute/path/to/dev.tfvars.json
```

Note the `state_bucket` output, then remove the override and migrate:

```bash
rm platform/foundation/roots/shared-platform/backend_override.tf
```

```bash
terraform -chdir=platform/foundation/roots/shared-platform init -migrate-state -backend-config=bucket=STATE_BUCKET -backend-config=key=platform/foundation/shared-platform/terraform.tfstate -backend-config=region=REGION
```

Once the migration has succeeded, delete the local `terraform.tfstate` files in that directory.

## Deploy with the pipeline

After the bootstrap:

1. **Let the foundation role assume each admin role.** Add this statement to the trust policy of `<org>-shared-admin` in every account of the environment, the platform account included. It names the platform account as principal, so it can be added before the role exists:

   ```json
   {
     "Effect": "Allow",
     "Principal": { "AWS": "arn:aws:iam::PLATFORM_ACCOUNT_ID:root" },
     "Action": "sts:AssumeRole",
     "Condition": {
       "ArnEquals": { "aws:PrincipalArn": "arn:aws:iam::PLATFORM_ACCOUNT_ID:role/ORG-shared-foundation-deploy" }
     }
   }
   ```

2. **Create the GitHub environment** (`dev`, and later `prod`) in the repository settings. Under deployment branches, allow `main` only. This is what stops another branch from using the role. Give `prod` required reviewers.
3. **Store the configuration** as the environment's `FOUNDATION_CONFIG` secret. It is a secret, not a variable, because this repository's workflow logs are public:

   ```bash
   gh secret set FOUNDATION_CONFIG --env dev < /absolute/path/to/dev.tfvars.json
   ```

4. **Turn the workflow on:**

   ```bash
   gh variable set FOUNDATION_CD_ENABLED --body true
   ```

5. **Plan, then apply.** Run the workflow by hand and read the plan before the first apply:

   ```bash
   gh workflow run foundation-cd.yml -f environment=dev -f apply=false
   ```

   ```bash
   gh workflow run foundation-cd.yml -f environment=dev -f apply=true
   ```

From then on, every merge to `main` that touches `platform/foundation` applies to dev. Prod is applied only by a manual run. To change the configuration, update the secret and run the workflow.

The workflow runs [`.github/scripts/foundation-deploy.sh`](../../.github/scripts/foundation-deploy.sh), which you can also run yourself with credentials for the platform account. Pass `plan` or `apply` and the configuration file.

Pass each baseline the provider `default_tags` from [`modules/labels`](modules/labels/); the baselines refuse to plan without them. The roots do this, and set `allowed_account_ids` on the provider.

### GitHub subject prefix

Deploy roles trust one repository and one GitHub environment. Get each repository's prefix from GitHub rather than writing it by hand: repositories created after 15 July 2026 include numeric IDs (`repo:owner@123/name@456`), and a name-only trust policy rejects their tokens.

```bash
gh api repos/OWNER/REPO/actions/oidc/customization/sub --jq .sub_claim_prefix
```

A job can assume the role only when it runs in the GitHub environment `dev` or `prod`. Pull request runs cannot, so planning on pull requests needs a read-only role that does not exist yet ([open question 18](../../docs/open-questions.md)). Protect the `prod` environment with required reviewers.

## Tear down

The `classification` tag has `prevent_destroy`, because deleting it silently removes access. To destroy a domain baseline on purpose, remove the tag from that domain's state first, then delete it by hand:

```bash
terraform -chdir=platform/foundation/roots/domain state rm module.baseline.module.classification_tag.aws_lakeformation_lf_tag.classification
```

Destroying the Lake Formation settings also resets the cross-account version to 1. Destroy the platform baseline last: it holds the state bucket and the pipeline's role. The state bucket is versioned and must be emptied before it can be deleted.

## Test

No AWS account or credentials are needed:

```bash
terraform -chdir=platform/foundation/domain init -backend=false
```

```bash
terraform -chdir=platform/foundation/domain test
```

The same works for `shared-platform`, `governance`, `modules/labels`, `modules/foundation-config` and each directory in `roots/`. The roots' tests plan them with the example configuration.

## Not verified

These need the sandbox accounts in the Phase 0 exit gate:

- That the baselines apply cleanly at all.
- That a deploy role's state permissions are enough for a product's **first** `terraform init`. It may list only its own prefix, and S3 can answer "forbidden" rather than "not found" for a state file that does not exist yet. The foundation role has the same limit on `platform/foundation/`.
- That the pipeline reaches each account: the foundation role assuming the admin roles, and the S3 backend using the foundation role's credentials while the provider uses the admin role's.
- That state objects are encrypted with the shared KMS key. The roots leave out the backend's `encrypt` setting so that the bucket's default encryption applies.
- S3 account regional namespace buckets through Terraform, which has a [reported problem](https://github.com/hashicorp/terraform-provider-aws/issues/47077).
- Whether cross-account LF-tag grants need the Glue resource policy. AWS pages disagree; it is created by default (`manage_catalog_resource_policy`) and **replaces any existing Glue resource policy**.
- That the service control policy blocks what it should and nothing the pipelines need.
- That consumers can decrypt product data through Lake Formation credential vending without grants on the KMS keys.
- How long a tag change takes to affect access.

- **Phase:** 0
- **Decisions:** [ADR 001](../../docs/adr/001-existing-aws-organization.md), [013](../../docs/adr/013-glue-lake-formation-technical-layer.md), [014](../../docs/adr/014-separate-dev-prod-accounts.md), [015](../../docs/adr/015-single-region.md), [016](../../docs/adr/016-naming-and-tagging.md), [017](../../docs/adr/017-per-domain-catalog-and-lf-tags.md), [018](../../docs/adr/018-foundation-deployment-pipeline.md)
