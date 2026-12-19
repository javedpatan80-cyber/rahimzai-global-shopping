# RAHIMZAI GLOBAL SHOPPING

A web-based multi-vendor marketplace built with a static HTML/CSS/JavaScript frontend, Vercel hosting, and Supabase services.

- **Live website:** https://rahimzai-global-shopping.vercel.app
- **Repository:** https://github.com/javedpatan80-cyber/rahimzai-global-shopping
- **Default branch:** `main`

## Current platform capabilities

The current website code includes:

- Product discovery with search, category filters, and sorting.
- Customer sign-in, profile, order history, and wishlist interfaces.
- Seller applications with administrator approval before store activation.
- Seller workspace for store profile, product, stock, and order management.
- Customer checkout and order tracking interfaces.
- Administrator tools for products, seller applications, orders, and marketplace commission.
- Responsive layouts and a web app manifest for installable-PWA support.

Availability of each feature depends on the configured Supabase schema, access policies, account state, and successful end-to-end testing. A visible interface alone does not prove that a workflow is operational.

## Technology

- Frontend: HTML, CSS, and browser JavaScript in `index.html`.
- Hosting: Vercel.
- Backend: Supabase Auth, Postgres, Row Level Security, and Storage.
- PWA metadata: `manifest.webmanifest` and `icon.svg`.
- Basic repository checks: GitHub Actions workflow in `.github/workflows/marketplace-safety.yml`.

## Local preview

This is a static site. You can preview it with any local static HTTP server from the repository root, for example:

```bash
python3 -m http.server 8080
```

Then open http://localhost:8080.

Some account, seller, checkout, tracking, and admin functions require the configured Supabase backend and cannot be fully tested by opening the page without valid backend configuration and test accounts.

## Deployment

The production website is deployed through the connected Vercel project. Changes should be developed on a separate branch, reviewed in a pull request, and merged into `main` only after checks pass. A successful GitHub merge or deployment status does not replace a real customer signup, email confirmation, seller approval, checkout, or order-tracking test.

Do not commit credentials, Supabase service-role keys, private keys, backup passwords, or customer data. Keep secrets in the appropriate hosting/backend secret settings.

## Supabase and data safety

- Keep Row Level Security enabled on exposed tables.
- Use least-privilege grants and policies; never expose service-role credentials in browser code.
- Apply database migrations only after reviewing the exact SQL, target project, and backup status.
- Do not assign historical orders to customers unless ownership is verified.
- Test customer and seller workflows with dedicated test accounts before launch.

## Backup and recovery

Maintain separate, clearly labelled backups for each Supabase project and the website source. Store encryption keys separately from encrypted archives. A dashboard export may not include every operational component (for example, all Auth configuration, storage objects, or deployment settings); document exactly what each backup contains and periodically test restoration in a non-production environment.

## Launch readiness checklist

- [ ] Confirm production customer signup, email confirmation, sign-in, profile save, and sign-out.
- [ ] Confirm seller application creation, admin review, approval, and store activation.
- [ ] Confirm seller product creation, image upload, stock updates, and order visibility.
- [ ] Confirm customer checkout, duplicate-submit protection, order history, and tracking.
- [ ] Confirm admin access restrictions and commission accounting.
- [ ] Test on current Android and iPhone browsers and verify the PWA install experience.
- [ ] Review privacy policy, terms, returns/refunds, shipping, seller agreement, and contact details.
- [ ] Decide supported countries, currencies, languages, payment methods, shipping providers, and customer support coverage.
- [ ] Complete an independent security review and restore test before public launch.

## Important product status

The web app manifest provides PWA installation metadata; it does **not** mean native Android and iOS apps have been built or published to Google Play or the Apple App Store. International marketplace operations also require country-specific payments, shipping, tax/compliance, language, and support arrangements beyond the current website code.
