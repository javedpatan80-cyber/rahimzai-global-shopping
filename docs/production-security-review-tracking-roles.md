# Production Security Review — Tracking, Roles, and Seller Order Lifecycle

Date: 2026-12-23  
Project reviewed read-only: production Supabase project `ahfskipmnuntutzsshmx`  
Working branch: `work/website-completion-audit`

## Scope and safety

Read-only inspection only. No customer rows were queried, no production data was changed, no SQL was applied, and no deployment or merge was performed. Findings are based on current function definitions, grants, RLS policy definitions, constraints, and trigger metadata.

## Confirmed positive controls

- RLS is enabled on the inspected marketplace tables.
- Seller product SELECT policy exposes only active products belonging to active stores.
- Seller order SELECT policies scope customers to `customer_id = auth.uid()` and sellers to `seller_id = auth.uid()`.
- `place_seller_order_v2` requires authentication, validates quantity (1–100) and required contact fields, selects only active products from active stores, locks the product row `FOR UPDATE`, checks available stock where stock is tracked, decrements stock transactionally, and inserts the order using the database product price/currency.
- Seller order status functions validate allowed transitions and lock the order row. Stock is restored only on a transition into `cancelled`; repeating the same cancelled status does not restore stock again.
- The seller commission trigger is attached to `seller_orders` status updates and its function inserts commission only when status first transitions to `delivered`; the commission insert uses `ON CONFLICT (order_id) DO NOTHING`.

## Findings requiring remediation

### High priority — public tracking functions expose order information

Both functions are `SECURITY DEFINER` and EXECUTE is granted to `anon` and `authenticated`:

- `track_store_order(p_tracking_code text, p_phone text)`
- `track_seller_order(p_tracking_code text, p_phone text)`

The website-order function returns tracking code, status, created time, total, and the complete `items` JSON. The seller-order function returns tracking code, product name, quantity, total, currency, status, and created time.

The phone check is an additional factor but is not a robust authentication/rate-limit mechanism. The store-order function compares the phone string after trimming, while the seller-order function strips non-digits. Both functions can be called directly by public clients, bypassing any future UI-only throttling.

**Recommendation:** retain public tracking only if required by the product, but put it behind a server-side rate-limited endpoint with abuse monitoring and CAPTCHA or another challenge where appropriate. Return only the minimum fields needed for tracking; do not return full item snapshots or customer contact/address data. Consider a high-entropy tracking secret (not a short 8-character code) and constant-shape responses for not-found/mismatch. Do not rely on client-side rate limiting. Before changing grants, confirm how the public tracking page calls these functions.

### High priority — administrator authorization is tied to one email address

The following SECURITY DEFINER functions contain a hard-coded JWT email comparison to `javedpatan80@gmail.com`:

- `admin_list_seller_orders()`
- `admin_set_marketplace_commission(p_percent numeric)`
- `admin_update_seller_order_status(p_order_id uuid, p_status text)`

The RLS policies on `store_orders`, `store_products`, and `seller_products` also use this fixed email check.

The functions do perform an internal check for non-null `auth.uid()` and the matching email, which is an important safeguard. However, this is brittle for future administrator accounts, email changes, and role lifecycle management. The admin order-list function returns customer name, phone, delivery address, and seller order details, so its authorization boundary is especially important.

**Recommendation:** design a database-controlled administrator role/allowlist with tightly controlled grant/revoke operations. Migrate function checks and RLS policies together, preserve the current administrator's access, test non-admin denial, and avoid trusting user-editable metadata. Do not replace these policies until a verified role source and recovery path exist.

### Medium priority — tracking-code generation is weak

`place_seller_order_v2` currently generates a tracking code using an MD5 digest of `random()` and the current timestamp, truncated to eight hexadecimal characters. The table has a unique constraint, which prevents duplicate persisted codes, but a collision would fail the transaction rather than retry. The code space is short and not a cryptographically strong bearer secret.

**Recommendation:** generate a longer code using PostgreSQL cryptographic randomness from an available vetted extension or a server-side cryptographic source, encode enough entropy, and retry on unique violation. Confirm extension availability and permissions before choosing an implementation. Apply the same approach to website orders in the future trusted checkout function.

### Medium priority — seller orders with NULL stock are intentionally untracked

The seller order function decrements stock only when `stock_quantity IS NOT NULL`; NULL therefore means inventory is not tracked, not zero stock. This behavior is consistent with the current schema but should be explicit in seller UI and onboarding to avoid sellers assuming that all quantities are enforced.

**Recommendation:** document NULL as “inventory not tracked”, and require a non-negative stock value if the marketplace later wants strict inventory enforcement for every product. Do not silently convert existing NULL values to zero.

### Medium priority — legacy seller order function exists but is not client-executable

`place_seller_order(...)` is SECURITY DEFINER but its inspected ACL grants EXECUTE only to postgres. `place_seller_order_v2(...)` is granted to authenticated users. Keep the legacy function non-public unless code search proves it is still needed; remove it only through a separately reviewed migration after dependency checks.

## Cancellation and commission lifecycle assessment

The current seller cancellation paths lock the order and allow cancellation only from pending or confirmed. Both admin and seller functions restore tracked stock only when the status changes into cancelled. A repeated request for the already-cancelled order does not add stock again. This is a useful idempotency property.

The delivery commission trigger fires only on a transition from a non-delivered state to delivered and the ledger insert is protected by unique `order_id` conflict handling. The earlier draft migration revoking client EXECUTE from the trigger function remains a draft and has not been applied. Verify trigger execution after privilege changes in isolated staging before any rollout.

## Next safe work

1. Search the checked-in frontend to map every public tracking RPC caller and exact response fields used.
2. Draft a rate-limited tracking architecture and minimal response contract.
3. Draft the administrator role migration plan with a rollback and break-glass recovery path.
4. Draft a cryptographically strong tracking-code migration only after checking available crypto extensions.
5. Test cancellation stock restoration and commission idempotency with synthetic staging rows.
6. Re-run RLS and function ACL checks after any staging changes.

## Release gate

No production change is authorized by this review. Do not apply migrations, revoke tracking access, modify administrator policies, deploy, or merge without a separately reviewed change set and explicit production approval.
