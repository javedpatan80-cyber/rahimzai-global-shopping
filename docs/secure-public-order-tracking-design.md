# Secure public order tracking design

Status: design only. No production database, frontend, Edge Function, or deployment changes have been made.

## Verified current frontend contract

The public tracking form in `index.html` accepts a tracking code and phone number. Its `trackOrder()` function:

1. Calls `public.track_store_order(p_tracking_code, p_phone)`.
2. If that call returns no usable result, calls `public.track_seller_order(p_tracking_code, p_phone)`.
3. For store orders, renders status, creation date, total (hard-coded as AFN), and item names/quantities from the returned `items` JSON.
4. For seller orders, renders status, creation date, product name, quantity, total, and currency.

This means the two RPCs are part of the current public customer journey. Revoking anonymous execution before replacing this path would break tracking for signed-out customers.

## Verified production database facts

- Both tracking functions are SECURITY DEFINER and currently have anonymous/public execution exposure.
- `track_store_order` returns the complete order `items` JSON alongside tracking code, status, date, and total.
- `track_seller_order` returns product name, quantity, total, currency, status, date, and tracking code.
- The current functions check tracking code plus phone, but there is no verified server-side rate limit.
- `pgcrypto` 1.3 is already installed in schema `extensions`.
- `extensions.gen_random_bytes(integer)` and `gen_random_uuid()` are available.
- Existing frontend uses the same public Supabase client to call both RPCs directly.

## Recommended replacement architecture

Use one public Supabase Edge Function as the only public tracking entry point.

Request:
- `tracking_code`
- `phone`
- CAPTCHA proof/token
- Optional request nonce for client-side duplicate-submit protection

Server-side flow:
1. Validate input lengths and formats; normalize tracking code and phone consistently with existing order data.
2. Verify CAPTCHA server-side. Never trust a client-side CAPTCHA success flag.
3. Apply an atomic server-side rate limit before looking up an order. Rate-limit by multiple dimensions (for example normalized tracking-code hash, normalized phone hash, and trusted platform-derived client IP). Do not rely on JavaScript/UI-only cooldowns.
4. Avoid storing raw phone numbers or raw IP addresses in rate-limit records; use keyed hashes where appropriate, with secrets stored only in server-side secrets.
5. Call internal database lookup routines using server-side credentials. Keep service-role credentials out of browser code and never return them.
6. Return only the minimum fields required by the tracking UI. Consider returning status, date, total, currency, and item/product display names and quantities only after both verification factors pass. Never return customer name, full phone, delivery address, notes, internal IDs, or unrelated order fields.
7. Use uniform not-found/verification-failed responses to reduce order enumeration.
8. Add monitoring for repeated failures, bursts, and CAPTCHA failures; define a safe retention period for rate-limit records.

Database:
- Move lookup routines to a non-exposed schema or otherwise ensure they are not callable by anon/authenticated directly.
- Keep the Edge Function's database call narrowly scoped and validate all arguments.
- Preserve the existing customer-facing result contract during migration, with currency returned from authoritative order data (do not hard-code AFN in the frontend).
- Replace short predictable tracking codes at order creation with cryptographically random codes using the already-installed pgcrypto function. Enforce uniqueness and retry safely on collision. This must be coordinated with existing order generation and not invalidate current orders.

Frontend:
- Replace the two direct RPC calls with one Edge Function request.
- Preserve current UI for both order types, but render currency from the server response.
- Add a submit-in-progress guard and a modest client cooldown for usability; these are supplemental, not security controls.
- Do not expose which verification factor failed.
- Keep tracking available without requiring customer login.

## Safe rollout sequence

1. Map all database migrations and all frontend dependencies on both tracking RPCs, including any admin/seller flows.
2. Build the Edge Function and internal lookup routines in an isolated staging environment, not production.
3. Test valid store and seller orders, invalid code, wrong phone, malformed inputs, CAPTCHA failure, rate-limit boundaries, concurrent requests, and service-role isolation.
4. Verify the public browser role cannot execute internal lookup routines or read order rows directly.
5. Verify the Edge Function response contains no customer contact/address/notes or unrelated fields.
6. Deploy the new function and frontend together only after staging passes.
7. Only then revoke direct anonymous execution on the old public RPCs, after confirming no remaining public caller depends on them.
8. Monitor logs and provide a rollback path that does not reopen broad anonymous database access.

## Explicit non-actions

- No production SQL was run that changes data, grants, functions, or schema.
- No migration was applied.
- No Edge Function was deployed.
- No production frontend was edited or deployed.
- No customer order rows or personal contact data were queried.
