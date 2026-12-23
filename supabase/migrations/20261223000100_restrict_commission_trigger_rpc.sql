-- RAHIMZAI GLOBAL SHOPPING
-- Draft only: restrict direct client RPC execution of a trigger-only function.
-- Reviewed against production metadata on 2026-12-23.
-- DO NOT APPLY until tested on an isolated staging database and reviewed.
--
-- The function is attached to seller_orders by
-- trg_record_seller_commission_on_delivery. Trigger invocation does not require
-- client roles to retain direct EXECUTE permission.
--
-- Expected effect:
--   * anon/authenticated/PUBLIC cannot invoke this trigger-only function as RPC.
--   * The existing trigger remains installed and continues to run.
--
-- Rollback (only if a verified dependency requires it):
--   GRANT EXECUTE ON FUNCTION public.record_seller_commission_on_delivery()
--     TO authenticated;
-- Do not grant to anon without a documented requirement.

begin;

revoke all privileges
on function public.record_seller_commission_on_delivery()
from public, anon, authenticated;

commit;

-- Post-apply verification (run manually in SQL editor):
-- 1. Confirm trigger still exists and is enabled:
-- select t.tgname, t.tgenabled
-- from pg_trigger t
-- join pg_class c on c.oid = t.tgrelid
-- join pg_namespace n on n.oid = c.relnamespace
-- where n.nspname = 'public'
--   and c.relname = 'seller_orders'
--   and t.tgname = 'trg_record_seller_commission_on_delivery';
--
-- 2. Confirm client roles no longer have EXECUTE:
-- select has_function_privilege('anon',
--   'public.record_seller_commission_on_delivery()', 'EXECUTE') as anon_can_execute,
--        has_function_privilege('authenticated',
--   'public.record_seller_commission_on_delivery()', 'EXECUTE') as authenticated_can_execute;
--
-- 3. In staging, create a seller order and transition it to delivered;
-- verify exactly one commission ledger row is recorded, and test repeat
-- delivery/status updates for idempotency before any production rollout.
