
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
