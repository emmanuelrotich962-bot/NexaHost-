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

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.is_nexahost_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select auth.uid() is not null and exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$fn$;
revoke all on function private.is_nexahost_admin() from public, anon;
grant execute on function private.is_nexahost_admin() to authenticated;

create or replace function private.create_nexahost_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  insert into public.profiles (id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', ''))
  on conflict (id) do nothing;
  return new;
end;
$fn$;

drop trigger if exists on_nexahost_auth_user_created on auth.users;
create trigger on_nexahost_auth_user_created
after insert on auth.users
for each row execute function private.create_nexahost_profile();
revoke all on function private.create_nexahost_profile() from public, anon, authenticated;

create or replace function private.protect_nexahost_profile_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.role is distinct from old.role and not private.is_nexahost_admin() then
    raise exception 'Only a NexaHost administrator can change account roles.';
  end if;
  new.updated_at = now();
  return new;
end;
$fn$;

drop trigger if exists protect_nexahost_role on public.profiles;
create trigger protect_nexahost_role
before update on public.profiles
for each row execute function private.protect_nexahost_profile_role();
revoke all on function private.protect_nexahost_profile_role() from public, anon, authenticated;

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
using (id = auth.uid() or private.is_nexahost_admin());

drop policy if exists "Profiles: update own or admin" on public.profiles;
create policy "Profiles: update own or admin" on public.profiles
for update to authenticated
using (id = auth.uid() or private.is_nexahost_admin())
with check (id = auth.uid() or private.is_nexahost_admin());

drop policy if exists "Domain orders: customer or admin read" on public.domain_orders;
create policy "Domain orders: customer or admin read" on public.domain_orders
for select to authenticated
using (user_id = auth.uid() or private.is_nexahost_admin());

drop policy if exists "Domain orders: customer create" on public.domain_orders;
create policy "Domain orders: customer create" on public.domain_orders
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Domain orders: admin manage" on public.domain_orders;
create policy "Domain orders: admin manage" on public.domain_orders
for all to authenticated
using (private.is_nexahost_admin())
with check (private.is_nexahost_admin());

drop policy if exists "Hosting orders: customer or admin read" on public.hosting_orders;
create policy "Hosting orders: customer or admin read" on public.hosting_orders
for select to authenticated
using (user_id = auth.uid() or private.is_nexahost_admin());

drop policy if exists "Hosting orders: customer create" on public.hosting_orders;
create policy "Hosting orders: customer create" on public.hosting_orders
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Hosting orders: admin manage" on public.hosting_orders;
create policy "Hosting orders: admin manage" on public.hosting_orders
for all to authenticated
using (private.is_nexahost_admin())
with check (private.is_nexahost_admin());

drop policy if exists "Support: customer or admin read" on public.support_tickets;
create policy "Support: customer or admin read" on public.support_tickets
for select to authenticated
using (user_id = auth.uid() or private.is_nexahost_admin());

drop policy if exists "Support: customer create" on public.support_tickets;
create policy "Support: customer create" on public.support_tickets
for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Support: admin manage" on public.support_tickets;
create policy "Support: admin manage" on public.support_tickets
for all to authenticated
using (private.is_nexahost_admin())
with check (private.is_nexahost_admin());

-- IMPORTANT: A project owner must manually grant the first admin role.
-- See README.md for the safe one-time SQL command.


-- Portal profile fields used by the customer account page.
-- Safe to run on an existing NexaHost database as well as a fresh setup.
alter table public.profiles
  add column if not exists address text;


-- NexaHost domain infrastructure: shared DNS control-plane tables.
-- These records are stored in Supabase; they are not published to public DNS
-- until a separately secured authoritative DNS integration is deployed.
create table if not exists public.dns_zones (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 zone_name text not null,
 status text not null default 'pending' check(status in ('pending','configured','published','suspended')),
 created_at timestamptz not null default now(),
 unique(user_id,zone_name)
);
create table if not exists public.dns_records (
 id uuid primary key default gen_random_uuid(),
 zone_id uuid not null references public.dns_zones(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 record_name text not null default '@',
 record_type text not null check(record_type in ('A','AAAA','CNAME','MX','TXT','NS','CAA','SRV')),
 record_content text not null,
 ttl integer not null default 3600 check(ttl between 60 and 86400),
 created_at timestamptz not null default now()
);
create index if not exists dns_zones_user_id_idx on public.dns_zones(user_id);
create index if not exists dns_records_zone_id_idx on public.dns_records(zone_id);
alter table public.dns_zones enable row level security;
alter table public.dns_records enable row level security;

drop policy if exists "DNS zones read own or admin" on public.dns_zones;
create policy "DNS zones read own or admin" on public.dns_zones for select to authenticated
using(user_id=auth.uid() or private.is_nexahost_admin());
drop policy if exists "DNS zones create own" on public.dns_zones;
create policy "DNS zones create own" on public.dns_zones for insert to authenticated
with check(user_id=auth.uid());
drop policy if exists "DNS zones owner or admin update" on public.dns_zones;
create policy "DNS zones owner or admin update" on public.dns_zones for update to authenticated
using(user_id=auth.uid() or private.is_nexahost_admin())
with check(user_id=auth.uid() or private.is_nexahost_admin());
drop policy if exists "DNS zones owner or admin delete" on public.dns_zones;
create policy "DNS zones owner or admin delete" on public.dns_zones for delete to authenticated
using(user_id=auth.uid() or private.is_nexahost_admin());

drop policy if exists "DNS records read own or admin" on public.dns_records;
create policy "DNS records read own or admin" on public.dns_records for select to authenticated
using(user_id=auth.uid() or private.is_nexahost_admin());
drop policy if exists "DNS records create in own zone" on public.dns_records;
create policy "DNS records create in own zone" on public.dns_records for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.dns_zones z where z.id=zone_id and z.user_id=auth.uid()));
drop policy if exists "DNS records owner or admin update" on public.dns_records;
create policy "DNS records owner or admin update" on public.dns_records for update to authenticated
using(user_id=auth.uid() or private.is_nexahost_admin())
with check(
 private.is_nexahost_admin()
 or (
   user_id=auth.uid()
   and exists(select 1 from public.dns_zones z where z.id=zone_id and z.user_id=auth.uid())
 )
);
drop policy if exists "DNS records owner or admin delete" on public.dns_records;
create policy "DNS records owner or admin delete" on public.dns_records for delete to authenticated
using(user_id=auth.uid() or private.is_nexahost_admin());

create table if not exists public.registry_project (
 id integer primary key default 1 check(id=1),
 proposed_tld text not null default '.nexaglobal',
 approval_status text not null default 'proposed'
 check(approval_status in ('proposed','application_submitted','evaluation','approved','delegated','rejected')),
 notes text,
 updated_at timestamptz not null default now()
);
alter table public.registry_project enable row level security;
drop policy if exists "Registry project admin read" on public.registry_project;
create policy "Registry project admin read" on public.registry_project for select to authenticated
using(private.is_nexahost_admin());
drop policy if exists "Registry project admin update" on public.registry_project;
create policy "Registry project admin update" on public.registry_project for all to authenticated
using(private.is_nexahost_admin()) with check(private.is_nexahost_admin());
insert into public.registry_project(id,proposed_tld,approval_status,notes)
values(1,'.nexaglobal','proposed','Proposed TLD only; public delegation has not been established.')
on conflict(id) do nothing;


-- Explicit Data API table grants; RLS remains the row-level security boundary.
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.domain_orders to authenticated;
grant select, insert, update, delete on public.hosting_orders to authenticated;
grant select, insert, update, delete on public.support_tickets to authenticated;
grant select, insert, update, delete on public.dns_zones to authenticated;
grant select, insert, update, delete on public.dns_records to authenticated;
grant select, insert, update, delete on public.registry_project to authenticated;


-- Supabase's built-in event-trigger helper should not be callable through the Data API.
-- The database-owned event trigger continues to execute as its owner.
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;



-- NexaHost customer static-site hosting control plane.
create table if not exists public.customer_sites (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  site_name text not null check (char_length(site_name) between 2 and 80),
  subdomain_slug text not null unique
    check (subdomain_slug ~ '^[a-z0-9](?:[a-z0-9-]{0,38}[a-z0-9])?$'),
  status text not null default 'draft'
    check (status in ('draft','preview_ready','pending_publish','published','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists customer_sites_user_id_idx on public.customer_sites(user_id);

create table if not exists public.customer_site_files (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null references public.customer_sites(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  relative_path text not null check (char_length(relative_path) between 1 and 500),
  storage_path text not null unique,
  content_type text not null,
  size_bytes bigint not null check (size_bytes between 0 and 20971520),
  created_at timestamptz not null default now(),
  unique(site_id, relative_path)
);
create index if not exists customer_site_files_owner_idx on public.customer_site_files(user_id, site_id);

alter table public.customer_sites enable row level security;
alter table public.customer_site_files enable row level security;

drop policy if exists "Customer sites read own or admin" on public.customer_sites;
create policy "Customer sites read own or admin" on public.customer_sites
for select to authenticated using (user_id = (select auth.uid()) or private.is_nexahost_admin());
drop policy if exists "Customer sites create own draft" on public.customer_sites;
create policy "Customer sites create own draft" on public.customer_sites
for insert to authenticated with check (user_id = (select auth.uid()) and status = 'draft');
drop policy if exists "Customer sites update own draft" on public.customer_sites;
create policy "Customer sites update own draft" on public.customer_sites
for update to authenticated
using (user_id = (select auth.uid()) and status = 'draft')
with check (user_id = (select auth.uid()) and status = 'draft');
drop policy if exists "Customer sites admin manage" on public.customer_sites;
create policy "Customer sites admin manage" on public.customer_sites
for all to authenticated using (private.is_nexahost_admin()) with check (private.is_nexahost_admin());

drop policy if exists "Site files read own or admin" on public.customer_site_files;
create policy "Site files read own or admin" on public.customer_site_files
for select to authenticated using (user_id = (select auth.uid()) or private.is_nexahost_admin());
drop policy if exists "Site files insert into own site" on public.customer_site_files;
create policy "Site files insert into own site" on public.customer_site_files
for insert to authenticated with check (
  user_id = (select auth.uid()) and exists (
    select 1 from public.customer_sites s
    where s.id = site_id and s.user_id = (select auth.uid()) and s.status = 'draft'
  )
);
drop policy if exists "Site files delete own" on public.customer_site_files;
create policy "Site files delete own" on public.customer_site_files
for delete to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Site files admin manage" on public.customer_site_files;
create policy "Site files admin manage" on public.customer_site_files
for all to authenticated using (private.is_nexahost_admin()) with check (private.is_nexahost_admin());

grant select, insert, update, delete on public.customer_sites to authenticated;
grant select, insert, delete on public.customer_site_files to authenticated;

-- Private object storage: every object path must start with the authenticated user's UUID.
drop policy if exists "NexaHost site objects upload own folder" on storage.objects;
create policy "NexaHost site objects upload own folder" on storage.objects
for insert to authenticated with check (
  bucket_id = 'nexahost-sites'
  and (storage.foldername(name))[1] = (select auth.uid()::text)
);
drop policy if exists "NexaHost site objects read own folder" on storage.objects;
create policy "NexaHost site objects read own folder" on storage.objects
for select to authenticated using (
  bucket_id = 'nexahost-sites'
  and (storage.foldername(name))[1] = (select auth.uid()::text)
);
drop policy if exists "NexaHost site objects delete own folder" on storage.objects;
create policy "NexaHost site objects delete own folder" on storage.objects
for delete to authenticated using (
  bucket_id = 'nexahost-sites'
  and (storage.foldername(name))[1] = (select auth.uid()::text)
);
