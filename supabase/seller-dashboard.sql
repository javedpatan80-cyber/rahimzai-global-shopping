-- RAHIMZAI GLOBAL SHOPPING: approved seller shops and seller-owned products
-- Run in Supabase SQL Editor. Safe to run more than once.

create table if not exists public.seller_stores (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null unique references public.seller_applications(id) on delete cascade,
  store_name text not null,
  slug text not null unique,
  country text not null,
  description text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.seller_products (
  id uuid primary key default gen_random_uuid(),
  store_id uuid not null references public.seller_stores(id) on delete cascade,
  seller_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 2 and 160),
  price numeric(12,2) not null check (price > 0),
  currency text not null default 'USD' check (currency ~ '^[A-Z]{3}$'),
  category text not null default 'Other',
  description text not null default '',
  image_url text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists seller_products_store_idx on public.seller_products(store_id, created_at desc);
create index if not exists seller_products_seller_idx on public.seller_products(seller_id);

alter table public.seller_stores enable row level security;
alter table public.seller_products enable row level security;

create or replace function public.create_store_for_approved_seller()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  base_slug text;
  final_slug text;
begin
  if new.status = 'approved' and (tg_op = 'INSERT' or old.status is distinct from 'approved') then
    base_slug := trim(both '-' from regexp_replace(lower(coalesce(new.store_name, 'seller-store')), '[^a-z0-9]+', '-', 'g'));
    if base_slug = '' then base_slug := 'seller-store'; end if;
    final_slug := base_slug || '-' || substr(replace(new.id::text, '-', ''), 1, 8);
    insert into public.seller_stores (seller_id, store_name, slug, country, description)
    values (new.id, new.store_name, final_slug, new.country, coalesce(new.description, ''))
    on conflict (seller_id) do update
      set store_name = excluded.store_name,
          country = excluded.country,
          description = excluded.description,
          is_active = true,
          updated_at = now();
  elsif new.status <> 'approved' then
    update public.seller_stores set is_active = false, updated_at = now()
    where seller_id = new.id;
  end if;
  return new;
end;
$$;

drop trigger if exists seller_application_store_activation on public.seller_applications;
create trigger seller_application_store_activation
after insert or update of status on public.seller_applications
for each row execute function public.create_store_for_approved_seller();

-- Backfill sellers who were approved before this migration.
insert into public.seller_stores (seller_id, store_name, slug, country, description)
select a.id, a.store_name,
       trim(both '-' from regexp_replace(lower(a.store_name), '[^a-z0-9]+', '-', 'g')) || '-' || substr(replace(a.id::text, '-', ''), 1, 8),
       a.country, coalesce(a.description, '')
from public.seller_applications a
where a.status = 'approved'
on conflict (seller_id) do nothing;

drop policy if exists "Public can view active seller stores" on public.seller_stores;
create policy "Public can view active seller stores"
on public.seller_stores for select to anon, authenticated
using (is_active = true);

drop policy if exists "Seller can view own store" on public.seller_stores;
create policy "Seller can view own store"
on public.seller_stores for select to authenticated
using (seller_id = auth.uid());

drop policy if exists "Admin can manage seller stores" on public.seller_stores;
create policy "Admin can manage seller stores"
on public.seller_stores for all to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com')
with check (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');

drop policy if exists "Public can view active products from active stores" on public.seller_products;
create policy "Public can view active products from active stores"
on public.seller_products for select to anon, authenticated
using (is_active = true and exists (
  select 1 from public.seller_stores s where s.id = store_id and s.is_active = true
));

drop policy if exists "Approved seller can manage own products" on public.seller_products;
create policy "Approved seller can manage own products"
on public.seller_products for all to authenticated
using (
  seller_id = auth.uid()
  and exists (select 1 from public.seller_stores s where s.id = store_id and s.seller_id = auth.uid() and s.is_active = true)
)
with check (
  seller_id = auth.uid()
  and exists (select 1 from public.seller_stores s where s.id = store_id and s.seller_id = auth.uid() and s.is_active = true)
);

drop policy if exists "Admin can manage all seller products" on public.seller_products;
create policy "Admin can manage all seller products"
on public.seller_products for all to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com')
with check (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');

grant select on public.seller_stores to anon, authenticated;
-- Public visitors may read active products; only signed-in roles may attempt writes.
-- RLS still decides which authenticated seller/admin rows can be changed.
grant select on public.seller_products to anon, authenticated;
grant insert, update, delete on public.seller_products to authenticated;
