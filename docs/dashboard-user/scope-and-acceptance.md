# Scope & acceptance

> Part of the [dashboard-user](README.md) docs. Prev: [resilience-design.md](resilience-design.md).

## Explicitly out of scope

- **Removing the technical account entirely.** Several `cloud_admin.*` calls are
  inherently cross-scope (reverse lookup, RBAC/network backup, role assignment) and cannot
  run on a user token — see [cloud-admin-call-sites.md](cloud-admin-call-sites.md). Elektra
  will still *want* a technical identity for the elevated features — this issue only
  ensures those features **degrade** instead of taking everything down.
- Changing Helm/deployment or making app-credentials mandatory.

## Acceptance criteria

With `MONSOON_OPENSTACK_AUTH_API_PASSWORD` set to a wrong value (and no `APP_CRED_*`):

1. A user can **log in**.
2. The landing page and navigation render (no 500 from `current_user` or scope
   resolution) for domains/projects already in `FriendlyIdEntry`.
3. Core per-service pages that run on the user's own token work (compute, networking list
   views, block storage, etc.).
4. Elevated features (user/group autocomplete, approver lists, role grants, cross-scope
   lookup) **fail gracefully** — empty result or a clear inline error, never an unhandled
   500 / blank page.
5. No code path calls `service_user.identity.…` without a null-safe guard or a user-token
   alternative.

## Files expected to change

Core:
`app/controllers/concerns/current_user_wrapper.rb`,
`app/controllers/concerns/services.rb` (null-safe `service_user`),
`app/controllers/scope_controller.rb` + `app/services/dashboard/rescoping_service.rb`
(+ possibly a `ScopeHandler` concern), `app/helpers/view_helper.rb`,
`app/controllers/cache_controller.rb`, `lib/core/api_client_manager.rb`.

Plugins: `identity` (domains, projects, groups, restricted_roles, wizards), `inquiry`,
`image`, `key_manager`, `networking`, `dns_service`.

Tests: controller specs asserting graceful behaviour when `service_user` is nil (new),
`spec/controllers/dashboard_controller_spec.rb`, `spec/spec_helper.rb`.

Docs/skills: `skills/api-clients/SKILL.md`, `skills/authentication/SKILL.md`, and this
`docs/dashboard-user/` set.
