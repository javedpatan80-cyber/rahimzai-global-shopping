# Administrator authorization migration plan

Status: read-only review and design only. No roles, policies, functions, grants, or users were changed.

## Verified current production pattern

The following three SECURITY DEFINER functions compare the signed-in JWT email to a fixed administrator email:
- `admin_list_seller_orders()`
- `admin_set_marketplace_commission(p_percent)`
- `admin_update_seller_order_status(p_order_id, p_status)`

The following RLS policies also use the same fixed email comparison:
- `marketplace_settings`: admin read
- `seller_applications`: admin view and update
- `seller_commissions`: admin read
- `seller_products`: admin manage all
- `seller_stores`: admin manage
- `store_orders`: admin view and update
- `store_products`: admin insert, update, delete, and included in active-product read policy

The current pattern works only while the intended administrator signs in with that exact email. It is brittle for account recovery, email changes, and adding a second authorized administrator.

## Recommended authorization model

Use a server-managed administrator claim in Supabase Auth `app_metadata`, for example:

```json
{ "role": "admin" }
```

Important:
- Never use `user_metadata` for authorization; users can edit it.
- Only a trusted server-side admin workflow using the Supabase Auth Admin API/service-role credential may grant or remove the claim.
- Never put a service-role key in `index.html`, browser storage, or any public client bundle.
- Do not let users set their own role through a profile form, signup metadata, RPC, or exposed table.
- Define how a user refreshes their JWT after an admin-role change; existing JWTs may retain old claims until refreshed.

A role claim is preferable to a hard-coded email because it is independent of the administrator's email address and can support multiple authorized administrators. The role assignment itself must remain server-controlled.

## Migration safety sequence

1. Confirm the current administrator can sign in and has a verified recovery method before changing any policy.
2. Establish an out-of-band, server-only procedure to set `app_metadata.role = 'admin'` for the intended Auth user. Do not infer the Auth user from an unverified email string.
3. In an isolated staging project, set the claim using the Auth Admin API and refresh the test session.
4. Add a single reviewed authorization predicate based on `(auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'`.
5. Update one staging policy/function at a time; test admin access and non-admin denial for every table and function.
6. Verify seller and customer ownership policies still work and do not become broader.
7. Verify the three admin SECURITY DEFINER functions reject anon, signed-in non-admins, and users with a forged `user_metadata.role`.
8. Verify role removal takes effect after token refresh and define a session-revocation procedure for urgent removals.
9. Only after full staging tests, prepare a production migration with a rollback plan and a confirmed administrator recovery path.
10. Remove the hard-coded email checks only after the new role is verified in production and the current administrator has successfully exercised all required admin tasks.

## Required tests

- Intended admin can view/update seller applications, manage stores/products, view orders/commissions, update seller order status, and change commission within the existing allowed range.
- Ordinary customer cannot access any admin-only rows or functions.
- Seller cannot access another seller's store/orders or any admin-only operation.
- Anonymous visitor cannot call admin functions.
- A user who sets `user_metadata.role = 'admin'` remains a non-admin.
- A user with no admin claim cannot gain access by changing their email.
- Removing the claim blocks admin access after token refresh/session revocation.
- A second explicitly approved administrator can be granted access without editing SQL or frontend source.
- No service-role credential appears in frontend source, network responses, or browser storage.

## Frontend impact

The current frontend also contains email-based admin UI checks. These are only presentation controls and must not be treated as security. The database must enforce authorization. The frontend should ask the authenticated session for the server-issued `app_metadata.role` claim, while every privileged database function and RLS policy independently enforces the same role.

## Explicit non-actions

- No Auth user or personal account record was queried.
- No administrator role was granted or removed.
- No production policies or functions were modified.
- No SQL migration was applied.
- No production deployment or merge was performed.
