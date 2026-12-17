-- RAHIMZAI GLOBAL SHOPPING: safe seller order status workflow
-- Sellers may change only their own order status through the guarded RPC.
-- Cancelling a stock-tracked order restores its reserved quantity exactly once.

create or replace function public.seller_update_order_status(p_order_id uuid, p_status text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_order public.seller_orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Please sign in to manage orders'; end if;
  if p_status not in ('pending','confirmed','shipped','delivered','cancelled') then
    raise exception 'Invalid order status';
  end if;
  select * into v_order from public.seller_orders
  where id=p_order_id and seller_id=auth.uid() for update;
  if not found then raise exception 'Order not found or access denied'; end if;
  if v_order.status=p_status then
    return jsonb_build_object('id',v_order.id,'status',v_order.status,'tracking_code',v_order.tracking_code);
  end if;
  if not (
    (v_order.status='pending' and p_status in ('confirmed','cancelled')) or
    (v_order.status='confirmed' and p_status in ('shipped','cancelled')) or
    (v_order.status='shipped' and p_status='delivered')
  ) then raise exception 'This order status transition is not allowed'; end if;
  update public.seller_orders set status=p_status,updated_at=now() where id=p_order_id;
  if p_status='cancelled' and v_order.product_id is not null then
    update public.seller_products
    set stock_quantity=stock_quantity+v_order.quantity,updated_at=now()
    where id=v_order.product_id and stock_quantity is not null;
  end if;
  return jsonb_build_object('id',v_order.id,'status',p_status,'tracking_code',v_order.tracking_code);
end;
$$;
revoke all on function public.seller_update_order_status(uuid,text) from public,anon;
grant execute on function public.seller_update_order_status(uuid,text) to authenticated;
drop policy if exists "Seller can update own store order status" on public.seller_orders;

create or replace function public.admin_update_seller_order_status(p_order_id uuid, p_status text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_order public.seller_orders%rowtype;
begin
  if auth.uid() is null or lower(coalesce(auth.jwt()->>'email','')) <> 'javedpatan80@gmail.com' then
    raise exception 'Administrator access required';
  end if;
  if p_status not in ('pending','confirmed','shipped','delivered','cancelled') then
    raise exception 'Invalid order status';
  end if;
  select * into v_order from public.seller_orders where id=p_order_id for update;
  if not found then raise exception 'Order not found'; end if;
  if v_order.status<>p_status and not (
    (v_order.status='pending' and p_status in ('confirmed','cancelled')) or
    (v_order.status='confirmed' and p_status in ('shipped','cancelled')) or
    (v_order.status='shipped' and p_status='delivered')
  ) then raise exception 'This order status transition is not allowed'; end if;
  if v_order.status<>p_status then
    update public.seller_orders set status=p_status,updated_at=now() where id=p_order_id;
    if p_status='cancelled' and v_order.product_id is not null then
      update public.seller_products
      set stock_quantity=stock_quantity+v_order.quantity,updated_at=now()
      where id=v_order.product_id and stock_quantity is not null;
    end if;
  end if;
  return jsonb_build_object('id',v_order.id,'tracking_code',v_order.tracking_code,
    'customer_name',v_order.customer_name,'customer_phone',v_order.customer_phone,
    'product_name',v_order.product_name,'status',p_status,'total',v_order.total,'currency',v_order.currency);
end;
$$;
revoke all on function public.admin_update_seller_order_status(uuid,text) from public,anon;
grant execute on function public.admin_update_seller_order_status(uuid,text) to authenticated;
