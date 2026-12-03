# `cloud_admin` call sites

> Part of the [dashboard-user](README.md) docs. Prev: [service-user-call-sites.md](service-user-call-sites.md) · Next: [resilience-design.md](resilience-design.md).

Source: `grep -rn --include='*.rb' 'cloud_admin\b'` over `app/` + `plugins/` (specs
excluded), filtered to actual `cloud_admin.<service>.*` client calls. These are the
**genuinely cross-scope** operations — reverse lookups, RBAC/network backup, role
assignments, shared resources. They cannot run on a user token and still need a technical
identity. This is why they are **out of scope for the resilience epic's "move to user
token" work** (see [scope-and-acceptance.md](scope-and-acceptance.md)) — but they share
the same dashboard-user credential, so they go down with it too.

> Issue #2271 does **not** triage these. This Happen fills that gap.

## By plugin / service

| Plugin / file | Calls | Why cross-scope |
| --- | --- | --- |
| `plugins/lookup/.../reverse_lookup_controller.rb` | `find_project`, `find_domain`, `group_members`, `find_floating_ip`, `find_port`, `find_server`, `find_role_by_name`, `role_assignments` (lines 19-231, ~15 calls) | Reverse lookup of identity/networking/compute objects across **any** scope. |
| `plugins/networking/.../routers_controller.rb` | `ports`, `find_router`, `find_network` (28-399) | Shared ports/routers/networks owned by other projects. |
| `plugins/networking/.../backup_networks_controller.rb` | `new_rbac`, `networks`, `rbacs` (14-45) | Network RBAC backup across projects. |
| `plugins/networking/.../networks_controller.rb:163` | `network_ip_availability` | Floating-IP networks shared from other projects. |
| `plugins/networking/.../network_wizard_controller.rb:97` | `cloud_admin.networking` | Wizard needs shared-network view. |
| `plugins/networking/.../routers_helper.rb:33` | `ports` | Ports across scopes. |
| `plugins/object_storage/.../application_controller.rb` | `find_project`, `find_user`, `find_domain` (82-138, 6 calls) | ACL resolution: turn foreign project/user/domain IDs into names. |
| `plugins/dns_service/.../request_zone_wizard_controller.rb` | `pools_for_domain`, `find_role_by_name`, `role_assignments`, `find_user` (10-111) | DNS pools + `cloud_dns_admin` role assignment across domains. |
| `plugins/dns_service/.../create_zone_wizard_controller.rb:43`, `concerns/create_zones_helper.rb:13` | `find_pool` | Pool lookup. |
| `plugins/identity/.../projects/role_assignments_controller.rb` | `role_assignments`, `find_user`, `find_group` (15-160, 6 calls) | Cross-scope role assignments + principal name resolution. |
| `plugins/block_storage/.../volumes_controller.rb` | `find_volume`, `compute.availability_zones` (166-235) | Volume + AZ lookup beyond the user's scope. |
| `plugins/shared_filesystem_storage/.../share_networks_controller.rb` | `share_servers`, `find_share_server` (63-69) | Share servers owned cloud-side. |
| `app/helpers/view_helper.rb:13,31`, `app/controllers/jump_controller.rb:9` | `find_project_by_name_or_id`, `find_project` | Project lookup across scopes (breadcrumb / jump). |
| `plugins/keymanagerng/.../application_controller.rb:8` | `cloud_admin` context | Key-manager-ng elevated context. |

## Not a `cloud_admin` client call — don't confuse

- **`current_user.is_allowed?("cloud_admin")`** (`app/helpers/application_helper.rb`,
  `cache_controller.rb:177,316,350,380`, `inquiry/inquiries_controller.rb:13`,
  `identity/restricted_roles.rb:5`, `navigation_helper.rb`) is a **policy check** on the
  logged-in user's role. It does **not** use the dashboard user.
- **Mailer** (`app/mailers/core_application_mailer.rb:61` `mail_cloud_admin`) uses the
  dashboard user with EC2 credentials + an `email_user` role (`config/mailer.md`) — a
  separate path, not touched by #2271.
