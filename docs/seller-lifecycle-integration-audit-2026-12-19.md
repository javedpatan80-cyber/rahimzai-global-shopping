# Seller lifecycle integration audit — 2026-12-19

Status: code review only. No production database or live application changes were made.

## Scope reviewed

- The live `index.html` seller registration and seller sign-in handlers on `main`.
- The `supabase/seller-dashboard.sql` seller store/product schema and approval trigger on the PR branch.
- The current seller approval UI handlers on `main`.

## Confirmed application behavior

1. `registerSeller()` calls Supabase Auth `signUp()` and places seller details in Auth user metadata: `account_type`, `owner_name`, `store_name`, `country`, `phone`, and `store_description`.
2. After sign-up, the browser displays a pending-approval message. That message alone does not prove that a row was created in `public.seller_applications`.
3. `sellerLogin()` signs in, then requires a `seller_applications` row whose `id` equals the Auth user ID and whose status is `approved`. It then requires an active `seller_stores` row whose `seller_id` equals that same user ID.
4. `create_store_for_approved_seller()` creates a store only after an existing `seller_applications` row is inserted or its status changes to `approved`.
5. The admin page reads `seller_applications` and updates its status. The database RLS/RPC layer, not the UI, must be the final authority for who can make that update.

## Critical integration gap to verify before release

The reviewed repository SQL file creates the store/product tables and the approved-seller-to-store trigger, but does not create the Auth-user-to-seller-application provisioning trigger. The reviewed browser sign-up handler does not explicitly insert a `seller_applications` row either.

Therefore, successful Auth registration and the browser's “application submitted” message are not sufficient evidence that the application is actually persisted. This could be supplied by a separate trigger or migration already present in the live database, but that mechanism was not established by this repository review. Do not assume it exists or add a second trigger blindly.

## Required safe resolution

- Inspect the live `seller_applications` table definition, existing triggers on `auth.users`, and migration history in read-only mode.
- Confirm whether a new Auth user with `raw_user_meta_data.account_type = 'seller'` creates exactly one pending application.
- If provisioning is missing, design one narrowly scoped database trigger/function that:
  - accepts seller application fields only from the new Auth user's metadata;
  - always sets `status = 'pending'` server-side (never trust a client-supplied status);
  - binds application `id` to `new.id`;
  - validates required field lengths and normalizes the email/phone inputs as appropriate;
  - is idempotent for the Auth user ID;
  - uses a fixed safe `search_path`;
  - cannot approve a seller or activate a store;
  - has no public direct EXECUTE grant.
- Test registration, email confirmation, duplicate/retry behavior, pending sign-in rejection, approval, store auto-creation, rejected application, and seller product ownership in a non-production environment.
- Only then prepare a migration and obtain explicit approval before applying it to production.

## Other release gates

- Replace the fixed-email administrator checks with a server-managed role/membership model across all relevant policies and RPCs; do this consistently, not as a UI-only change.
- Review public order-tracking functions for minimal response data and abuse/rate controls.
- Verify that seller status changes and store activation are atomic and cannot be self-approved.
- Verify seller order status transitions and inventory decrement behavior with concurrent checkout tests.
- Enable leaked-password protection only after confirming registration and password-reset flows.

## Release decision

Seller registration, approval, and activation must remain a release blocker until the Auth-to-application persistence path is demonstrated with a real integration test. This audit does not claim the gap is present in production; it records that the repository review alone cannot prove the required provisioning path.
