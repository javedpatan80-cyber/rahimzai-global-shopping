-- Restore the table privileges required for the existing RLS policies.
-- RLS remains enabled; these grants do not bypass row-level security.

grant select on table public.store_products to anon, authenticated;
grant insert, update, delete on table public.store_products to authenticated;

-- Allow an authenticated customer to create or repair only their own profile.
grant select, insert, update on table public.customer_profiles to authenticated;

drop policy if exists "Customers can insert own profile" on public.customer_profiles;
create policy "Customers can insert own profile"
  on public.customer_profiles
  for insert
  to authenticated
  with check (user_id = auth.uid());

-- Keep the existing SELECT and UPDATE ownership policies in place.
