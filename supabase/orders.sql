-- RAHIMZAI GLOBAL SHOPPING: customer orders
-- Run once in Supabase SQL Editor as project owner.
create table if not exists public.store_orders (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null check (length(trim(customer_name)) between 2 and 120),
  customer_phone text not null check (length(trim(customer_phone)) between 5 and 40),
  delivery_address text not null check (length(trim(delivery_address)) between 5 and 500),
  notes text not null default '',
  items jsonb not null check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) > 0),
  total numeric(12,2) not null check (total > 0),
  status text not null default 'pending' check (status in ('pending','confirmed','shipped','delivered','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.store_orders enable row level security;

drop policy if exists "Customers can submit orders" on public.store_orders;
create policy "Customers can submit orders"
on public.store_orders for insert to anon, authenticated
with check (
  status = 'pending'
  and total > 0
  and jsonb_typeof(items) = 'array'
  and jsonb_array_length(items) > 0
);

drop policy if exists "Admin can view orders" on public.store_orders;
create policy "Admin can view orders"
on public.store_orders for select to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');

drop policy if exists "Admin can update orders" on public.store_orders;
create policy "Admin can update orders"
on public.store_orders for update to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com')
with check (
  lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com'
  and status in ('pending','confirmed','shipped','delivered','cancelled')
);

grant insert on public.store_orders to anon, authenticated;
grant select, update on public.store_orders to authenticated;

-- Secure customer order tracking: both tracking code and phone are required.
alter table public.store_orders add column if not exists tracking_code text;
create unique index if not exists store_orders_tracking_code_uidx
on public.store_orders (tracking_code) where tracking_code is not null;

create or replace function public.track_store_order(p_tracking_code text, p_phone text)
returns jsonb
language sql
security definer
set search_path = public, pg_temp
as $$
  select jsonb_build_object(
    'tracking_code', tracking_code,
    'status', status,
    'created_at', created_at,
    'total', total,
    'items', items
  )
  from public.store_orders
  where tracking_code = upper(trim(p_tracking_code))
    and customer_phone = trim(p_phone)
  limit 1;
$$;

revoke all on function public.track_store_order(text, text) from public;
grant execute on function public.track_store_order(text, text) to anon, authenticated;
