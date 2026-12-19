# Production Supabase read-only security review — 2026-12-19

## Scope and method

This review used read-only project metadata, table metadata, migration history, PostgreSQL policy metadata, and Supabase security issues. No SQL migration, database write, Auth setting, key, or production application setting was changed.

Project status at review: `ACTIVE_HEALTHY`; PostgreSQL 17.

## Positive findings

- Row Level Security is enabled on the reviewed marketplace tables: seller applications, stores, products, and orders.
- Public product reads are restricted by policy to active products in active stores.
- Public store reads are restricted to active stores.
- Seller product management is constrained to the authenticated seller and their active store.
- Customer and seller order-read policies are scoped to their respective owner IDs.
- The product stock field exists in the production schema and has a non-negative check constraint.

## Findings requiring remediation

### 1. Administrator policies still depend on email claims

The reviewed policies for seller applications, seller stores, and seller products authorize administrator actions by comparing the JWT email claim to a fixed email value. This is not aligned with the newer API design, which trusts only server-managed `app_metadata.role` after cryptographic JWT verification.

**Plan:** first inventory every admin policy and admin RPC, define one server-managed administrator membership source, migrate policies and functions in a reviewed migration, test both positive and negative cases, then remove the email-based checks. Do not grant admin roles from user-editable metadata.

### 2. Publicly executable SECURITY DEFINER functions

Supabase security checks reported three SECURITY DEFINER functions executable by `anon`:
- `track_seller_order`
- `track_store_order`
- `record_seller_commission_on_delivery`

Read-only function-body inspection found:\n- `track_seller_order` matches a tracking code and normalized phone number, then returns tracking code, product name, quantity, total, currency, status, and creation time. It does not return the phone or delivery address, but there is no visible per-IP/per-code rate limit in the function.\n- `track_store_order` matches tracking code and exact phone, then returns status, creation time, total, and the stored `items` JSON. Review the contents of that JSON and add abuse controls before treating it as a safe public endpoint.\n- `record_seller_commission_on_delivery` is a trigger function that records commission when an order first becomes delivered. Its anonymous/authenticated EXECUTE grant is unnecessary for ordinary trigger invocation and should be reviewed for revocation; do not remove the trigger itself.\n\nGuest order tracking may be intentional, but it needs abuse controls, minimal returned data, and generic failure responses.

### 3. SECURITY DEFINER functions executable by authenticated users

Supabase security checks reported nine affected function grants for authenticated users, including admin order/commission operations, seller status/profile operations, checkout, and tracking. Some are expected authenticated workflows, but every function body must enforce caller identity, ownership, allowed state transitions, and a fixed search path. The reviewed admin order-list, commission-setting, and admin order-status functions still check a fixed JWT email claim. Seller order-status and store-profile functions check `auth.uid()` and constrain the target record to the caller. The checkout RPC checks sign-in, validates quantity and contact fields, locks the product row, checks/decrements stock, and records `auth.uid()` as customer. RLS does not automatically protect SECURITY DEFINER functions.

**Plan:** inspect each function body and its EXECUTE grants, then revoke only inappropriate grants. Preserve legitimate checkout and order workflows after verifying their internal authorization checks.

### 4. Leaked-password protection is disabled

Supabase Auth currently reports leaked-password protection disabled.

**Plan:** enable it through the Supabase Auth security settings after checking the current sign-in and password-reset experience. This setting change was not made during this review.

## Migration and release notes

- Production migration history currently lists four migrations.
- The production schema already contains `seller_products.stock_quantity`; do not infer that the branch's atomic inventory migration has been applied from this column alone.
- The branch's Python API remains a foundation and is not deployed or connected to production data.
- No production changes were made by this review.

## Safe remediation order

1. Review the full SQL bodies and grants of every flagged SECURITY DEFINER function.
2. Design and test a single administrator authorization model based on server-managed metadata or a protected membership table.
3. Prepare a migration with rollback/recovery notes and test it outside production.
4. Review anonymous tracking privacy and abuse protections.
5. Enable leaked-password protection and test registration, login, and password reset.
6. Apply production changes only after a separate explicit approval for the specific migration/settings change.
