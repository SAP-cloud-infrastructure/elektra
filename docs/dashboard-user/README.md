# The Dashboard (Service) User

This directory documents Elektra's **technical "dashboard" user** — what it is, every
place it is used, and the plan to make Elektra resilient when it is unavailable.

It backs GitHub issue
[#2271](https://github.com/SAP-cloud-infrastructure/elektra/issues/2271)
*([EPIC](auth): keep login and core features working when the dashboard (service) user
is unavailable)* and replaces the earlier single-file `docs/remove-service-user/deepdive.md`.

## Read in this order

| Happen | What it covers |
| --- | --- |
| [what-is-the-dashboard-user.md](what-is-the-dashboard-user.md) | The three env vars, the two API-client tiers (`service_user` / `cloud_admin`), and the key fact that **both tiers share one credential**. |
| [service-user-call-sites.md](service-user-call-sites.md) | The 17 `service_user.identity.*` call sites and how each should be triaged (user token vs. null-safe degrade). |
| [cloud-admin-call-sites.md](cloud-admin-call-sites.md) | The ~50 `cloud_admin.*` cross-scope call sites across 9 plugins — the genuinely elevated operations that still need a technical identity. |
| [resilience-design.md](resilience-design.md) | The two hard blockers that take Elektra down today, the guiding fix principle, and the `andypf-service-user` prior art. |
| [scope-and-acceptance.md](scope-and-acceptance.md) | What is explicitly out of scope, the acceptance criteria, and the files expected to change. |

## In one sentence

> Elektra's **login and core functions must keep working even when the
> dashboard/technical user is unavailable** — wrong credentials, rotated password,
> Keystone hiccup, or env vars unset. Only the *elevated* features (cross-scope lookups,
> role grants, approver lists) may degrade. Fully removing the technical account is a
> **separate, later** concern — see [scope-and-acceptance.md](scope-and-acceptance.md).
