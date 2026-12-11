# NexaHost — Clean API Server

This folder is the isolated, clean-start backend foundation. It is deliberately separate from the existing production files so the current website and services remain recoverable.

## Local requirements

- Node.js 20 or newer
- A Supabase project URL
- A Supabase publishable key (not a service-role/secret key)

## Run

1. Copy `.env.example` to `.env`.
2. Fill in the Supabase URL, publishable key and exact website origin.
3. Install dependencies with `npm install`.
4. Run `npm run check`.
5. Start with `npm start`.

## Endpoints

- `GET /` — service identity
- `GET /health` — health check
- `GET /api/v1/status` — capability status
- `GET /api/v1/me` — verifies a Supabase access token
- `POST /api/v1/domains/availability` — authenticated placeholder; returns an explicit not-configured response until an authorised registrar adapter exists

## Safety and scope

- No live domain lookup, registration, renewal, DNS publication, hosting provisioning or payment collection is claimed.
- The server does not use a service-role key.
- Customer data must be protected with Supabase Row Level Security.
- Provider credentials belong only in private server environment variables after a legitimate provider agreement.
- Do not add real customer billing or registrar operations before provider onboarding, legal eligibility and end-to-end testing.

## Render configuration (not yet applied)

- Runtime: Docker
- Root directory: `clean-server`
- Dockerfile: `Dockerfile`
- Region: Frankfurt (reuse the existing Frankfurt service only after its current production role and rollback path are confirmed)
- Health check path: `/health`
- Required environment variables: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `WEB_ORIGIN`, `NODE_ENV=production`
- Optional: `DOMAIN_PROVIDER=disabled`

This server is an initial foundation, not yet a public domain registrar or a production hosting platform.