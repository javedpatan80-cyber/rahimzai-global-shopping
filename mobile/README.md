# RAHIMZAI GLOBAL SHOPPING — Mobile workspace

This folder is the initial Capacitor workspace for the Android and iOS apps.

## Online-only behavior

- The app opens the live HTTPS marketplace: https://rahimzai-global-shopping.vercel.app
- The live website and its existing Supabase backend remain the single source of truth.
- An internet connection is required for all marketplace activity.
- No service worker, offline cache, offline order queue, or offline synchronization is included.
- HTTP cleartext and Android mixed content are disabled.

The local `www/index.html` is a minimal online-required fallback asset. It is not an offline version of the marketplace and stores no user or order data.

## Test the Android debug APK

The Android workflow creates a temporary debug APK artifact for testing. To test it on an Android phone:

1. Open the repository's Pull requests page and select the mobile workspace pull request.
2. Open its latest successful **Android debug build** workflow run.
3. Download the `rahimzai-global-shopping-android-debug` artifact and extract the ZIP.
4. Transfer or open `app-debug.apk` on the Android phone.
5. If Android asks, allow installation from the browser or file manager used to open the APK, then install it.
6. Connect to the internet, open the app, and test sign-in, browsing, and ordering.

Only install this test APK if it came from this project's GitHub Actions workflow. It is a debug/testing build, not a Play Store release. Workflow artifacts expire after a short retention period and may need to be rebuilt.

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

This workspace now produces an unsigned Android debug APK and an unsigned iOS Simulator app through GitHub Actions. The generated native platform folders are build outputs and are not committed to the repository. The Android APK is for testing only; the iOS artifact targets the Simulator, not a physical iPhone. Signed release packages, physical-device test reports, and App Store / Play Store approvals are not included yet.
