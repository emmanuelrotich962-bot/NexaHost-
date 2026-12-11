# NexaHost

NexaHost is a domain and web-hosting company website with a customer portal and an early-stage domain/DNS control panel.

## Linked applications

- **GitHub source:** https://github.com/emmanuelrotich962-bot/NexaHost-
- **Supabase backend:** Project `NexaHost` — shared authentication and database.
- **Render website:** https://nexahost-2.onrender.com — static site linked to the repository's `main` branch.

The Render static site is configured to auto-deploy when new commits reach `main`. The homepage, customer portal, and domain infrastructure page share the same `nexahost-config.js` client configuration. The customer and domain dashboards now verify each signed-in Supabase session against the main API (`GET /api/v1/me`) before loading protected dashboard data. Dashboard data queries still use the Supabase client with the existing Row Level Security policies; the API identity check is an additional gate, not a replacement for RLS.

## Official deployment layout

Keep exactly these two Render services active for the current NexaHost setup:

- **Public website (Render Static Site):** https://nexahost-2.onrender.com — serves the homepage and customer-facing HTML pages.
- **Main API (Render Web Service):** https://nexahost-1qxh.onrender.com — runs `server.js`, exposes `/health`, `/api/v1/status`, and authenticated `/api/v1/me`.

The API service uses the repository-root `Dockerfile`, `package.json`, and `server.js`. Its required Render environment variables are `SUPABASE_URL`, `SUPABASE_ANON_KEY` (the publishable key), `WEB_ORIGIN`, and `NODE_ENV=production`. Never add a Supabase service-role or secret key to this service's public code or browser bundle.

Two duplicate Render web-service entries were suspended to prevent duplicate/inconsistent deployments:
- `NexaHost` — https://nexahost-it36.onrender.com
- `NexaHost--1` — https://nexahost-1-qwow.onrender.com (had an incorrect root directory setting)

They are suspended, not deleted, so they can be recovered if needed. Do not resume them as production services. The static website and selected API remain active.

## Main API checks

- Health: https://nexahost-1qxh.onrender.com/health
- Public API status: https://nexahost-1qxh.onrender.com/api/v1/status
- Authenticated identity: `GET /api/v1/me` with a valid Supabase access token in the Authorization Bearer header.
- Both `dashboard.html` and `domain-platform.html` call this endpoint after sign-in and confirm that the API returns the same user ID as the Supabase session.

The API verifies user tokens through Supabase Auth and does not use a service-role key. The current API is a first-stage foundation; hosting file uploads, tenant isolation, website publishing, registrar/DNS provider integrations, and payment processing are not implemented yet.

## Global Domain Search and Extension Catalogue

The domain platform includes a starter catalogue and search experience for both markets:

- **Kenyan (.ke):** .ke, .co.ke, .or.ke, .ne.ke, .go.ke, .me.ke, .mobi.ke, .info.ke, .sc.ke and .ac.ke.
- **International examples:** .com, .org, .net, .info, .biz, .xyz, .online, .site, .store, .tech, .app, .dev, .cloud, .ai, .io, .co, .uk, .us, .ca, .au, .de, .fr, .in, .za, .ng, .tz and .ug.

The catalogue supports extension/domain text search, market filtering, extension descriptions and a shortcut that fills the domain-request form. This is a curated starter list, not a complete live TLD feed. Search results do not indicate availability, supported registration, or a live price. The .ke descriptions follow KeNIC's published extension guidance: https://kenic.or.ke/domains/products

The catalogue is static reference data in the frontend, so this stage does not require a Supabase schema change. A later provider-integration stage should move supported extension metadata, provider coverage, registration term limits, pricing timestamps and availability status into a controlled backend catalogue. Do not store provider API credentials in browser code.

## NexaHost Global: dual-market domain roadmap

The customer platform is being designed for both the Kenyan and international domain markets from the beginning, using one account system and one domain-management experience.

- **Kenyan market:** .ke namespace extensions such as .ke and .co.ke, subject to KeNIC policies, eligibility and an authorised registrar relationship.
- **International market:** extensions such as .com, .org and .net, subject to each registry's rules and the required registrar/provider agreements.
- **Shared platform:** customer accounts, domain requests, renewals workflow design, DNS management, support and administration.
- **Proposed own registry:** .nexaglobal is only a proposal. It is not available for public registration unless and until the applicable ICANN process, registry requirements and root-zone delegation are completed.

The domain platform labels requests as Kenyan or international based on the entered extension and checks that a manually selected market matches the domain. The current request form does not perform a live availability lookup or complete a registration. The existing database stores the requested domain and registration period; the market label is derived from the domain suffix. No registry/EPP connection, live domain pricing, payment collection, public DNS publishing or automated renewal is active.

Implementation order: (1) shared domain catalogue and request workflow for both markets, (2) registry/provider adapter layer and verified availability/pricing, (3) accredited .ke registrar connection, (4) international registrar/provider connections by TLD, (5) production billing, renewal, DNSSEC, abuse handling, monitoring and compliance. Do not represent a request as a registered domain or accept payment for unavailable services.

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

## Finish authentication and administrator setup

### 1. Configure Supabase Auth URLs

Open [NexaHost Auth URL Configuration](https://supabase.com/dashboard/project/rdduoqyocuztnwgcnpyw/auth/url-configuration) and set:

- **Site URL:** `https://nexahost-2.onrender.com`
- **Redirect URL allow list:** add `https://nexahost-2.onrender.com/**`

If you also test through a local development server, add its exact local URL pattern separately (for example, `http://localhost:5500/**`). Do not add broad or unrelated domains.

### 2. Enable email confirmation

Open [NexaHost Email Auth Provider](https://supabase.com/dashboard/project/rdduoqyocuztnwgcnpyw/auth/providers) and open the Email provider settings. Keep **Confirm email** enabled. Configure a working sender/SMTP provider before inviting customers; Supabase's default email service has sending limits. Keep password recovery enabled.

The customer portal now explicitly sends signup confirmation and password recovery links back to the deployed `dashboard.html` page.

### 3. Create and verify the first administrator account

1. Open [NexaHost Client Portal](https://nexahost-2.onrender.com/dashboard.html).
2. Select **Create customer account**.
3. Enter your own name, email and a strong unique password (at least 10 characters).
4. Submit, then open the verification email and follow its link.
5. Return to the Client Portal and sign in.

Never send your password or verification link to anyone, including support.

### 4. Promote your verified account

In Supabase, open **SQL Editor → New query**. Replace `YOUR-ACCOUNT-EMAIL` below with the exact email used above and run this once:

```sql
begin;
alter table public.profiles disable trigger protect_nexahost_role;
update public.profiles
set role = 'admin'
where id = (select id from auth.users where email = 'YOUR-ACCOUNT-EMAIL');
alter table public.profiles enable trigger protect_nexahost_role;
commit;

select id, role
from public.profiles
where id = (select id from auth.users where email = 'YOUR-ACCOUNT-EMAIL');
```

Confirm that exactly one profile is returned with role `admin`. If no row is updated, confirm the account completed registration and email verification first. Keep the role-protection trigger enabled. Sign out of the portal, sign in again, and confirm that the Administrator dashboard appears.

### 5. Test customer permissions

Use a second email address that you control to create a separate customer account. Verify its email and sign in. Confirm that it sees only its own requests, can submit a support ticket/domain/hosting request, and cannot access the admin dashboard or change its own role. Then sign back into the administrator account and confirm you can review the test requests and update their statuses.

Do not use real customer payments or promise live domain activation during these tests.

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


## Customer website hosting (first stage)

The customer portal links to `hosting.html`. Create a **private** Supabase Storage bucket named `nexahost-sites` before uploads can work. Set a 50 MB per-file limit and restrict allowed content types to HTML, CSS, JavaScript, JSON, plain text, SVG, PNG/JPEG/GIF/WebP, icons, and web fonts. Run `supabase/hosting.sql` in Supabase SQL Editor. Object paths are scoped to the signed-in user's UUID, and project metadata is protected by database RLS.

This first stage supports directory/multiple-file uploads (not ZIP extraction), private file listing, and isolated preview. It does not yet publish websites or activate subdomains. Public publishing requires a separate static-content serving gateway, verified domain/DNS routing, SSL, quotas, abuse controls, and end-to-end testing. Requested subdomain names are reservations only, not active public hostnames.


## Publishing request workflow

The API now accepts authenticated publish requests at `POST /api/v1/sites/:siteId/publish`. It verifies ownership, validates the private storage path prefix, allowed file extensions, file count, per-file size, total size, and presence of an `index.html` file. Successful requests move the site to `pending_publish`; they do **not** make the website public.

To enable this protected control-plane endpoint, a project administrator must add the Supabase **service_role secret** as the Render API environment variable `SUPABASE_SERVICE_ROLE_KEY`. Obtain it from the Supabase project API keys page and paste it only into Render's secret environment-variable editor. Never commit it to GitHub, place it in browser code, or send it in chat. Existing API functionality continues without this variable, but publish requests return HTTP 503 until it is configured.

Public serving is intentionally not implemented on the API hostname. Customer HTML/JavaScript must be served from a separate isolated hosting origin (not the same origin as authenticated NexaHost API/dashboard). A wildcard hosting domain, DNS records, TLS, and the serving gateway must be configured before any site can become `published`.


## Secure domain-provider backend foundation

The API now exposes:
- `GET /api/v1/domains/providers` — reports Kenyan and international provider integration status without exposing credentials.
- `POST /api/v1/domains/availability` — authenticated, validated availability-check request endpoint.

Both markets intentionally report `not_configured` until NexaHost has an authorised provider relationship and a reviewed adapter implementation. The availability endpoint returns HTTP 503 with `availability: "not_checked"`; it does not guess, simulate a registry response, reserve a domain, or register anything. The API currently has no live KeNIC EPP or international registrar connection.

No Supabase schema change is required for this backend foundation. Provider credentials, when legitimately issued, must be stored only as private Render environment variables and never in GitHub or browser code. Implement and test each provider adapter against that provider's current API documentation and sandbox before enabling it. Keep registration, renewal, DNS changes and customer payments disabled until the relevant authorisations and safeguards are complete.

## Registrar management centre and worldwide payments roadmap

The domain platform now includes an administrator-only Registrar Management Centre, visible only after the signed-in profile has the protected `admin` role. It displays:
- Kenyan and international provider connection states from the API.
- The curated extension catalogue with an explicit “catalogue only / provider unconfirmed” status.
- Existing domain requests and their current review states.
- Renewal readiness limitations: current domain-order records do not contain verified expiry dates or provider renewal references.
- Revenue reporting limitations: current records do not contain confirmed prices, provider costs, payment references or settled transactions, so revenue and profit are not fabricated.
- Worldwide payment readiness, with Kenya and international payment categories clearly marked as planned rather than connected.

No Supabase schema changes were made for this UI-only milestone. The next secure backend milestone must introduce admin-controlled provider/TLD configuration, verified domain lifecycle events, expiry/renewal records and a financial ledger with strict RLS or server-side admin authorization. Payment integration must use a suitable authorised gateway selected after checking merchant eligibility, country coverage, settlement currencies, fees, refunds, disputes and compliance. A country/method must not be advertised as supported until tested. Do not collect real customer payments until the authorised registrar/provider agreement and secure payment setup are in place. Provider secrets belong only in private server environment variables, never in frontend code or GitHub.

## Detailed payment implementation plan

The payment roadmap is documented in [docs/payments-roadmap.md](docs/payments-roadmap.md). It covers M-Pesa Daraja 3.0, candidate PSP integrations for cards and mobile money (including Pesapal and Flutterwave), Airtel Money through an approved provider where supported, secure callback verification, reconciliation, refunds, and a staged sandbox-to-production rollout. These are planned options only: no payment provider is connected and no live payment collection is enabled.
