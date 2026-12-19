# Online-only mobile app implementation plan

## Product decision

RAHIMZAI GLOBAL SHOPPING's mobile apps must be online-only. Android and iOS apps must use the existing live marketplace and the same Supabase backend. Do not implement offline-first behavior.

## Current repository baseline (audited 2026-12-19)

- The production web client is a single-page `index.html` with inline CSS and JavaScript.
- The site already has a responsive mobile layout.
- The repository has `manifest.webmanifest` and `icon.svg`, which support browser installation/PWA presentation; these do not constitute native Android or iOS applications.
- No `package.json`, Capacitor configuration, or native Android/iOS project was found at the repository root.
- No `service-worker.js` is present on the default branch.
- The website currently references the production Supabase project directly. The native app must reuse the same public client configuration only; never embed a Supabase service-role key or other server secret in a mobile binary.

## Proposed architecture

Use Capacitor as the native container for Android and iOS, while keeping the marketplace's existing online web application and Supabase backend as the single source of truth.

- Android and iOS shells load the live HTTPS marketplace.
- Authentication, seller applications, admin approval, product catalog, cart/checkout, order tracking, and account data remain online and use the existing backend.
- Require a working internet connection for sign-in, browsing live inventory, checkout, seller operations, and tracking.
- Do not add service workers, offline page caches, local order queues, offline mutation retries, or offline data synchronization.
- Show a clear connection-required screen/message when the network is unavailable; do not pretend that actions were saved.
- Keep secrets server-side. Only public/anon Supabase configuration may be present in client code, protected by RLS and server-side authorization.

## Implementation sequence

1. Create a separate mobile-app workspace and pin supported Capacitor dependencies.
2. Configure Android and iOS app identifiers, app display name, icons, splash assets, and HTTPS-only remote start URL.
3. Add explicit online-connectivity handling and safe navigation/deep-link behavior without caching marketplace data.
4. Verify sign-in, email confirmation/reset links, customer profile, seller application, seller approval flow, product browsing, checkout, and tracking on real Android and iOS devices.
5. Run security review: confirm no service-role key or private credentials are bundled; verify Supabase RLS and admin authorization.
6. Produce signed Android App Bundle and iOS archive only after device testing. Store submission requires the owner's Play Console and Apple Developer accounts and their signing/release approvals.

## Release gates

- A web manifest alone is not an app-store release.
- Do not claim the apps are built, tested, or published until actual native builds, device tests, and store approvals have succeeded.
- App Store review may reject a thin website wrapper with insufficient app-specific value. Before submission, validate current store review requirements and add appropriate native-quality navigation, account handling, and platform integration where justified.
- No production database/schema changes or production deployment are part of this planning document.
