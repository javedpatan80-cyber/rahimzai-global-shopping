create table if not exists public.marketplace_settings (
 id boolean primary key default true check (id=true),
 commission_percent numeric(5,2) not null default 0 check (commission_percent>=0 and commission_percent<=30),
 updated_at timestamptz not null default now()
);
insert into public.marketplace_settings(id,commission_percent) values(true,0) on conflict(id) do nothing;
create table if not exists public.seller_commissions (
 id uuid primary key default gen_random_uuid(),
 order_id uuid not null unique references public.seller_orders(id) on delete restrict,
 seller_id uuid not null, store_id uuid not null,
 order_total numeric(12,2) not null, commission_percent numeric(5,2) not null,
 commission_amount numeric(12,2) not null, seller_amount numeric(12,2) not null,
 currency text not null default 'USD', created_at timestamptz not null default now()
);
alter table public.marketplace_settings enable row level security;
alter table public.seller_commissions enable row level security;
drop policy if exists "Admin reads marketplace settings" on public.marketplace_settings;
create policy "Admin reads marketplace settings" on public.marketplace_settings for select to authenticated using(lower(coalesce(auth.jwt()->>'email',''))='javedpatan80@gmail.com');
drop policy if exists "Admin reads commissions and sellers read own" on public.seller_commissions;
create policy "Admin reads commissions and sellers read own" on public.seller_commissions for select to authenticated using(lower(coalesce(auth.jwt()->>'email',''))='javedpatan80@gmail.com' or seller_id=(select auth.uid()));
grant select on public.marketplace_settings to authenticated;
grant select on public.seller_commissions to authenticated;
revoke all on public.marketplace_settings from anon;
revoke all on public.seller_commissions from anon;
create or replace function public.admin_set_marketplace_commission(p_percent numeric) returns numeric language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null or lower(coalesce(auth.jwt()->>'email',''))<>'javedpatan80@gmail.com' then raise exception 'Administrator access required'; end if;
 if p_percent is null or p_percent<0 or p_percent>30 then raise exception 'Commission must be between 0 and 30 percent'; end if;
 insert into public.marketplace_settings(id,commission_percent,updated_at) values(true,round(p_percent,2),now())
 on conflict(id) do update set commission_percent=excluded.commission_percent,updated_at=now();
 return round(p_percent,2);
end; $$;
revoke all on function public.admin_set_marketplace_commission(numeric) from public,anon;
grant execute on function public.admin_set_marketplace_commission(numeric) to authenticated;
create or replace function public.record_seller_commission_on_delivery() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare v_percent numeric(5,2); v_total numeric(12,2); v_commission numeric(12,2);
begin
 if new.status='delivered' and old.status is distinct from 'delivered' then
  select commission_percent into v_percent from public.marketplace_settings where id=true;
  v_percent:=coalesce(v_percent,0);
  if v_percent>0 then
   v_total:=greatest(coalesce(new.total,0),0); v_commission:=round(v_total*v_percent/100,2);
   insert into public.seller_commissions(order_id,seller_id,store_id,order_total,commission_percent,commission_amount,seller_amount,currency)
   values(new.id,new.seller_id,new.store_id,v_total,v_percent,v_commission,v_total-v_commission,coalesce(new.currency,'USD'))
   on conflict(order_id) do nothing;
  end if;
 end if;
 return new;
end; $$;
drop trigger if exists trg_record_seller_commission_on_delivery on public.seller_orders;
create trigger trg_record_seller_commission_on_delivery after update of status on public.seller_orders for each row execute function public.record_seller_commission_on_delivery();