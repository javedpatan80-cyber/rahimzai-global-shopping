-- RAHIMZAI GLOBAL SHOPPING: RPC privilege hardening
-- Trigger functions are callable only by their owning trigger mechanism.
-- Public tracking remains available only when both tracking code and phone match.
revoke execute on function public.admin_list_seller_orders() from public, anon, authenticated;
revoke execute on function public.admin_update_seller_order_status(uuid,text) from public, anon, authenticated;
revoke execute on function public.create_customer_profile_from_signup() from public, anon, authenticated;
revoke execute on function public.create_seller_application_from_signup() from public, anon, authenticated;
revoke execute on function public.create_store_for_approved_seller() from public, anon, authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.place_seller_order(uuid,integer,text,text,text) from public, anon, authenticated;
revoke execute on function public.place_seller_order_v2(uuid,integer,text,text,text) from public, anon, authenticated;
revoke execute on function public.track_seller_order(text,text) from public, anon, authenticated;
revoke execute on function public.track_store_order(text,text) from public, anon, authenticated;

grant execute on function public.admin_list_seller_orders() to authenticated;
grant execute on function public.admin_update_seller_order_status(uuid,text) to authenticated;
grant execute on function public.place_seller_order_v2(uuid,integer,text,text,text) to authenticated;
grant execute on function public.track_seller_order(text,text) to anon, authenticated;
grant execute on function public.track_store_order(text,text) to anon, authenticated;
