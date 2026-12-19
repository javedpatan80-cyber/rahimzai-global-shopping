# RAHIMZAI GLOBAL SHOPPING — Marketplace Architecture Blueprint

**Status:** Target architecture and staged engineering plan  
**Repository branch:** `feat/online-only-mobile-shell`  
**Principle:** Amazon-inspired engineering practices, implemented incrementally. This document does not claim that the platform uses Amazon's proprietary internal systems.

## 1. Product goals

See [Amazon-inspired engineering standards](amazon-inspired-engineering-standards.md) for the selected technology stack, security baseline, test matrix, and release gates.

Build a secure, reliable, online-only, multi-vendor marketplace for customers and sellers in multiple countries. The platform should support web, Android, and iPhone clients, while keeping a single authoritative backend and database.

Core journeys:
- Customer: discover/search products, view seller/store details, manage account and cart, place an order, and track it.
- Seller: apply, wait for administrator approval, manage an approved store, products, stock, and orders.
- Administrator: review seller applications, moderate stores/products, manage order exceptions, and inspect operational reports.

## 2. System map

```mermaid
flowchart TB
  C[Customer Web / Android / iPhone]
  S[Seller Portal]
  A[Admin Console]
  EDGE[HTTPS Edge / CDN]
  API[Backend API Layer - Python FastAPI, phased]
  AUTH[Supabase Auth]
  DB[(PostgreSQL / Supabase)]
  OBJ[Supabase Storage]
  PAY[Payment Provider Adapters]
  SHIP[Shipping Provider Adapters]
  OBS[Logs / Metrics / Alerts]

  C --> EDGE
  S --> EDGE
  A --> EDGE
  EDGE --> API
  API --> AUTH
  API --> DB
  API --> OBJ
  API --> PAY
  API --> SHIP
  API --> OBS
```

**Current implementation reality:** the live website is HTML/CSS/JavaScript using Supabase directly. The mobile workspace is an online-only Capacitor shell. Python/FastAPI now includes a read-only public catalog route that uses the Supabase publishable key and public RLS policies, but the API is not deployed. Keep current working flows stable while moving sensitive business operations behind server-controlled APIs in later phases.

## 3. Domain modules

| Module | Responsibilities | Critical rules |
|---|---|---|
| Identity & access | Customer, seller, administrator identities | Least privilege; server-verified roles |
| Seller onboarding | Applications, review, approval, suspension | No store activation before admin approval |
| Catalog | Categories, products, images, search, filters | Validate input; moderate listings; public read only for approved items |
| Inventory | Stock quantity and reservations | Atomic updates; never oversell tracked stock |
| Cart & checkout | Cart validation, price calculation, order creation | Recalculate prices server-side; idempotent order submission |
| Orders | Customer/seller order views and status transitions | Ownership checks; explicit allowed transitions |
| Payments | Provider integration and reconciliation | Never store card secrets; verify provider callbacks |
| Shipping | Rates, labels, tracking events | Provider adapters; clear shipment state |
| Admin | Moderation, approvals, disputes, reporting | Strong admin authentication and audit trail |
| Notifications | Email/SMS/push/in-app events | Retry safely; do not expose private order data |
| Analytics | Sales, conversion, seller performance | Aggregate access; protect customer data |

## 4. Engineering standards

### Security
- Enforce authorization in the database and server, not only in browser code.
- Use Supabase Row Level Security (RLS) for every user-owned table.
- Replace hard-coded administrator email checks with a protected role/membership model and audited role assignment.
- Keep service-role keys, payment credentials, signing keys, and other secrets server-side only.
- Validate and normalize all input; use parameterized SQL and strict request schemas.
- Apply rate limits and monitoring to login, checkout, tracking, and other abuse-prone endpoints.
- Keep order tracking responses minimal and avoid exposing personal data.
- Record privileged actions in an append-only audit log.

### Reliability and correctness
- Use database transactions for checkout and stock reservation.
- Make checkout idempotent so retries cannot create duplicate orders.
- Lock inventory rows during reservation and enforce non-negative stock.
- Define order state transitions centrally and reject invalid transitions.
- Add timeouts, bounded retries, and dead-letter handling for external providers.
- Back up data and test restoration, not just backup creation.

### Performance and scale
- Add indexes based on measured query patterns.
- Paginate product, seller, and order lists.
- Use CDN delivery for public product images.
- Cache only safe, public catalog data; do not cache private account or order responses publicly.
- Add search infrastructure only when PostgreSQL search is no longer sufficient.
- Measure latency and error rates before optimizing.

### Quality gates
- Unit tests for validation, pricing, state transitions, and permissions.
- Integration tests for RLS, checkout, stock concurrency, and seller approval.
- End-to-end tests for customer and seller journeys.
- Dependency and secret scanning in CI.
- A migration review and rollback plan before any production database change.
- No merge or release based solely on a successful build; require tests and review.

## 5. Staged delivery plan

1. **Foundation and safety:** document current schema, identify role and tracking risks, maintain CI checks, and establish a migration inventory.
2. **Identity and roles:** introduce protected customer/seller/admin role assignment, remove client-side trust decisions, and test RLS.
3. **Seller lifecycle:** reliable application review, approval, suspension, store activation, and seller ownership tests.
4. **Catalog and inventory:** category model, moderation, image rules, stock controls, and atomic inventory updates.
5. **Checkout and orders:** server-authoritative pricing, idempotency, transactional order creation, safe tracking, and status workflow.
6. **Python API layer:** introduce FastAPI incrementally for sensitive operations, with request validation, authentication verification, structured errors, and automated tests. Do not duplicate business logic across browser and API.
7. **Payments and shipping:** integrate providers through replaceable adapters after country, compliance, and provider availability are confirmed.
8. **Mobile and release:** test Android/iPhone on physical devices, configure signing securely, prepare store assets and privacy disclosures, then submit through the owner's developer accounts.
9. **Operations:** monitoring, incident response, backup restore drills, customer support tools, and gradual international rollout.

## 6. Current branch safeguards and known gaps

- The atomic inventory migration in this branch is a proposal and has **not** been applied to production.
- Seller product grants were tightened in the branch; RLS remains responsible for row-level ownership.
- The security audit warns about the hard-coded administrator email and anonymous tracking RPC; neither is considered resolved.
- The latest branch CI result must be checked for the exact current commit before merge.
- The mobile Android debug APK is for testing. An unsigned AAB is not a Play Store release; an iOS Simulator build is not an iPhone IPA.
- Production database changes, PR merge, production deployment, app signing, and store publication require separate review and explicit authorization.

## 7. Definition of done

A feature is not complete until its acceptance criteria, automated tests, authorization checks, failure behavior, observability, and user-facing behavior are verified. A successful compile or deployment alone is not proof that a marketplace flow works end-to-end.
