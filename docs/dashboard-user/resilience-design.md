# Resilience design

> Part of the [dashboard-user](README.md) docs. Prev: [cloud-admin-call-sites.md](cloud-admin-call-sites.md) · Next: [scope-and-acceptance.md](scope-and-acceptance.md).

## The hard blockers (why Elektra dies today)

### Blocker 1 — `CurrentUserWrapper` on every request

`app/controllers/concerns/current_user_wrapper.rb:13,30`:

```ruby
@current_user_wrapper = CurrentUserWrapper.new(super, session, service_user)
# …
user = service_user.identity.find_user(current_user.id)   # unguarded
```

`current_user` is called on essentially every authenticated page. When the user id
differs from what's cached in the session (i.e. right after login), it calls
`service_user.identity.find_user(...)` with **no rescue**. If the service user can't
authenticate, this raises → `current_user` raises → **every page, including the landing
page after login, errors out.**

**Fix (graceful):** a user is always allowed to read **their own** record. Use the user's
own token instead of the service user:

```ruby
user = services.identity.find_user(current_user.id)  # user token
```

(This is exactly what the `andypf-service-user` branch did.) Email/full_name enrichment
then no longer depends on the technical user at all. Additionally wrap in a rescue so
enrichment failure degrades to "no email/full_name", never a 500.

### Blocker 2 — scope resolution on every navigation

`app/controllers/scope_controller.rb:32` (base class of `DashboardController` and
`CacheController`):

```ruby
rescoping_service = Dashboard::RescopingService.new(service_user)
domain_friendly_id = rescoping_service.domain_friendly_id(@scoped_domain_fid)
raise Core::Error::DomainNotFound unless domain_friendly_id
```

`RescopingService` is **already partly resilient**: it hits `FriendlyIdEntry` (local DB)
**first**, and only falls back to the service user when the entry is missing
(`app/services/dashboard/rescoping_service.rb:21,57` — `if entry.nil? && @service_user`).
So for any domain/project already cached in `FriendlyIdEntry`, the service user is not
needed.

But two things still break it:

1. `RescopingService.new(service_user)` — building `service_user` (and its underlying
   cloud_admin client) can fail. Passing a failing object in, then calling `.identity` on
   it in the fallback, raises.
2. First-ever visit to an uncached domain/project needs the lookup, and today that's only
   possible via the service user.

**Fix (graceful):**

- Make `service_user` **safely nil** when the technical account is unavailable (rescue in
  `services.rb#service_user` / `ApiClientManager`), and make `RescopingService` fully
  null-safe (`@service_user&.identity&…`, already half-done).
- Prefer resolving scope from `FriendlyIdEntry` + the **user's own token** (the user is
  about to be scoped into exactly this domain/project — they can look it up themselves in
  the common case). The branch's `ScopeHandler` concept is the reference here.
- When a first-visit lookup genuinely needs elevation and the service user is down, fail
  *for that one domain* with a clear message — don't take the whole app down.

## The guiding principle

> Every `service_user` call must either (a) work on the **logged-in user's token**
> because the user is authorized for it anyway, or (b) be **null-safe** so that when the
> service user is down, that one feature degrades (empty list / id instead of name / clear
> error) **without raising**.

Concretely, two mechanical changes make most of this true:

1. `service_user` returns **nil** instead of raising when the technical account is
   unavailable (today `services.rb#service_user` has no rescue, unlike `#services`).
2. **Every** call site becomes `service_user&.identity&.…` with a sensible fallback,
   mirroring the `andypf-service-user` branch's `&.` conversion.

## Prior art: `andypf-service-user` branch

Andreas Pfau, 2024-11-15 (4 commits, now 528 behind master):
`feat(service_user): get rid of service user on the first load`,
`chore(service_user): rescope without service user`.

It did the right things for **this** goal and should be used as the design reference (not
rebased — too much drift and it predates the `service_user → cloud_admin` delegation):

- `CurrentUserWrapper` on the user token (Blocker 1). ✔
- `ScopeHandler` concern resolving friendly-ids from the DB instead of the service user
  (Blocker 2). ✔
- `service_user&.…` null-safety across all plugins (the principle above). ✔
- `create_service_user_api_client` returns `nil` when env vars are absent. ✔

It stopped at "optional service user", which is **exactly the resilience target of this
issue** — we just need it done against today's codebase and verified end-to-end.
