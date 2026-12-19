# Seller lifecycle integration audit — 2026-12-19

Status: read-only production inspection plus repository code review. No production database, settings, or live application changes were made.

## Scope reviewed

- The live `index.html` seller registration and seller sign-in handlers on `main`.
- Live production PostgreSQL trigger definitions, trigger-function definitions, table constraints, RLS policies, and migration history.
- The `supabase/seller-dashboard.sql` seller store/product schema and approval trigger on the PR branch.

## Confirmed registration and persistence path

1. `registerSeller()` calls Supabase Auth `signUp()` and places seller details in Auth user metadata: `account_type`, `owner_name`, `store_name`, `country`, `phone`, and `store_description`.
2. Production has an `AFTER INSERT ON auth.users` trigger named `on_auth_user_created_seller_application`, which calls `public.create_seller_application_from_signup()`.
3. That trigger function checks `new.raw_user_meta_data->>'account_type' = 'seller'`, inserts one `public.seller_applications` row using `new.id`, and hard-codes `status = 'pending'`. `ON CONFLICT (id) DO NOTHING` makes the insert idempotent for that Auth user.
4. The function is `SECURITY DEFINER`, has a fixed `search_path = public, auth, pg_temp`, and its inspected ACL grants EXECUTE only to `postgres`; it is invoked by the trigger, not exposed as a direct public RPC.
5. Production constraints enforce non-empty/minimum and maximum lengths for owner name, store name, country, and phone, and restrict status to `pending`, `approved`, or `rejected`.
6. `sellerLogin()` requires an application row matching the Auth user ID with status `approved`, then an active store belonging to that same ID.
7. Production has an `AFTER INSERT OR UPDATE OF status` trigger on `seller_applications` calling `create_store_for_approved_seller()`. The function creates or reactivates the seller's unique store when status becomes approved, and deactivates it when status is not approved. Its inspected ACL grants EXECUTE only to `postgres`; it uses a fixed `search_path = public, pg_temp`.

## Production RLS observations

- Sellers can select only their own application row (`auth.uid() = id`).
- The admin application SELECT/UPDATE policy currently identifies the administrator by a fixed email address in the JWT.
- Seller-store public SELECT is restricted to active stores; sellers can select their own store.
- The admin store-management policy also relies on the fixed email address.
- These policies confirm that the seller application flow has a database persistence mechanism, but do not establish that every browser/email-confirmation scenario has been integration-tested.

## Remaining verification required before release

- Run an end-to-end test in a non-production environment: seller signup with email confirmation, verify exactly one pending application, reject seller login while pending, approve application, verify exactly one active store, reject/deactivate behavior, duplicate/retry handling, and seller product ownership.
- Test malformed/overlong metadata to confirm signup failures are handled cleanly and do not leave misleading success messages.
- Verify that no other policy or RPC path allows a seller to approve themselves or activate a store.
- Replace fixed-email administrator checks with a server-managed role/membership model across all relevant policies and RPCs; do this consistently, not as a UI-only change.
- Review public order-tracking functions for minimal response data and abuse/rate controls.
- Verify seller order status transitions and inventory decrement behavior with concurrent checkout tests.
- Enable leaked-password protection only after confirming registration and password-reset flows.

## Release decision

The previously suspected missing Auth-to-application provisioning trigger is **not present as a production gap**: read-only inspection confirmed the trigger and function described above. However, the complete seller lifecycle remains a release gate until end-to-end integration tests demonstrate the signup, pending, approval, store activation, rejection, and product-ownership paths. This audit does not claim those tests have been run.
