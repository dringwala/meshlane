# ADR 018: GitHub Actions deploys the foundation, as the admin role in each account

- Status: Accepted
- Date: 2026-12-05

## Context

The account baselines in `platform/foundation` must be applied to every account of each environment: the platform, governance and domain accounts ([ADR 014](014-separate-dev-prod-accounts.md)). Applying them by hand from a laptop is slow, leaves no record and drifts between environments. The Phase 0 exit gate also needs them applied to sandbox accounts.

The baselines change Lake Formation administrators, IAM roles and S3 settings, so whatever applies them needs administrator rights in every account. This repository is public, and its workflow logs are too.

## Decision

A workflow in this repository, `foundation-cd`, plans and applies the baselines.

- **Identity.** The `shared-platform` baseline creates `<org>-shared-foundation-deploy` in the platform account. Like the product deploy roles, it trusts GitHub OIDC tokens from one repository and one GitHub environment only. Apart from its own state under `platform/foundation/` in the state bucket, it can do nothing except assume `<org>-shared-admin` in the environment's accounts. Each account's admin role must trust it.
- **Order.** The platform account first, then governance, then each domain, in one job.
- **When.** A merge to `main` that touches the foundation applies to dev. A manual run plans, or plans and applies, for dev or prod. Prod's GitHub environment requires reviewers.
- **Configuration.** One JSON file per environment names the accounts, domains and products. It is stored as the `FOUNDATION_CONFIG` secret of that GitHub environment, not committed. A secret is used rather than a variable because a step's log shows its plain environment values. The workflow also masks each account ID.
- **Bootstrap.** The state bucket, the OIDC provider and the foundation role are created by the first apply of the platform account, so that one apply is run by hand with local state, then moved into the bucket.
- **Opt-in.** The workflow does nothing unless the repository variable `FOUNDATION_CD_ENABLED` is `true`, so forks and adopters do not get failing runs.

Sandbox accounts are a dev environment: they use `environment = "dev"`. No third environment value is added to [ADR 016](016-naming-and-tagging.md).

## Consequences

Every change to the baselines is applied the same way and recorded in a workflow run, and dev cannot drift from `main`.

Anyone who can run a workflow in the `dev` or `prod` GitHub environment can act as administrator in all of that environment's accounts. Both environments must therefore allow deployments from `main` only, and prod must require reviewers. A branch that edits the workflow cannot use the role unless the environment allows that branch.

The pipeline applies the platform baseline, which holds the pipeline's own role. A bad change to that role can lock the pipeline out, and it is then repaired by hand with the admin role.

Plans do not run on pull requests: the role trusts only the `dev` and `prod` environments ([open question 18](../open-questions.md)). Until that is solved, review the plan from a manual run before merging a risky change.

Without committed lock files, a new provider release within the version constraints reaches the next run with no change in this repository.
