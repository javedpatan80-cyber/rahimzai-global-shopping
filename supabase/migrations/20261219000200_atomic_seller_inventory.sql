-- RAHIMZAI GLOBAL SHOPPING: atomic seller inventory reservation
-- Apply AFTER seller-dashboard.sql, seller-orders.sql, and customer-accounts.sql.
-- This migration is intentionally separate: review and approve it before applying
-- to the production Supabase project.
--
-- NULL stock_quantity means the seller has not enabled stock tracking (unlimited).
-- A non-NULL quantity is reserved atomically when an order is placed. PostgreSQL's
-- row lock prevents two concurrent checkouts from selling the same final unit.

alter table public.seller_products
  add column if not exists stock_quantity integer;

do $
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.seller_products'::regclass
      and conname = 'seller_products_stock_quantity_nonnegative'
  ) then
    alter table public.seller_products
      add constraint seller_products_stock_quantity_nonnegative
      check (stock_quantity is null or stock_quantity >= 0);
  end if;
end;
$;

alter table public.seller_orders
  add column if not exists customer_id uuid references auth.users(id) on delete set null;

create or replace function public.place_seller_order_v2(
  p_product_id uuid,
  p_quantity integer,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_address text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  p public.seller_products%rowtype;
  code text;
  new_order public.seller_orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Please sign in to place an order';
  end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 100 then
    raise exception 'Quantity must be between 1 and 100';
  end if;
  if length(trim(coalesce(p_customer_name, ''))) < 2
     or length(trim(coalesce(p_customer_phone, ''))) < 5
     or length(trim(coalesce(p_delivery_address, ''))) < 4 then
    raise exception 'Please provide your name, phone and delivery address';
  end if;

  -- Lock the product row so concurrent orders cannot reserve the same stock.
  select sp.* into p
  from public.seller_products sp
  join public.seller_stores ss on ss.id = sp.store_id
  where sp.id = p_product_id
    and sp.is_active = true
    and ss.is_active = true
  for update of sp;

  if not found then
    raise exception 'This product is not available';
  end if;

  if p.stock_quantity is not null then
    if p.stock_quantity < p_quantity then
      raise exception 'Not enough stock. Available: %', p.stock_quantity;
    end if;

    update public.seller_products
    set stock_quantity = stock_quantity - p_quantity,
        updated_at = now()
    where id = p.id
    returning * into p;
  end if;

  code := 'RGS-' || upper(substr(md5(random()::text || clock_timestamp()::text), 1, 8));

  insert into public.seller_orders (
    store_id, seller_id, product_id, customer_id,
    product_name, customer_name, customer_phone, delivery_address,
    quantity, unit_price, currency, total, tracking_code
  ) values (
    p.store_id, p.seller_id, p.id, auth.uid(),
    p.name, trim(p_customer_name), trim(p_customer_phone), trim(p_delivery_address),
    p_quantity, p.price, p.currency, p.price * p_quantity, code
  ) returning * into new_order;

  return jsonb_build_object(
    'tracking_code', new_order.tracking_code,
    'total', new_order.total,
    'currency', new_order.currency,
    'remaining_stock', p.stock_quantity
  );
end;
$$;

revoke all on function public.place_seller_order_v2(uuid, integer, text, text, text)
  from public, anon, authenticated;
grant execute on function public.place_seller_order_v2(uuid, integer, text, text, text)
  to authenticated;
