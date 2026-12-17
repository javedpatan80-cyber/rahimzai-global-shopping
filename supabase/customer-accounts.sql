-- RAHIMZAI GLOBAL SHOPPING: customer accounts and account-owned order history
-- Run once in Supabase SQL Editor. Safe to re-run.
create table if not exists public.customer_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text not null default '',
  country text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.customer_profiles enable row level security;
drop policy if exists "Customers can view own profile" on public.customer_profiles;
create policy "Customers can view own profile" on public.customer_profiles
 for select to authenticated using (user_id = auth.uid());
drop policy if exists "Customers can update own profile" on public.customer_profiles;
create policy "Customers can update own profile" on public.customer_profiles
 for update to authenticated using (user_id = auth.uid())
 with check (user_id = auth.uid());
grant select, update on public.customer_profiles to authenticated;

create or replace function public.create_customer_profile_from_signup()
returns trigger language plpgsql security definer
set search_path=public,auth,pg_temp as $$
begin
 if coalesce(new.raw_user_meta_data->>'account_type','') = 'customer' then
  insert into public.customer_profiles(user_id,full_name,phone,country)
  values(new.id,
   coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'),''),''),
   coalesce(nullif(trim(new.raw_user_meta_data->>'phone'),''),''),
   coalesce(nullif(trim(new.raw_user_meta_data->>'country'),''),''))
  on conflict(user_id) do nothing;
 end if;
 return new;
end; $$;
drop trigger if exists on_auth_user_created_customer_profile on auth.users;
create trigger on_auth_user_created_customer_profile
after insert on auth.users for each row
execute function public.create_customer_profile_from_signup();

alter table public.store_orders add column if not exists customer_id uuid references auth.users(id) on delete set null;
drop policy if exists "Customers can submit orders" on public.store_orders;
create policy "Signed-in customers can submit orders" on public.store_orders
 for insert to authenticated with check (
  customer_id = auth.uid() and status = 'pending' and total > 0
  and jsonb_typeof(items) = 'array' and jsonb_array_length(items) > 0
 );
drop policy if exists "Customers can view own website orders" on public.store_orders;
create policy "Customers can view own website orders" on public.store_orders
 for select to authenticated using (customer_id = auth.uid());
revoke insert on public.store_orders from anon;
grant insert, select on public.store_orders to authenticated;

alter table public.seller_orders add column if not exists customer_id uuid references auth.users(id) on delete set null;
drop policy if exists "Customers can view own marketplace orders" on public.seller_orders;
create policy "Customers can view own marketplace orders" on public.seller_orders
 for select to authenticated using (customer_id = auth.uid());
grant select on public.seller_orders to authenticated;

create or replace function public.place_seller_order_v2(
 p_product_id uuid,p_quantity integer,p_customer_name text,p_customer_phone text,p_delivery_address text
) returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare p public.seller_products%rowtype; code text; new_order public.seller_orders%rowtype;
begin
 if auth.uid() is null then raise exception 'Please sign in to place an order'; end if;
 if p_quantity is null or p_quantity<1 or p_quantity>100 then raise exception 'Quantity must be between 1 and 100'; end if;
 if length(trim(coalesce(p_customer_name,'')))<2 or length(trim(coalesce(p_customer_phone,'')))<5 or length(trim(coalesce(p_delivery_address,'')))<4 then raise exception 'Please provide your name, phone and delivery address'; end if;
 select sp.* into p from public.seller_products sp join public.seller_stores ss on ss.id=sp.store_id
 where sp.id=p_product_id and sp.is_active=true and ss.is_active=true;
 if not found then raise exception 'This product is not available'; end if;
 code:='RGS-'||upper(substr(md5(random()::text||clock_timestamp()::text),1,8));
 insert into public.seller_orders(store_id,seller_id,product_id,customer_id,product_name,customer_name,customer_phone,delivery_address,quantity,unit_price,currency,total,tracking_code)
 values(p.store_id,p.seller_id,p.id,auth.uid(),p.name,trim(p_customer_name),trim(p_customer_phone),trim(p_delivery_address),p_quantity,p.price,p.currency,p.price*p_quantity,code)
 returning * into new_order;
 return jsonb_build_object('tracking_code',new_order.tracking_code,'total',new_order.total,'currency',new_order.currency);
end; $$;
revoke all on function public.place_seller_order_v2(uuid,integer,text,text,text) from public;
grant execute on function public.place_seller_order_v2(uuid,integer,text,text,text) to authenticated;
