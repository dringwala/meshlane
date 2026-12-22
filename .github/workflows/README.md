# .github/workflows

Reusable workflows called by product repos (validate, build, test, plan, deploy, publish). Pinned by tag, e.g. `@v1`. This repository's own CI and deployment workflows also live here.

- **Phase:** 1
- **Decisions:** [ADR 002](../../docs/adr/002-repo-per-data-product.md)

## This repository's CI

[`repo-ci.yml`](repo-ci.yml) runs on every pull request and on pushes to `main`. It is not a reusable workflow.

| Job | Checks |
| --- | --- |
| `docs` | Relative links resolve; the architecture YAML examples match the validated example files |
| `schemas` | Vendored schema checksums; extension schemas are valid JSON Schema; example descriptor and all example contracts validate ([`validate.py`](../../docs/spikes/oq-03-odps-odcs-validation/validate.py)); `datacontract lint` |
| `terraform` | Formatting; validate and mocked-provider tests for the foundation modules and roots; service control policy is valid JSON; `shellcheck` on the scripts |

Contracts are gated by schema validation, because `datacontract lint` accepts some invalid files. Actions are pinned to commit SHAs, Python dependencies are locked in `uv.lock`, and the job token is read-only.

## Foundation deployment

[`foundation-cd.yml`](foundation-cd.yml) applies the account baselines ([ADR 018](../../docs/adr/018-foundation-deployment-pipeline.md)). A merge to `main` that touches `platform/foundation` applies to dev; a manual run plans, or plans and applies, for dev or prod. It reads the environment's configuration from the `FOUNDATION_CONFIG` secret, signs in through GitHub OIDC as `<org>-shared-foundation-deploy` and runs [`foundation-deploy.sh`](../scripts/foundation-deploy.sh). It does nothing until the repository variable `FOUNDATION_CD_ENABLED` is `true`. Setup is in [platform/foundation](../../platform/foundation/README.md#deploy-with-the-pipeline).

> Reusable workflows for product repos: not started. See [architecture proposal](../../docs/architecture.md).
