# RAHIMZAI GLOBAL SHOPPING — Website completion audit

Date: 2026-12-21

## Scope and safety
This is a non-production working branch. The live Vercel deployment and Supabase production project have not been changed. No deployment, database migration, payment activation, or app-store publication has been performed.

## Verified current implementation
- The repository's main branch contains a single-page `index.html` storefront (about 105 KB), plus a web app manifest and SVG icon.
- The storefront includes product rendering, category/search/sort UI, cart, customer sign-in/account refresh, seller product views, reviews, wishlist, order submission, and tracking flows that call Supabase.
- Checkout writes an order to Supabase and opens a WhatsApp confirmation message; it is not a verified online card/payment checkout.
- Seller and admin workflows exist in the existing application, but must be tested against real role policies and the production schema before being considered complete.
- The site has a PWA manifest; this alone is not an Android/iOS store-ready application.

## Completion gates — website first
1. **Build and runtime:** establish reproducible local build/test instructions and run syntax/runtime checks on the exact production source.
2. **Identity:** test customer registration, email confirmation, sign-in, password recovery, sign-out, and session refresh on mobile.
3. **Seller lifecycle:** verify application submission, pending state, admin approval, activation, product submission, and rejection paths with separate test accounts.
4. **Admin security:** verify server-side authorization for every admin action; hide/show UI is not authorization.
5. **Catalog:** verify product images, categories, search, sorting, stock, seller attribution, and empty/error states.
6. **Orders:** verify atomic stock handling, duplicate-submit protection, totals/currency, tracking privacy, seller orders, and customer order history.
7. **Payments:** keep HesabPay in sandbox/test mode until official merchant/API credentials are provisioned securely and callbacks are verified. Never place secrets in browser code.
8. **Security:** review RLS grants and policies, SECURITY DEFINER functions, admin role assignment, tracking access, rate limits, leaked-password protection, and abuse controls. Do not apply migrations until reviewed and separately approved.
9. **International readiness:** validate country/phone/address/currency handling, shipping limitations, privacy/terms/refund policies, and localized error messages.
10. **Accessibility and mobile:** test keyboard navigation, labels, contrast, image alt text, responsive layouts, and slow-network behavior.
11. **Release:** deploy only after tests pass and with a rollback plan. Production deployment requires a separate explicit approval.

## Current blockers / not yet verified
- No successful end-to-end test evidence is available for all customer/seller/admin flows.
- Real online payment integration is not confirmed.
- Security review items from the prior audit still need controlled remediation and verification.
- No evidence of a complete automated test suite or successful full test run.
- International logistics, seller payouts, legal policies, and supported-country coverage are not yet established.

## Release rule
Do not label the marketplace complete until all applicable gates above have evidence. Do not begin native app packaging until the website passes the release gates.
