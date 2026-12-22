# Architecture decision records

| ADR | Title | Status |
| --- | --- | --- |
| [001](001-existing-aws-organization.md) | Assume an existing AWS Organization | Accepted |
| [002](002-repo-per-data-product.md) | One repository per data product | Accepted |
| [003](003-self-managed-iceberg.md) | Self-managed Apache Iceberg on S3 general-purpose buckets | Accepted |
| [004](004-kinesis-first-streaming.md) | Kinesis Data Streams first for streaming ports | Accepted |
| [005](005-mwaa-orchestration.md) | MWAA (managed Apache Airflow) for orchestration | Accepted (amended) |
| [006](006-file-and-api-extracts-only.md) | Vendor sources arrive as file and API extracts only | Accepted |
| [007](007-classification-tiers.md) | Classification tiers with column masking for PII | Accepted |
| [008](008-tiered-cross-domain-access.md) | Tiered cross-domain access | Accepted |
| [009](009-datahub-first-catalog.md) | DataHub as the first business catalog adapter | Accepted |
| [010](010-cli-first-developer-experience.md) | CLI-first developer experience | Accepted |
| [011](011-apache-2-license.md) | Apache License 2.0 | Accepted |
| [012](012-bitol-odps-odcs.md) | Bitol ODPS and ODCS for descriptors and contracts | Accepted |
| [013](013-glue-lake-formation-technical-layer.md) | Glue Data Catalog and Lake Formation as the technical layer | Accepted |
| [014](014-separate-dev-prod-accounts.md) | Separate dev and prod accounts | Accepted |
| [015](015-single-region.md) | Single AWS region in v1 | Accepted |
| [016](016-naming-and-tagging.md) | Naming and tagging conventions | Accepted |
| [017](017-per-domain-catalog-and-lf-tags.md) | Glue catalog and LF-tags live in each domain account | Accepted |
| [018](018-foundation-deployment-pipeline.md) | GitHub Actions deploys the foundation, as the admin role in each account | Accepted |

New ADRs use the next number and the same Context / Decision / Consequences sections.
