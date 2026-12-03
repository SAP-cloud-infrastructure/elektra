# What the dashboard user is

> Part of the [dashboard-user](README.md) docs. Next: [service-user-call-sites.md](service-user-call-sites.md).

## Three env vars

The dashboard user is configured through three env vars (`config/application.rb:148-163`):

| ENV | Rails config | Default |
| --- | --- | --- |
| `MONSOON_OPENSTACK_AUTH_API_USERID` | `config.service_user_id` | `dashboard` |
| `MONSOON_OPENSTACK_AUTH_API_DOMAIN` | `config.service_user_domain_name` | `Default` |
| `MONSOON_OPENSTACK_AUTH_API_PASSWORD` | `config.service_user_password` | — |

They are used as credentials in **one** place: `create_cloud_admin_api_client`
(`lib/core/api_client_manager.rb:148-153`), and only when `APP_CRED_*` are not set.

## Two tiers, one credential

Elektra exposes two elevated API-client tiers on `DashboardController`
(`app/controllers/concerns/services.rb:43,64`):

- **`service_user`** — domain-scoped. Resolves its `scope_domain` from `FriendlyIdEntry`
  / `params[:domain_id]` first (`services.rb:43-62`).
- **`cloud_admin`** — fixed scope `ccadmin/cloud_admin` (`services.rb:64-69`).

**The crucial fact:** today `service_user` is **just an alias for `cloud_admin`**.
`create_service_user_api_client` delegates straight to `create_cloud_admin_api_client`
(`api_client_manager.rb:124-133`), and the dashboard-user env vars are read only inside
`create_cloud_admin_api_client`. So both tiers authenticate with the **same** technical
account.

> **Consequence:** "the dashboard user is broken" means the technical account used by
> **both** the `service_user` **and** `cloud_admin` tiers cannot authenticate against
> Keystone. That is why a single broken credential takes nearly all of Elektra down —
> see [resilience-design.md](resilience-design.md).

## Login does not use it

The login path itself does **not** use the technical user — it runs on the user's own
token (`monsoon-openstack-auth`). So in principle login *could* survive a broken
dashboard user. It currently does not, because of the two hard dependencies described in
[resilience-design.md](resilience-design.md).
