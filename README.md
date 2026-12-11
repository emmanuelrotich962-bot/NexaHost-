# NexaHost

NexaHost is a domain and web-hosting company website with a customer portal and an early-stage domain/DNS control panel.

## Linked applications

- **GitHub source:** https://github.com/emmanuelrotich962-bot/NexaHost-
- **Supabase backend:** Project `NexaHost` — shared authentication and database.
- **Render website:** https://nexahost-2.onrender.com — static site linked to the repository's `main` branch.

The Render static site is configured to auto-deploy when new commits reach `main`. The homepage, customer portal, and domain infrastructure page share the same `nexahost-config.js` client configuration.

## Main project files

- `index.html` — public blue-and-white homepage.
- `dashboard.html` — customer and administrator portal.
- `domain-platform.html` — domain requests, DNS zone manager, and proposed registry status.
- `nexahost-config.js` — shared public Supabase URL and publishable key.
- `supabase/schema.sql` — database tables, protected helper functions, triggers, grants, and Row Level Security.

## Supabase setup and security

The NexaHost Supabase project is connected in `nexahost-config.js`. Its seven application tables have been created and verified: `profiles`, `domain_orders`, `hosting_orders`, `support_tickets`, `dns_zones`, `dns_records`, and `registry_project`. RLS policies are installed.

Only the Supabase project URL and publishable key belong in browser code. Never put a `service_role` or secret key in HTML, JavaScript, GitHub, or a public repository.

The first administrator account must be promoted by the project owner after registering and verifying the account. Run this one-time SQL in Supabase SQL Editor, replacing the email with the exact email used for the NexaHost account:

```sql
begin;
alter table public.profiles disable trigger protect_nexahost_role;
update public.profiles
set role = 'admin'
where id = (select id from auth.users where email = 'YOUR-ACCOUNT-EMAIL');
alter table public.profiles enable trigger protect_nexahost_role;
commit;
```

Confirm exactly one row was updated. Sign out and sign in again. Do not give administrator access to customers; keep the trigger enabled after this one-time change.

Before inviting customers:
1. In Supabase Authentication settings, configure the Site URL and Redirect URLs to match the deployed NexaHost site.
2. Configure email confirmation and password recovery.
3. Register and verify your own account, then promote it using the one-time SQL above.
4. Test using a separate customer account and confirm that it cannot view other customers' data or use administrator features.

## What currently works

- Customer registration, sign-in, sign-out, and password reset through Supabase Auth.
- Customer profile and delivery/contact details.
- Domain and hosting requests saved to Supabase for administrator review.
- Support tickets saved to Supabase.
- Admin portal for reviewing customer requests and changing allowed statuses.
- Domain platform uses the same login and shared `domain_orders` data.
- DNS zone and record data can be stored in Supabase with row-level access policies.

## Important service limitations

- Domain requests are requests only; no registrar is connected to perform live registration.
- DNS entries are stored in the control database; they are not yet published by public authoritative DNS servers.
- The proposed `.nexaglobal` TLD is not a delegated public extension. It requires the relevant ICANN process and root-zone delegation.
- No real payment collection, hosting provisioning, EPP/RDAP registrar integration, DNSSEC signing, or production DNS network is connected yet.
- This is not yet a production-certified registrar or hosting/billing platform. Do not accept real customer payments or promise live domain/hosting activation until the required providers, operational safeguards, backups, monitoring, and security testing are complete.
