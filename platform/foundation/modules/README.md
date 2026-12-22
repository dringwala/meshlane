# platform/foundation/modules

Shared pieces used by the account baselines.

| Module | Does |
| --- | --- |
| [`labels`](labels/) | Builds the cost tags of [ADR 016](../../../docs/adr/016-naming-and-tagging.md) for the provider's `default_tags` |
| [`secure-bucket`](secure-bucket/) | A bucket with the standard name, KMS encryption, no public access and TLS only |
| [`classification-tag`](classification-tag/) | The one definition of the `classification` LF-tag ([ADR 017](../../../docs/adr/017-per-domain-catalog-and-lf-tags.md)) |
| [`foundation-config`](foundation-config/) | Reads one environment's configuration file into each baseline's inputs, for the [roots](../roots/) ([ADR 018](../../../docs/adr/018-foundation-deployment-pipeline.md)) |
