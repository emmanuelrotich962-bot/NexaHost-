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
The dashboard UI, shared Supabase client configuration, and database security foundation are now in the repository. Supabase tables and policies have been applied. Authentication still needs email/site URL settings and an administrator account before customer use. This is not yet a fully production-certified hosting/billing platform.


## Connected portal workflows

The homepage links into the shared `dashboard.html` portal:
- Visitors can register, sign in, and request a password-reset email.
- Customers can save their name, phone number and address; submit domain and hosting requests; and create support tickets.
- Administrators see customer records and all submitted requests, and can update request/ticket statuses.
- The database role determines whether the signed-in user sees the customer or administrator dashboard. There is no public admin sign-up or browser-side role switch.

The profile table now includes an `address` field. If you already ran an older version of the SQL file, run this migration once in Supabase SQL Editor:

```sql
alter table public.profiles add column if not exists address text;
```

## Required before users can sign up

The NexaHost Supabase project is now linked through `nexahost-config.js`. The database schema has been applied and verified. Before customer use, complete the Auth URL/email settings and administrator setup below:
1. Create your Supabase project and run `supabase/schema.sql`.
2. `nexahost-config.js` now contains the NexaHost project URL and its publishable key. Do not replace it with a service-role/secret key.
3. In Supabase Auth settings, configure email confirmation, the deployed site's Site URL and Redirect URLs, and password recovery.
4. Register your own account, verify the email, then promote that account to `admin` using the one-time SQL procedure above.
5. Test with a separate customer account. Confirm it cannot see other customers' records or access admin functions.

The domain and hosting forms currently create requests for admin review. They do not yet perform live domain registration, provision hosting, or collect payments. Connect a registrar, hosting infrastructure and a compliant payment provider before accepting real orders.


## Shared domain infrastructure connection

The homepage, customer portal and `domain-platform.html` use the same Supabase project and the shared `nexahost-config.js` configuration file.

1. In Supabase, open **SQL Editor** and run the complete current `supabase/schema.sql` file. This includes the original portal tables plus `dns_zones`, `dns_records`, and `registry_project` with Row Level Security.
2. Open `nexahost-config.js` and replace the project URL and publishable/anon key placeholders. This is the only browser configuration file used by both portals.
3. Register and verify your own account through `dashboard.html`. Promote it to admin using the one-time SQL procedure above.
4. Sign in to both `dashboard.html` and `domain-platform.html` with the same account. Domain requests in both interfaces use the shared `domain_orders` table. DNS zones and records are stored in the shared DNS tables.
5. Test with a second customer account and verify it can only see its own data.

The DNS manager currently saves DNS zone and record data to Supabase. It does not publish records to public authoritative DNS. A secured backend worker/API and deployed PowerDNS authoritative servers are still required for publication. Registrar requests are stored in the shared database but do not register domains until a registrar integration is contracted and configured. The proposed `.nexaglobal` extension is not public until the necessary ICANN process and root-zone delegation are complete.

Never commit a Supabase service-role/secret key. Only the publishable/anon key belongs in the browser.
