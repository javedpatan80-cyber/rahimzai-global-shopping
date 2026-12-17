-- Secure admin-only access to all marketplace seller orders.
create or replace function public.admin_list_seller_orders()
returns jsonb
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare result jsonb;
begin
 if auth.uid() is null or lower(coalesce(auth.jwt()->>'email','')) <> 'javedpatan80@gmail.com' then
  raise exception 'Administrator access required';
 end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',o.id,'tracking_code',o.tracking_code,'store_id',o.store_id,
  'seller_id',o.seller_id,'product_name',o.product_name,
  'customer_name',o.customer_name,'customer_phone',o.customer_phone,
  'delivery_address',o.delivery_address,'quantity',o.quantity,
  'unit_price',o.unit_price,'currency',o.currency,'total',o.total,
  'status',o.status,'created_at',o.created_at,
  'store_name',s.store_name
 ) order by o.created_at desc),'[]'::jsonb)
 into result
 from public.seller_orders o
 left join public.seller_stores s on s.id=o.store_id;
 return result;
end;
$$;

create or replace function public.admin_update_seller_order_status(p_order_id uuid,p_status text)
returns jsonb
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare result jsonb;
begin
 if auth.uid() is null or lower(coalesce(auth.jwt()->>'email','')) <> 'javedpatan80@gmail.com' then
  raise exception 'Administrator access required';
 end if;
 if p_status not in ('pending','confirmed','shipped','delivered','cancelled') then
  raise exception 'Invalid order status';
 end if;
 update public.seller_orders
 set status=p_status,updated_at=now()
 where id=p_order_id;
 if not found then raise exception 'Order not found'; end if;
 select jsonb_build_object(
  'id',o.id,'tracking_code',o.tracking_code,'customer_name',o.customer_name,
  'customer_phone',o.customer_phone,'product_name',o.product_name,
  'status',o.status,'total',o.total,'currency',o.currency
 ) into result
 from public.seller_orders o where o.id=p_order_id;
 return result;
end;
$$;

revoke all on function public.admin_list_seller_orders() from public;
revoke all on function public.admin_update_seller_order_status(uuid,text) from public;
grant execute on function public.admin_list_seller_orders() to authenticated;
grant execute on function public.admin_update_seller_order_status(uuid,text) to authenticated;
