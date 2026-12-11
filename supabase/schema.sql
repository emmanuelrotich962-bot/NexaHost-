-- NexaHost Supabase starter schema
-- Run this entire file in Supabase Dashboard -> SQL Editor -> New query.
-- After creating your account, promote your own profile to admin using the
-- one-time SQL command in the README. Never expose a service-role key in browser code.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text,
  role text not null default 'customer' check (role in ('customer','admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.is_nexahost_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create or replace function public.create_nexahost_profile()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', ''))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_nexahost_auth_user_created on auth.users;
create trigger on_nexahost_auth_user_created
after insert on auth.users
for each row execute procedure public.create_nexahost_profile();

create or replace function public.protect_nexahost_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.role is distinct from old.role and not public.is_nexahost_admin() then
    raise exception 'Only a NexaHost administrator can change account roles.';
  end if;
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists protect_nexahost_role on public.profiles;
create trigger protect_nexahost_role
before update on public.profiles
for each row execute procedure public.protect_nexahost_profile_role();

create table if not exists public.domain_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  domain_name text not null,
  registration_years integer not null default 1 check (registration_years between 1 and 10),
  status text not null default 'pending' check (status in ('pending','processing','active','failed','cancelled')),
  amount numeric(12,2) not null default 0 check (amount >= 0),
  currency text not null default 'USD',
  created_at timestamptz not null default now()
);

create table if not exists public.hosting_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  plan_name text not null,
  billing_period text not null default 'monthly' check (billing_period in ('monthly','yearly')),
  website_domain text,
  status text not null default 'pending' check (status in ('pending','processing','active','suspended','cancelled')),
  amount numeric(12,2) not null default 0 check (amount >= 0),
  currency text not null default 'USD',
  created_at timestamptz not null default now()
);

create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null,
  message text not null,
  status text not null default 'open' check (status in ('open','in_progress','resolved','closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists domain_orders_user_id_idx on public.domain_orders(user_id);
create index if not exists hosting_orders_user_id_idx on public.hosting_orders(user_id);
create index if not exists support_tickets_user_id_idx on public.support_tickets(user_id);

alter table public.profiles enable row level security;
alter table public.domain_orders enable row level security;
alter table public.hosting_orders enable row level security;
alter table public.support_tickets enable row level security;

drop policy if exists "Profiles: read own or admin" on public.profiles;
create policy "Profiles: read own or admin" on public.profiles
for select to authenticated
using (id = auth.uid() or public.is_nexahost_admin());

drop policy if exists "Profiles: update own or admin" on public.profiles;
create policy "Profiles: update own or admin" on public.profiles
for update to authenticated
using (id = auth.uid() or public.is_nexahost_admin())
with check (id = auth.uid() or public.is_nexahost_admin());

drop policy if exists "Domain orders: customer or admin read" on public.domain_orders;
create policy "Domain orders: customer or admin read" on public.domain_orders
for select to authenticated
using (user_id = auth.uid() or public.is_nexahost_admin());

drop policy if exists "Domain orders: customer create" on public.domain_orders;
create policy "Domain orders: customer create" on public.domain_orders
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Domain orders: admin manage" on public.domain_orders;
create policy "Domain orders: admin manage" on public.domain_orders
for all to authenticated
using (public.is_nexahost_admin())
with check (public.is_nexahost_admin());

drop policy if exists "Hosting orders: customer or admin read" on public.hosting_orders;
create policy "Hosting orders: customer or admin read" on public.hosting_orders
for select to authenticated
using (user_id = auth.uid() or public.is_nexahost_admin());

drop policy if exists "Hosting orders: customer create" on public.hosting_orders;
create policy "Hosting orders: customer create" on public.hosting_orders
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Hosting orders: admin manage" on public.hosting_orders;
create policy "Hosting orders: admin manage" on public.hosting_orders
for all to authenticated
using (public.is_nexahost_admin())
with check (public.is_nexahost_admin());

drop policy if exists "Support: customer or admin read" on public.support_tickets;
create policy "Support: customer or admin read" on public.support_tickets
for select to authenticated
using (user_id = auth.uid() or public.is_nexahost_admin());

drop policy if exists "Support: customer create" on public.support_tickets;
create policy "Support: customer create" on public.support_tickets
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Support: admin manage" on public.support_tickets;
create policy "Support: admin manage" on public.support_tickets
for all to authenticated
using (public.is_nexahost_admin())
with check (public.is_nexahost_admin());

-- IMPORTANT: A project owner must manually grant the first admin role.
-- See README.md for the safe one-time SQL command.


-- Portal profile fields used by the customer account page.
-- Safe to run on an existing NexaHost database as well as a fresh setup.
alter table public.profiles
  add column if not exists address text;

-- Keep profile text fields within sensible limits.
alter table public.profiles
  add constraint profiles_full_name_length check (full_name is null or char_length(full_name) <= 100);
