# Engineering standards for RAHIMZAI GLOBAL SHOPPING

**Purpose:** apply proven large-scale marketplace engineering practices without copying Amazon's proprietary architecture or introducing unnecessary complexity.

## 1. Technology decisions

Use a deliberately small, maintainable stack first. Add services only when real scale or operational needs justify them.

| Layer | Selected technology | Responsibility |
|---|---|---|
| Web storefront and seller/admin portals | TypeScript, modern browser UI, HTML/CSS | Responsive customer, seller, and admin experiences |
| API and business rules | Python 3.12, FastAPI, Pydantic | Authentication boundary, validation, checkout orchestration, seller lifecycle, order operations |
| Database | Supabase PostgreSQL | Transactional source of truth, constraints, RLS, indexes |
| Identity | Supabase Auth | Customer/seller sign-in; trusted server-managed admin roles |
| Object storage | Supabase Storage | Product and store media with explicit access policies |
| Android | Capacitor shell initially; Kotlin only for capabilities that need native code | Android package around the online marketplace |
| iPhone | Capacitor shell initially; Swift only for capabilities that need native code | iOS package around the online marketplace |
| CI and delivery | GitHub Actions; Vercel for current web hosting | Repeatable builds, tests, controlled releases |

Do not rewrite the existing live storefront all at once. Migrate one tested capability at a time from browser-side privileged operations to FastAPI. Keep one source of truth for pricing, permissions, and order state.

Amazon's public engineering job descriptions mention Java, C/C++, Python, and TypeScript in large distributed systems roles; Amazon's Java Runtime team also states Java powers a majority of Amazon services. This is evidence of a polyglot engineering environment, not a complete inventory of Amazon's private source code or a requirement that this project use every language.

## 2. Engineering principles

### Customer obsession and clear ownership
- Optimize for accurate product information, predictable checkout, transparent delivery status, and accessible support.
- Each domain has one accountable owner and one authoritative source of truth.
- Make failures understandable to customers without leaking internal details.

### Small services, strong boundaries
- Begin with a modular monolith: identity, seller onboarding, catalog, inventory, checkout, orders, payments, shipping, notifications, and admin.
- Keep modules separated by interfaces and tests.
- Split into independent services only when independent scaling, isolation, or team ownership justifies the operational cost.

### Correctness before scale
- Calculate price, discounts, fees, shipping, and totals on the server.
- Use database transactions and row locks for inventory reservation and checkout.
- Use idempotency keys for order creation and payment callbacks.
- Enforce non-negative stock and unique order/payment references at the database layer.
- Use an explicit order state machine; reject invalid transitions.
- Store monetary values as fixed-precision decimals with an explicit currency code; never use floating-point arithmetic for money.

### Resilience and operations
- Define measurable service-level objectives before claiming production readiness.
- Add structured logs, request IDs, metrics, traces, and alerts for errors, latency, failed checkouts, and suspicious activity.
- Set timeouts on every external request; retry only transient failures with bounded exponential backoff and jitter.
- Use an outbox or durable queue for notifications and provider callbacks so retries do not duplicate business actions.
- Test backup restoration and disaster recovery, not only backup creation.
- Roll out schema and application changes compatibly; retain a documented rollback path.

### Performance and internationalization
- Paginate every unbounded list and index actual query patterns.
- Cache only public catalog data with explicit invalidation; never publicly cache account, cart, or order responses.
- Optimize images and deliver them through a CDN.
- Use locale-aware formatting for currency, numbers, dates, and addresses.
- Keep currency amount and currency code together; do not silently convert prices without a disclosed exchange-rate source and timestamp.
- Design for translation and right-to-left languages, including Pashto and Dari, without assuming one country or currency.

## 3. Security baseline

### Identity and authorization
- Verify access-token signatures, issuer, audience, expiry, and subject on the server.
- Trust admin privileges only from protected server-managed claims or a protected role-membership table; never from browser constants or user-editable metadata.
- Apply least privilege to every API route, SQL grant, RPC, storage bucket, and CI credential.
- Deny by default. Check ownership and role on every sensitive operation.
- Require stronger authentication for administrator accounts and protect account recovery.

### Database and API
- Enable RLS on every exposed user-owned table and test both allowed and denied access.
- Treat SECURITY DEFINER functions as privileged code: fixed safe search_path, fully qualified objects, explicit caller/ownership checks, narrow EXECUTE grants, and tests.
- Use parameterized queries and schema validation; reject unexpected fields and oversized payloads.
- Add rate limits and abuse detection for login, password reset, checkout, order tracking, seller applications, and uploads.
- Use generic responses for tracking failures and return the minimum data required.
- Never expose service-role keys, JWT signing secrets, payment secrets, or provider credentials to browsers, mobile bundles, logs, or Git history.
- Validate file type, size, ownership, and content before accepting uploads; do not trust file extensions.

### Supply chain and release
- Pin and regularly update dependencies; review security advisories.
- Run secret scanning, dependency scanning, static checks, unit tests, integration tests, and build checks in CI.
- Protect main branch, require reviewed pull requests, and use short-lived least-privilege deployment credentials.
- Sign production artifacts; keep signing keys in protected CI secrets or secure signing services.
- Generate a software bill of materials for release artifacts when practical.
- Separate development, staging, and production environments and credentials.

### Privacy and audit
- Collect only data needed for the transaction and legal obligations.
- Define retention and deletion rules for customer contact details, addresses, and order history.
- Restrict and audit staff access to customer and seller data.
- Log administrator approvals, role changes, refunds, commission changes, and order overrides in an append-only audit trail.
- Never put passwords, tokens, payment details, or full delivery addresses in application logs.

## 4. Required test matrix

| Area | Required tests before release |
|---|---|
| Authentication | Expired, malformed, wrong-audience, wrong-issuer, and unsigned tokens rejected |
| Authorization | Customer cannot access another customer's profile/order; seller cannot manage another seller's store/order; non-admin cannot perform admin actions |
| Seller onboarding | Pending seller cannot activate store or publish products; only approved seller can operate |
| Catalog | Invalid prices, oversized descriptions, malicious uploads, and inactive listings rejected |
| Inventory | Concurrent checkout cannot oversell; cancellation restores stock exactly once |
| Checkout | Server recalculates price; retry with same idempotency key creates one order |
| Orders | Only legal state transitions succeed; customer tracking returns minimal data |
| Payments | Webhook signature verified; duplicate and out-of-order callbacks handled safely |
| Storage | Unauthorized upload/read/update/delete blocked |
| Operations | Health/readiness separated; alerts, backup restore, and rollback exercised |

## 5. Release gates

A feature is not production-ready merely because it compiles or a workflow turns green.

1. Acceptance criteria are written and tested.
2. Security and ownership tests pass.
3. Database migration is reviewed, tested against representative data, and has a rollback/recovery plan.
4. CI is green for the exact commit being released.
5. Staging end-to-end tests pass.
6. Monitoring and support/rollback procedures exist.
7. Production rollout is explicitly approved and verified.
8. Android and iOS are tested on physical devices, signed with owner-controlled credentials, and submitted by the owner through their developer accounts.

## 6. Current project status and non-claims

- Existing live website remains HTML/CSS/JavaScript with Supabase.
- Python FastAPI exists as a foundation, but is not deployed and is not yet connected to production database operations.
- The current mobile app is an online-only Capacitor shell; it is not a full independent native implementation.
- No payment provider, international shipping provider, global tax engine, or multi-region database has been enabled by this document.
- This document changes no production service, database, account, signing key, or store listing.
