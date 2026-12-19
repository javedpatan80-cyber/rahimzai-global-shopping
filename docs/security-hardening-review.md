# Security hardening review — RAHIMZAI GLOBAL SHOPPING

Date: 2026-12-19
Scope: source review of the marketplace SQL scripts and current mobile-shell PR.
Status: review/documentation only. No production database, hosting configuration, or live customer data was changed.

## 1. Technology direction

Amazon publicly lists Java, Rust, Python, TypeScript, Go, C/C++, Kotlin, and Swift among its strategic language ecosystems. Its job descriptions also describe large distributed systems using Java, C/C++, Python, and TypeScript. This is not a claim that Amazon uses every language in every product.

Recommended fit for this marketplace:
- Keep the existing HTML/CSS/TypeScript-or-JavaScript client and Capacitor shell; browsers require a client runtime.
- Keep PostgreSQL/Supabase for relational marketplace data and Auth while the current product is being stabilized.
- Use Python (FastAPI) only for backend services that need server-side orchestration, integrations, webhooks, risk checks, or scheduled tasks. Do not duplicate existing Supabase functionality without a migration plan.
- Consider Java/Kotlin or Go only if measured scale or operational needs justify a separate service. Avoid rewriting working parts solely to imitate a large company.

## 2. Findings from source review

### High priority — checkout migration order
The legacy `supabase/seller-orders.sql` defines `place_seller_order_v2` with execution granted to `anon, authenticated`. Later `customer-accounts.sql` and the new `20261219000200_atomic_seller_inventory.sql` replace it with signed-in-customer checks and revoke anonymous execution. The migrations must be applied and verified in the documented order; do not assume the latest file alone has run in production.

### High priority — administrator identity
Several policies and RPCs identify the administrator by comparing the JWT email to a hard-coded email address. This is brittle and makes authorization depend on an email string. Replace with a server-managed role/claim (for example, protected `app_metadata` or an admin-membership table with tightly controlled writes), then test that ordinary users cannot grant themselves admin privileges. Do not change the live admin mechanism until a migration and recovery path are reviewed.

### High priority — table grants and RLS
`seller-dashboard.sql` grants broad table privileges on `seller_products` to `anon` and `authenticated`, relying on RLS to block unauthorized writes. Tighten SQL grants to the minimum required roles and operations, then verify every SELECT/INSERT/UPDATE/DELETE path with role-specific tests. RLS must remain enabled and policies must be tested as anon, customer, seller, and admin.

### High priority — public order tracking
`track_seller_order` is executable by anonymous users and matches a tracking code plus phone number. Add server-side rate limiting, generic failure responses, abuse monitoring, and avoid returning personal data. Review tracking-code entropy and consider authenticated order tracking as the default. Never expose a customer's full address or phone in public tracking responses.

### Implemented on the development branch
- Restricted `seller_products` table grants so anonymous visitors can read products, while INSERT/UPDATE/DELETE privileges are granted only to authenticated users. Row-level security policies remain the authorization boundary for which authenticated users can modify rows.
- Expanded `scripts/security_audit.py` to check the seller-products RLS/grant baseline and the signed-in, row-locked order RPC migration. The audit reports remaining hard-coded administrator email and public tracking RPC concerns as warnings rather than pretending they are fixed.

### Medium priority — security audit coverage
The current Python audit is a lightweight static guardrail, not a penetration test. Extend it to inspect SQL grants/RLS presence, unsafe SECURITY DEFINER functions, secret exposure, transport configuration, and workflow permissions. Add tests that verify expected role behavior against a disposable test database.

### Medium priority — operational controls
Before public launch, configure MFA for privileged accounts, secret rotation, least-privilege access, dependency scanning, backup/restore drills, structured audit logs, alerting, and a documented incident-response process.

## 3. Target security baseline

- Authentication: verified email, secure password reset, optional/passkey or MFA for customers, mandatory MFA for admins/sellers where supported.
- Authorization: deny by default; separate customer, seller, moderator, and admin permissions; server-side checks on every privileged action.
- Data: TLS 1.2+ (prefer TLS 1.3), encryption at rest via managed provider, minimize stored personal data, retention/deletion process.
- Application: parameterized SQL/RPC, input validation, output encoding, CSRF protection where cookie sessions are used, rate limiting, bot controls, secure headers/CSP, upload MIME/size checks and private storage for sensitive files.
- Payments: use a PCI-compliant payment provider's hosted/tokenized flow; never store card numbers or CVV.
- Supply chain: pinned dependencies, automated vulnerability scanning, protected branches, required CI checks, code review, signed release artifacts, and protected signing keys.
- Resilience: tested backups, restore drills, monitoring, alerting, and incident response.

## 4. Safe implementation sequence

1. Inventory all production migrations and compare them with the repository; verify the actual RLS/grants state before changing anything.
2. Build a test matrix for anon/customer/seller/admin and automate authorization tests against a non-production Supabase project.
3. Prepare a reviewed migration for role-based admin authorization and least-privilege grants.
4. Harden public order tracking and add rate limits/abuse telemetry.
5. Add security headers/CSP and secure upload validation; run dependency and secret scans.
6. Complete end-to-end checkout, cancellation/refund, stock-concurrency, and seller-isolation tests.
7. Only after explicit approval, apply reviewed database changes to production and prepare signed mobile store builds.

## 5. Release gates

Do not call the platform production-secure or publish-ready until:
- all migrations are reconciled with production;
- role-based authorization tests pass;
- no service-role secret is present in browser/mobile assets;
- checkout and stock concurrency tests pass;
- backups and restore are tested;
- Android AAB and iOS IPA are signed with securely managed keys;
- store disclosures, privacy policy, support contact, and regional payment/shipping constraints are complete.

## References

- Amazon engineering language ecosystem: https://amazon.jobs/de/jobs/10570265/director-software-development-language-foundations-amazon-sw-builder-experience
- AWS IAM best practices: https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html
- AWS WAF data protection and TLS/logging guidance: https://docs.aws.amazon.com/waf/latest/developerguide/data-protection.html
