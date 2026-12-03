# `service_user` call sites

> Part of the [dashboard-user](README.md) docs. Prev: [what-is-the-dashboard-user.md](what-is-the-dashboard-user.md) · Next: [cloud-admin-call-sites.md](cloud-admin-call-sites.md).

Source: `grep -rn --include='*.rb' 'service_user\b'` over `app/` + `plugins/` (specs and
the `service_user_id/_domain/_password` config accessors excluded). **17 call sites**,
all go through `.identity`. These are the sites issue
[#2271](https://github.com/SAP-cloud-infrastructure/elektra/issues/2271) targets — the
fixes are described in [resilience-design.md](resilience-design.md).

## Move to the user's own token (no elevation actually required)

A user is always allowed to read **their own** record / the scope they are navigating
into. These should run on `services` (the user token), with a null-safe fallback.

| Location | Call | Action |
| --- | --- | --- |
| `app/controllers/concerns/current_user_wrapper.rb:30` | `find_user(current_user.id)` | → `services` (user reads own record). **Blocker 1.** |
| `app/controllers/scope_controller.rb:32` + `app/services/dashboard/rescoping_service.rb` | domain/project friendly-id | → `FriendlyIdEntry` + user token; service user only as null-safe fallback. **Blocker 2.** |
| `app/helpers/view_helper.rb:70` | `find_domain(domain)` | user is scoped into this domain → `services`, else null-safe. |
| `plugins/identity/.../domains_controller.rb:14` | `find_domain(@scoped_domain_id)` | user is scoped here → `services`. |
| `plugins/identity/.../restricted_roles.rb:15` | `identity.roles` | readable by scoped user → `services`, null-safe. |
| `plugins/identity/.../projects_controller.rb:51,78` | `new_project` / `find_project` | project-admin rights the user has anyway → `services`; else clear error. |
| `plugins/networking/.../networks/access_controller.rb:15` | `cached_user_projects(current_user.id, …)` | user listing **their own** projects → `services`. |

## Keep elevated, but make null-safe (degrade, don't crash)

These need rights a normal user may lack. They must **not** 500 when the service user is
down — return empty / skip / clear message.

| Location | Call | Degraded behaviour |
| --- | --- | --- |
| `plugins/identity/.../domains/create_wizard_controller.rb:97` | grant admin/member/… roles | Clear "could not assign roles" error, not a crash. |
| `plugins/inquiry/.../inquiries_controller.rb:70` | `list_scope_admins` | No approvers resolvable → explicit error on that form. |
| `plugins/identity/.../projects/request_wizard_controller.rb:37` | `list_scope_resource_admins` | Same. |
| `plugins/identity/.../domains/groups_controller.rb:62,67` | find user by name | `@error = "User not found"` path already exists → reuse. |
| `app/controllers/cache_controller.rb:269,283,289,298,331,333` | autocomplete users/groups | Typeahead returns empty when service user down; UI already tolerates empty. |
| `plugins/image/.../members_controller.rb:18` | `find_project_by_name_or_id` | Already has a `@project.nil?` error path → make null-safe. |
| `plugins/key_manager/.../secrets_controller.rb:25` | name for `creator_id` | Fall back to showing the id. |

## Dead-code-ish filters (keep)

| Location | Note |
| --- | --- |
| `plugins/identity/.../identity_services/user.rb:88` | `next if r.user["id"] == service_user_id` — hides the technical user from role lists. Harmless; keep (still points at the cloud_admin account). |
| `plugins/dns_service/.../request_zone_wizard_controller.rb:110` | same filter. |
