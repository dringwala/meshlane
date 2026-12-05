# platform/foundation

Account baselines for one environment. Dev and prod each have a complete, separate set of accounts ([ADR 014](../../docs/adr/014-separate-dev-prod-accounts.md)), so you apply everything here once per environment. The whole mesh runs in one region ([ADR 015](../../docs/adr/015-single-region.md)).

> **Status: not yet applied to a real AWS account.** The modules pass `terraform validate` and tests against a mocked provider. See [Not verified](#not-verified).

## Modules

| Module | Apply to | Creates |
| --- | --- | --- |
| [`shared-platform`](shared-platform/) | Platform account | Terraform state bucket, KMS key, GitHub OIDC provider, product deploy roles, grants role |
| [`domain`](domain/) | Each domain account | KMS key, Lake Formation settings, `classification` LF-tag, Athena results bucket, Lake Formation data access role, grants role, product deploy roles |
| [`governance`](governance/) | Governance account | KMS key. It holds no Glue catalog ([ADR 017](../../docs/adr/017-per-domain-catalog-and-lf-tags.md)); the business catalog is a separate module |

All three also block S3 public access for the account. Shared pieces are in [`modules/`](modules/), and [`examples/`](examples/) has a runnable root for each baseline with placeholder values.

MWAA is in [`platform/orchestration`](../orchestration/). Per-product buckets, databases and IAM permissions come with the port modules.

## Before you start

The blueprint assumes an AWS Organization ([ADR 001](../../docs/adr/001-existing-aws-organization.md)). You also need:

1. **An admin role named `<org>-shared-admin` in every account**, which Terraform runs as. In domain accounts it becomes a Lake Formation administrator.
2. **New domain accounts.** Clearing the Lake Formation defaults affects only databases and tables created afterwards. Existing ones keep their `IAMAllowedPrincipals` grants.
3. **Sharing with AWS Organizations enabled in AWS RAM**, from the management account.
4. **Separate organizational units for dev and prod**, so automatic grants cannot cross environments.
5. **The service control policy** in [`scp/protect-lake-formation.json`](scp/protect-lake-formation.json), with `ORG` replaced by your prefix, attached to the domain accounts' OUs. Create the admin role first. Without it, an administrator of a domain account can change classifications.
6. **Cost allocation tags** activated for the four `meshlane:` tags.

## Apply order

1. **Platform account.** The state bucket does not exist yet, so apply with local state, then add the `s3` backend and run `terraform init -migrate-state`.
2. **Domain accounts**, then the governance account. Keep their state in the platform account's bucket; the backend therefore needs platform-account credentials, separate from the provider's.

```bash
terraform -chdir=platform/foundation/examples/domain init
```

```bash
terraform -chdir=platform/foundation/examples/domain plan -var-file=example.tfvars
```

Pass each module the provider `default_tags` from [`modules/labels`](modules/labels/); the baselines refuse to plan without them. Set `allowed_account_ids` on the provider, as the examples do.

### GitHub subject prefix

Deploy roles trust one repository and one GitHub environment. Get each repository's prefix from GitHub rather than writing it by hand: repositories created after 15 July 2026 include numeric IDs (`repo:owner@123/name@456`), and a name-only trust policy rejects their tokens.

```bash
gh api repos/OWNER/REPO/actions/oidc/customization/sub --jq .sub_claim_prefix
```

A job can assume the role only when it runs in the GitHub environment `dev` or `prod`. Pull request runs cannot, so planning on pull requests needs a read-only role that does not exist yet ([open question 18](../../docs/open-questions.md)). Protect the `prod` environment with required reviewers.

## Tear down

The `classification` tag has `prevent_destroy`, because deleting it silently removes access. To destroy a domain baseline on purpose, remove the tag from state first, then delete it by hand:

```bash
terraform state rm module.baseline.module.classification_tag.aws_lakeformation_lf_tag.classification
```

Destroying the Lake Formation settings also resets the cross-account version to 1. The state bucket is versioned and must be emptied before it can be deleted.

## Test

No AWS account or credentials are needed:

```bash
terraform -chdir=platform/foundation/domain init -backend=false
```

```bash
terraform -chdir=platform/foundation/domain test
```

## Not verified

These need the sandbox accounts in the Phase 0 exit gate:

- That the baselines apply cleanly at all.
- That a deploy role's state permissions are enough for a product's **first** `terraform init`. It may list only its own prefix, and S3 can answer "forbidden" rather than "not found" for a state file that does not exist yet.
- S3 account regional namespace buckets through Terraform, which has a [reported problem](https://github.com/hashicorp/terraform-provider-aws/issues/47077).
- Whether cross-account LF-tag grants need the Glue resource policy. AWS pages disagree; it is created by default (`manage_catalog_resource_policy`) and **replaces any existing Glue resource policy**.
- That the service control policy blocks what it should and nothing the pipelines need.
- That consumers can decrypt product data through Lake Formation credential vending without grants on the KMS keys.
- How long a tag change takes to affect access.

- **Phase:** 0
- **Decisions:** [ADR 001](../../docs/adr/001-existing-aws-organization.md), [013](../../docs/adr/013-glue-lake-formation-technical-layer.md), [014](../../docs/adr/014-separate-dev-prod-accounts.md), [015](../../docs/adr/015-single-region.md), [016](../../docs/adr/016-naming-and-tagging.md), [017](../../docs/adr/017-per-domain-catalog-and-lf-tags.md)
