# Secure Customer Checkout — Design Proposal (Not Applied)

Date: 2026-12-23  
Repository: `javedpatan80-cyber/rahimzai-global-shopping`  
Working branch: `work/website-completion-audit`

## Status and safety boundary

This document is a design proposal based on a read-only review of the working-branch `index.html` and the live production schema. It does not change the application, database, payment settings, or production deployment. No SQL migration is included or applied. Do not merge, deploy, or apply database changes until the proposal has been reviewed and the full test plan passes in an isolated staging environment.

## Verified current behavior

1. The browser checkout builds an `items` JSON array from the client cart, including `product_id`, `name`, `quantity`, and client-supplied `unit_price`.
2. It calculates `total` in JavaScript and inserts `customer_id`, customer contact/delivery fields, `items`, `total`, and a browser-generated `RGS-` tracking code directly into `public.store_orders`.
3. The `store_orders` insert RLS policy checks customer ownership, pending status, positive total, and non-empty JSON array, but does not compare item IDs/prices with authoritative product records.
4. `store_products` currently has: `id`, `name`, `description`, `category`, `price`, `image_url`, `is_active`, `created_at`, `updated_at`. It has no stock column and no currency column in the inspected production schema.
5. `seller_products` has `id`, `store_id`, `seller_id`, `name`, `price`, `currency`, `category`, `description`, `image_url`, `is_active`, timestamps, and nullable `stock_quantity`.
6. Seller single-product ordering already uses `place_seller_order_v2(uuid, integer, text, text, text)`, which reads the product price from the database, locks the product row, checks/decrements stock when stock is not null, and creates a `seller_orders` row in one transaction.
7. Website cart checkout and seller single-product checkout therefore use different order models. The current website cart cannot safely be treated as a unified multi-vendor cart without an explicit product-type and fulfillment design.

## Risks to address

- Client-supplied unit prices, item names, totals, and tracking codes are not authoritative.
- An attacker could alter the browser payload to submit a lower total or fabricated item data, subject to current table policies.
- `store_products` has no stock field, so a reliable stock reservation/check cannot be implemented for admin products until inventory semantics are agreed and added safely.
- A mixed cart can contain both admin-managed `store_products` and seller-managed `seller_products`, but the current `store_orders.items` structure does not identify a trusted catalog source or seller fulfillment grouping.
- The website order model currently assumes AFN in several UI displays, while seller products carry their own currency. Multi-currency totals must not be added together without a conversion policy.
- The browser-generated tracking code can collide and should not be trusted as a unique order identifier.

## Recommended target architecture

### Phase A — Define the catalog and cart contract

1. Assign every cart line a server-verifiable catalog type, such as `admin` or `seller`, and a product UUID. Never accept client-provided name, price, currency, seller ID, or store ID as authoritative.
2. Decide whether a single checkout may contain multiple sellers and/or both admin-managed and seller-managed products.
3. Define currency behavior. Safest initial rule: one currency per checkout; reject mixed-currency carts until a reviewed conversion and settlement policy exists.
4. Decide whether admin-managed products require inventory tracking. If yes, define how stock is initialized, adjusted, reserved, and restored before adding a stock column.
5. Keep the existing seller-order workflow intact until the unified order model is specified; do not silently redirect existing seller orders.

### Phase B — Trusted database checkout

Create a narrowly scoped authenticated database function only after Phase A decisions are approved. It should:

- Require a real signed-in customer using `auth.uid()` and validate customer account eligibility on the server.
- Accept only product identifiers, catalog type, quantity, and customer delivery/contact details.
- Validate array size, duplicate lines, UUID format, quantity bounds, text lengths, and required delivery fields.
- Load each active product from the correct catalog table and active seller/store where applicable.
- Lock inventory rows where stock is tracked; verify availability and reserve/decrement stock transactionally.
- Derive product names, unit prices, currency, seller/store ownership, and line totals exclusively from database rows.
- Reject unavailable products, inactive stores, insufficient stock, unsupported mixed currencies, and malformed cart lines.
- Calculate totals server-side using numeric/decimal arithmetic.
- Generate a cryptographically strong tracking code on the server, with collision-safe uniqueness handling.
- Insert the order and trusted immutable line-item snapshots atomically. If the current `store_orders.items` JSON shape is retained, populate it only from database-derived values.
- Return only the new order ID, tracking code, final total, and currency.
- Be idempotent or accept a client-generated idempotency key stored under a unique constraint to prevent accidental duplicate submissions.
- Use `SECURITY INVOKER` where feasible. If `SECURITY DEFINER` is necessary, pin a safe `search_path`, validate `auth.uid()`, keep execution grants minimal, and review every table privilege and RLS bypass.

### Phase C — Frontend changes

- Replace direct `store_orders.insert(...)` with a call to the trusted checkout function.
- Send only product IDs/types, quantities, and customer delivery/contact fields.
- Display the server-returned total and tracking code.
- Do not open WhatsApp or clear the cart until the database confirms the order.
- Keep clear error messages for out-of-stock, inactive products, changed prices, network failures, and duplicate submissions.
- Avoid displaying all admin-managed products as AFN unless their currency is formally defined as AFN in the data model.

## Required staging tests before release

1. Unauthenticated user cannot place an order.
2. Signed-in non-customer or ineligible account cannot place an order.
3. Valid customer order succeeds and returns server-generated tracking code.
4. Tampered client price, name, currency, seller ID, or total is ignored or rejected.
5. Unknown product UUID, wrong catalog type, inactive product, or inactive seller store is rejected.
6. Quantity zero, negative, non-integer, excessive quantity, duplicate line, empty cart, oversized cart, and malformed JSON are rejected.
7. Two concurrent orders for the final stock unit cannot both succeed.
8. Insufficient stock fails without creating a partial order or partial stock decrement.
9. Database failure rolls back both order insertion and stock reservation.
10. Repeated submission with the same idempotency key does not create duplicate orders.
11. Tracking codes are server-generated and unique under concurrent load.
12. Customer can read only their own orders; seller and admin access remain correctly scoped.
13. Cancellation/failed payment restores reserved stock exactly once if reservation is part of the chosen design.
14. Currency totals are correct and mixed currencies are rejected unless conversion rules are implemented.
15. Existing seller `place_seller_order_v2` workflow and its stock/commission behavior remain unchanged.

## Decisions still required

- Should admin-managed `store_products` be stock-tracked? If yes, what should happen to existing products when the new stock field is introduced?
- Should one cart allow multiple sellers, or should checkout split into one order per seller?
- Should admin-managed products use AFN only, or support a currency field like seller products?
- Should orders be created as pending before payment, or only after payment confirmation? HesabPay integration must use verified server-side callbacks/webhooks before marking an order paid.

## Release gate

No production SQL, deployment, merge, payment integration, or app release is authorized by this proposal. First implement and test on isolated staging with synthetic data, review the migration and rollback plan, verify Supabase advisors and RLS/function grants, and obtain separate explicit approval for production rollout.
