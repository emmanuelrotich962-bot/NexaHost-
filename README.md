# NexaHost

NexaHost is a domain and web-hosting company website with a secure client portal.

## Project files
- `index.html` — public blue-and-white company homepage.
- `dashboard.html` — customer and administrator portal.
- `supabase/schema.sql` — database tables, authentication profile trigger, and Row Level Security policies.

## Setup the database
1. Create a project at https://supabase.com/.
2. Open **SQL Editor → New query**.
3. Paste the complete contents of `supabase/schema.sql` and run it.
4. In Supabase **Authentication → Providers → Email**, enable email sign-up and email confirmations.
5. Configure the allowed site URL and redirect URLs in **Authentication → URL Configuration** to match your deployed NexaHost website.

## Connect the portal
Open `dashboard.html` and replace:
- `https://YOUR-PROJECT.supabase.co` with your Supabase Project URL.
- `YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY` with the project's publishable key (or legacy anon key).

The browser must only contain the publishable/anon key. **Never put the Supabase service_role/secret key in HTML, JavaScript, GitHub, or a public repository.**

## Promote your own account to administrator
1. Register your own account through the portal and verify your email.
2. In Supabase SQL Editor, run the following command after replacing the email with the exact email address of your account:

```sql
begin;
alter table public.profiles disable trigger protect_nexahost_role;
update public.profiles
set role = 'admin'
where id = (select id from auth.users where email = 'YOUR-ACCOUNT-EMAIL');
alter table public.profiles enable trigger protect_nexahost_role;
commit;
```

3. Confirm exactly one row was updated. Sign out and sign in again. The portal reads your role from the protected database profile.

Do not give administrator access to customers. Keep the database trigger enabled after the one-time promotion.

## Security notes
- Supabase Auth handles password hashing and session management; NexaHost does not store readable passwords.
- Row Level Security is enabled on customer profiles, domain orders, hosting orders, and support tickets.
- Customers can read their own records; administrator policies permit authorized admin management.
- A database trigger blocks customers from changing their own role.
- Use a strong unique password and enable email confirmation. Configure stronger authentication/MFA in Supabase before production launch.
- Do not accept real payments or sell domains/hosting until payment, registrar, provisioning, backup, monitoring, and operational support integrations are implemented and tested.
- Review Supabase Auth rate limits, email delivery, database backups, logs, and security settings before launch.

## Important
The dashboard UI and database security foundation are now in the repository. The portal will not authenticate until the Supabase project URL and publishable key are configured and the SQL schema has been run. This is not yet a fully production-certified hosting/billing platform.
