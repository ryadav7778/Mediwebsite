# MediWebsite
Lightweight multi-tenant pharmacy website builder.

## Current repository
- Marketing and storefront UI: index.html
- Public pharmacy storefront: index.html?pharmacy=<store-slug>
- Super Admin workspace: admin.html
- Pharmacy Client Admin workspace: client.html
- Sign-in: auth.html
- API foundation: worker/src/index.js
- D1 schema: worker/schema.sql

## Local prototype
Open index.html to explore the illustrative sample catalogue. Demo-only admin screens use browser localStorage when the API is unavailable. Live authentication and database-backed workspaces require the dedicated Cloudflare setup below.

## Backend setup (not yet performed)
1. Create a new dedicated D1 database named mediwebsite-db. Do not reuse another product database.
2. Apply worker/schema.sql to that database.
3. Replace the placeholder database_id in worker/wrangler.toml.
4. Deploy the Worker only after confirming its name is unique and its asset routing is correct.
5. Set SETUP_SECRET using Wrangler secrets.
6. Call POST /api/setup with setupSecret, email and a password of at least 12 characters to create the first Super Admin. Setup refuses to run once a Super Admin exists.
7. Open auth.html to sign in.

## Implemented API foundation
- PBKDF2-SHA-256 password hashes with per-user random salts.
- Random session tokens stored only as SHA-256 hashes in D1; Secure, HttpOnly, SameSite=Strict cookies.
- Super Admin can create pharmacy tenants and client-admin accounts.
- Client-admin database operations are scoped to the authenticated tenant ID.
- Public storefront loads an active pharmacy profile and published medicine catalogue from the public API.
- Admin and client workspaces redirect unauthenticated visitors to sign-in and support sign-out.
- GitHub Actions checks syntax of the Worker and browser JavaScript files.

## Limitations before production
- Cloudflare Worker and database are not deployed; no Supabase project is connected.
- Password reset, email invitations, audit logs, MFA, login rate limiting and production monitoring remain to be added.
- Domain/subdomain routing and custom domain verification remain pending.
- No patient records should be stored. This product is a pharmacy catalogue/storefront, not an electronic medical record.
- Do not claim pharmacy regulatory compliance until current requirements are verified from official sources.
