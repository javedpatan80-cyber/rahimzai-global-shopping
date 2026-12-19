# RAHIMZAI GLOBAL SHOPPING — Mobile workspace

This folder is the initial Capacitor workspace for the Android and iOS apps.

## Online-only behavior

- The app opens the live HTTPS marketplace: https://rahimzai-global-shopping.vercel.app
- The live website and its existing Supabase backend remain the single source of truth.
- An internet connection is required for all marketplace activity.
- No service worker, offline cache, offline order queue, or offline synchronization is included.
- HTTP cleartext and Android mixed content are disabled.

The local `www/index.html` is a minimal online-required fallback asset. It is not an offline version of the marketplace and stores no user or order data.

## Requirements

Use the Capacitor 9 toolchain (Node.js 24+; iOS builds require Xcode 27 or newer as stated in the current official setup guide). Android builds require Android Studio and an Android SDK. iOS builds require macOS and Xcode.

## Setup

From this directory:

```sh
npm install
npm run cap:add:android
npm run cap:add:ios
npm run cap:sync
```

Open the generated native projects:

```sh
npm run cap:open:android
npm run cap:open:ios
```

## Before release

1. Confirm the app identifier and store listing details.
2. Test authentication, email confirmation, customer profile, seller onboarding/approval, product listing, checkout, and order tracking on physical devices with a working internet connection.
3. Test network loss and confirm that no marketplace action is falsely reported as saved.
4. Review OAuth/email deep links and external navigation for both platforms.
5. Confirm no Supabase service-role key or other private secret is included in the app.
6. Complete Android signing and iOS signing, then submit through the owner's Play Console and Apple Developer accounts.

This initial workspace is a scaffold, not a completed native build. Native platform folders, signed packages, device test reports, and store approvals are not included yet.
