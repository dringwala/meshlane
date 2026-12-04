# ADR 017: Glue catalog and LF-tags live in each domain account

- Status: Accepted
- Date: 2026-11-29

## Context

The architecture proposal placed the Lake Formation tag ontology in the governance account and tables in domain accounts. AWS does not allow that: "Data Catalog resources created in one account can only be tagged using LF-Tags created in the same account" ([tag considerations](https://docs.aws.amazon.com/lake-formation/latest/dg/lf-tag-considerations.html)).

The alternative was a central Glue catalog in the governance account, with data staying in domain S3. It gives one tag definition and one audit point, but every product deploy and dbt write would reach into the governance account, which becomes a shared bottleneck, and a bad tag change would hit every domain at once.

## Decision

Each domain account owns its Glue databases and tables, its LF-tags and its grants.

- The `classification` tag is defined once, in the foundation's tag module, and created in every domain account, dev and prod.
- Grants are Terraform in the governance repo ([ADR 008](008-tiered-cross-domain-access.md)) and are applied in the producer's account.
- The governance account holds the business catalog, the policy bundle and the grant code. It has no central Glue catalog and enforces nothing itself.

### Safeguards

1. Lake Formation administrators in a domain account are platform-controlled roles only, never the domain team's.
2. A service control policy denies everyone else changes to lake settings and tag definitions. The adopter applies it; the foundation provides an example.
3. Each account is checked for drift on a schedule.
4. CI rejects a classification that is lowered without owner and platform review.
5. Automatic grants of `public` and `internal` data go to the dev or the prod organizational unit, never to the whole organization, which would cross [ADR 014](014-separate-dev-prod-accounts.md).

Safeguards 1, 2 and 5 are part of the foundation or its prerequisites; 3 and 4 arrive with the pipelines and policies.

## Consequences

Domains own their data and keep working if the governance account is unavailable.

Classification control is weaker than with a central catalog: an administrator of a domain account could undo it where the service control policy is not applied. No single place enforces or shows all access. The tag definition is copied per account (eight in the four-domain example), changes roll out account by account and are not atomic, and grant code needs a separate run per producer account.

### Changing tags

AWS does not stop the removal of a tag value or tag that is in use; principals whose access came through it lose that access ([updating](https://docs.aws.amazon.com/lake-formation/latest/dg/TBAC-updating-tags.html), [deleting](https://docs.aws.amazon.com/lake-formation/latest/dg/TBAC-deleting-tags.html)). A tag key cannot be renamed.

| Change | Procedure |
| --- | --- |
| Add a value | Add it in every account, update grants, then tag resources with it |
| Rename a value or the key | Add the new one, grant both, retag, drop the old grant, remove the old one |
| Remove a value | Confirm in every account that nothing uses it, then remove |
| Make a table more restrictive | Tell consumers first, except in an emergency |
| Make a table less restrictive | Owner and platform review |

This supersedes the "LF-tag ontology" in the governance account described by earlier versions of the architecture proposal. It does not change [ADR 013](013-glue-lake-formation-technical-layer.md).
