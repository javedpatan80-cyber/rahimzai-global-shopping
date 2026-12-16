-- RAHIMZAI GLOBAL SHOPPING: secure admin product catalog
-- Run this once in Supabase SQL Editor as project owner.
create table if not exists public.store_products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  category text not null default 'Other',
  price numeric(12,2) not null default 0 check (price >= 0),
  image_url text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.store_products enable row level security;
drop policy if exists "Public can view active store products" on public.store_products;
create policy "Public can view active store products"
on public.store_products for select to anon, authenticated
using (is_active = true or lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');
drop policy if exists "Admin can insert store products" on public.store_products;
create policy "Admin can insert store products"
on public.store_products for insert to authenticated
with check (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');
drop policy if exists "Admin can update store products" on public.store_products;
create policy "Admin can update store products"
on public.store_products for update to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com')
with check (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');
drop policy if exists "Admin can delete store products" on public.store_products;
create policy "Admin can delete store products"
on public.store_products for delete to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('rahimzai-products','rahimzai-products',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true, file_size_limit=5242880, allowed_mime_types=array['image/jpeg','image/png','image/webp'];

drop policy if exists "Public can view Rahimzai product images" on storage.objects;
create policy "Public can view Rahimzai product images"
on storage.objects for select to anon, authenticated
using (bucket_id = 'rahimzai-products');
drop policy if exists "Admin can upload Rahimzai product images" on storage.objects;
create policy "Admin can upload Rahimzai product images"
on storage.objects for insert to authenticated
with check (bucket_id = 'rahimzai-products' and lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');
drop policy if exists "Admin can update Rahimzai product images" on storage.objects;
create policy "Admin can update Rahimzai product images"
on storage.objects for update to authenticated
using (bucket_id = 'rahimzai-products' and lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com')
with check (bucket_id = 'rahimzai-products' and lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');
drop policy if exists "Admin can delete Rahimzai product images" on storage.objects;
create policy "Admin can delete Rahimzai product images"
on storage.objects for delete to authenticated
using (bucket_id = 'rahimzai-products' and lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');
