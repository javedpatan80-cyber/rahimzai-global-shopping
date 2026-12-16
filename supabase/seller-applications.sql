-- RAHIMZAI GLOBAL SHOPPING: seller applications with owner approval
-- Run this script in Supabase SQL Editor as project owner.
create table if not exists public.seller_applications (
  id uuid primary key references auth.users(id) on delete cascade,
  owner_name text not null check (length(trim(owner_name)) between 2 and 120),
  store_name text not null check (length(trim(store_name)) between 2 and 120),
  country text not null check (length(trim(country)) between 2 and 100),
  phone text not null check (length(trim(phone)) between 5 and 40),
  description text not null default '',
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.seller_applications enable row level security;

create or replace function public.create_seller_application_from_signup()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if coalesce(new.raw_user_meta_data->>'account_type','') = 'seller' then
    insert into public.seller_applications
      (id, owner_name, store_name, country, phone, description, status)
    values (
      new.id,
      coalesce(nullif(trim(new.raw_user_meta_data->>'owner_name'),''), 'Seller'),
      coalesce(nullif(trim(new.raw_user_meta_data->>'store_name'),''), 'My Store'),
      coalesce(nullif(trim(new.raw_user_meta_data->>'country'),''), 'Not provided'),
      coalesce(nullif(trim(new.raw_user_meta_data->>'phone'),''), 'Not provided'),
      coalesce(new.raw_user_meta_data->>'store_description',''),
      'pending'
    )
    on conflict (id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_seller_application on auth.users;
create trigger on_auth_user_created_seller_application
after insert on auth.users
for each row execute procedure public.create_seller_application_from_signup();

drop policy if exists "Sellers can view their own application" on public.seller_applications;
create policy "Sellers can view their own application"
on public.seller_applications for select to authenticated
using (auth.uid() = id);

drop policy if exists "Admin can view all seller applications" on public.seller_applications;
create policy "Admin can view all seller applications"
on public.seller_applications for select to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');

drop policy if exists "Admin can update seller applications" on public.seller_applications;
create policy "Admin can update seller applications"
on public.seller_applications for update to authenticated
using (lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com')
with check (status in ('pending','approved','rejected')
  and lower(coalesce(auth.jwt()->>'email','')) = 'javedpatan80@gmail.com');

grant select on public.seller_applications to authenticated;
grant update on public.seller_applications to authenticated;
