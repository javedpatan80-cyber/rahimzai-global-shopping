# Administrator authorization hardening plan

Status: design only — not applied to any database or live environment.

## Why this is needed

The current browser code and several SQL policies/RPCs compare the signed-in email with a fixed administrator email. A browser-side email check is not an authorization boundary, and an email-based SQL check is brittle when an account's email changes or multiple administrators are needed.

## Target authorization model

1. Keep customer and seller identity in Supabase Auth.
2. Store privileged authorization only in server-controlled `app_metadata` (for example, a narrowly scoped role claim) or in a protected admin-membership table. Never use `user_metadata` / `raw_user_meta_data` for authorization because users can edit it.
3. Only a trusted administrative process may grant or revoke administrator privileges. Never expose the service-role key to the browser, mobile app, or public repository.
4. Enforce admin permissions in PostgreSQL RLS and guarded RPCs, not only by hiding buttons in the UI.
5. Refresh/reissue a user's access token after role changes; JWT claims can remain stale until refresh. For immediate revocation requirements, add a server-side active-membership check for sensitive operations.
6. Keep separate capabilities for reviewing seller applications, managing products, and managing orders if the business later needs delegated staff.

## Safe migration sequence

- Inventory every hard-coded administrator email check in HTML, SQL policies, triggers, and RPCs.
- Decide and document the initial administrator bootstrap and recovery process before changing production.
- Build a staging-only role source and authorization helper; ensure users cannot update their own role.
- Add tests for anonymous, ordinary customer, approved seller, administrator, revoked administrator, and stale-token cases.
- Update every admin RLS policy and RPC consistently; do not leave mixed old/new checks.
- Deploy the database change only after a reviewed backup and a verified rollback/recovery plan.
- Update the web/mobile UI to reflect server authorization responses; UI state is never the source of truth.
- Remove the legacy email allowlist only after staging and production checks prove the new role path works.

## Required security properties

- A customer cannot grant themselves an admin role by editing profile metadata.
- A seller cannot approve their own application or activate their own store.
- A revoked administrator cannot perform privileged actions after the agreed revocation window.
- Admin RPCs reject unauthenticated calls and validate the requested state transition.
- Every privileged function has a fixed safe `search_path`, minimal EXECUTE grants, and explicit authorization checks.
- No service-role or secret key is shipped to clients.

## Current project status

The current live application still has the legacy email-based checks. This plan does not change them. The related PR branch is not merged, and no production SQL migration has been applied.
