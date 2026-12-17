create table if not exists public.seller_orders (
 id uuid primary key default gen_random_uuid(),
 store_id uuid not null references public.seller_stores(id) on delete cascade,
 seller_id uuid not null references auth.users(id) on delete cascade,
 product_id uuid references public.seller_products(id) on delete set null,
 product_name text not null,
 customer_name text not null,
 customer_phone text not null,
 delivery_address text not null,
 quantity integer not null check (quantity between 1 and 100),
 unit_price numeric(12,2) not null check (unit_price > 0),
 currency text not null check (currency ~ '^[A-Z]{3}$'),
 total numeric(14,2) not null check (total > 0),
 status text not null default 'pending' check (status in ('pending','confirmed','shipped','delivered','cancelled')),
 tracking_code text not null unique,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists seller_orders_store_created_idx on public.seller_orders(store_id,created_at desc);
alter table public.seller_orders enable row level security;
drop policy if exists "Seller can view own store orders" on public.seller_orders;
create policy "Seller can view own store orders" on public.seller_orders for select to authenticated using (seller_id=auth.uid());
drop policy if exists "Seller can update own store order status" on public.seller_orders;
create policy "Seller can update own store order status" on public.seller_orders for update to authenticated using (seller_id=auth.uid()) with check (seller_id=auth.uid());
grant select on public.seller_orders to authenticated;
grant update (status,updated_at) on public.seller_orders to authenticated;

create or replace function public.place_seller_order_v2(p_product_id uuid,p_quantity integer,p_customer_name text,p_customer_phone text,p_delivery_address text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare p public.seller_products%rowtype; code text; new_order public.seller_orders%rowtype;
begin
 if p_quantity is null or p_quantity<1 or p_quantity>100 then raise exception 'Quantity must be between 1 and 100'; end if;
 if length(trim(coalesce(p_customer_name,'')))<2 or length(trim(coalesce(p_customer_phone,'')))<5 or length(trim(coalesce(p_delivery_address,'')))<4 then raise exception 'Please provide your name, phone and delivery address'; end if;
 select sp.* into p from public.seller_products sp join public.seller_stores ss on ss.id=sp.store_id where sp.id=p_product_id and sp.is_active=true and ss.is_active=true;
 if not found then raise exception 'This product is not available'; end if;
 code:='RGS-'||upper(substr(md5(random()::text||clock_timestamp()::text),1,8));
 insert into public.seller_orders(store_id,seller_id,product_id,product_name,customer_name,customer_phone,delivery_address,quantity,unit_price,currency,total,tracking_code)
 values(p.store_id,p.seller_id,p.id,p.name,trim(p_customer_name),trim(p_customer_phone),trim(p_delivery_address),p_quantity,p.price,p.currency,p.price*p_quantity,code) returning * into new_order;
 return jsonb_build_object('tracking_code',new_order.tracking_code,'total',new_order.total,'currency',new_order.currency);
end; $$;
revoke all on function public.place_seller_order_v2(uuid,integer,text,text,text) from public;
grant execute on function public.place_seller_order_v2(uuid,integer,text,text,text) to anon,authenticated;

create or replace function public.track_seller_order(p_tracking_code text,p_phone text)
returns jsonb language sql security definer set search_path=public,pg_temp as $$
 select jsonb_build_object('tracking_code',o.tracking_code,'product_name',o.product_name,'quantity',o.quantity,'total',o.total,'currency',o.currency,'status',o.status,'created_at',o.created_at)
 from public.seller_orders o where upper(o.tracking_code)=upper(trim(p_tracking_code))
 and regexp_replace(o.customer_phone,'[^0-9]','','g')=regexp_replace(coalesce(p_phone,''),'[^0-9]','','g') limit 1;
$$;
revoke all on function public.track_seller_order(text,text) from public;
grant execute on function public.track_seller_order(text,text) to anon,authenticated;