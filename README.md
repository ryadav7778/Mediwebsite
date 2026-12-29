# MediWebsite
Lightweight multi-tenant pharmacy website builder.

## Current repository
- Storefront prototype: index.html
- Super Admin UI prototype: admin.html
- Pharmacy workspace prototype: client.html
- Secure API foundation: worker/src/index.js
- D1 schema: worker/schema.sql
- Worker configuration: worker/wrangler.toml

## Demo UI
Open index.html in a browser. The current admin/client screens use browser localStorage and are demo-only.

## Backend setup (requires a dedicated Cloudflare setup)
1. Create a new dedicated D1 database named mediwebsite-db. Do not reuse another product database.
2. Apply worker/schema.sql to that database.
3. Replace the placeholder database_id in worker/wrangler.toml.
4. From the worker folder, deploy the Worker after confirming its name is unique.
5. Set SETUP_SECRET using Wrangler secrets.
6. Call POST /api/setup with setupSecret, email and a password of at least 12 characters to create the first Super Admin. Setup refuses to run once a Super Admin exists.
7. Open auth.html to sign in.

## API security foundation
- PBKDF2-SHA-256 password hashes with per-user random salts.
- Random session tokens stored only as SHA-256 hashes in D1; Secure, HttpOnly, SameSite=Strict cookies.
- Super Admin can create pharmacy tenants and client-admin accounts.
- Client-admin database operations are scoped to the authenticated tenant ID.
- Public catalogue API serves only active pharmacy tenants.

## Limitations
- Admin and client screens remain localStorage demos until connected to this API.
- No Cloudflare database or Worker has been created or deployed yet.
- Email invitations, password reset, audit logs, MFA, rate limiting and production monitoring remain to be added.
- Do not store patient records. This is a pharmacy catalogue/storefront, not an electronic medical record.
- Verify current Indian legal requirements from official sources before claiming regulatory compliance.
