# MediWebsite
Lightweight multi-tenant pharmacy website builder.

## Current repository
- Marketing website: index.html\n- Live pharmacy storefront: store.html with four responsive themes
- Public pharmacy storefront: store.html?pharmacy=<store-slug> (verified custom domains resolve at `/`)
- Super Admin workspace: admin.html
- Pharmacy Client Admin workspace: client.html
- Sign-in: auth.html
- API foundation: worker/src/index.js
- D1 schema: worker/schema.sql

## Local prototype
Open index.html to explore the illustrative sample catalogue. Demo-only admin screens use browser localStorage when the API is unavailable. Live authentication and database-backed workspaces require the dedicated Cloudflare setup below.

## Backend setup (not yet performed)
1. Create a new dedicated D1 database named mediwebsite-db. Do not reuse another product database.
2. For a new database, apply worker/schema.sql. For an existing database created before the P0 workflows, apply worker/migrations/0002_p0_workflows.sql once with `npx wrangler d1 execute mediwebsite-db --remote --file=worker/migrations/0002_p0_workflows.sql --config worker/wrangler.toml`.
3. Replace the placeholder database_id in worker/wrangler.toml.
4. Deploy the Worker only after confirming its name is unique and its asset routing is correct.
5. Create a dedicated private R2 bucket (do not reuse another product bucket), uncomment the `DOCUMENTS` R2 binding in worker/wrangler.toml and set its actual bucket name. The Worker never exposes public R2 URLs; file reads go through authenticated API routes.
6. Set SETUP_SECRET using Wrangler secrets.
7. Open `https://<your-worker-host>/setup.html`, enter the configured `SETUP_SECRET`, the platform email and a password of at least 12 characters to create the first Super Admin. The page calls `POST /api/setup`; setup refuses to run once a Super Admin exists. Do not share the setup secret or password.
8. Open `auth.html` to sign in.

## Implemented API foundation
- PBKDF2-SHA-256 password hashes with per-user random salts.
- Random session tokens stored only as SHA-256 hashes in D1; Secure, HttpOnly, SameSite=Strict cookies.
- Super Admin can create pharmacy tenants and client-admin accounts.
- Client-admin database operations are scoped to the authenticated tenant ID.
- Public storefront loads an active pharmacy profile and published medicine catalogue from the public API.
- Admin and client workspaces redirect unauthenticated visitors to sign-in and support sign-out.
- GitHub Actions checks syntax of the Worker and browser JavaScript files.

## Pharmacy compliance foundation (UP FSDA direction)
- Pharmacy profile fields: pharmacy type, drug licence number, licence holder, licensed premises, licence validity, appointed pharmacist, registration number and HTTPS photo URL.
- Public storefront displays available licence/pharmacist details and the last stock update date.
- Medicine catalogue edits and batch inventory changes refresh the pharmacy stock update timestamp.
- Batch inventory stores batch number, quantity, expiry date and optional PTR/PTC; public availability calculations exclude expired batches.
- PTR/PTC fields are captured per batch for hospital/in-patient pharmacy workflows; confirm the exact applicability for each pharmacy with the relevant Drug Inspector.
- The pharmacy should publish its website address/QR at the counter and keep stock information updated weekly.
- This is a software implementation baseline, not a legal-compliance certification. The 24 November 2026 UP Government press release describes the 1 October 2026 FSDA direction; verify the signed order and district-specific instructions before relying on the product for compliance.

## Subscription lifecycle and onboarding

- A new pharmacy workspace starts in payment-pending state. The client admin can sign in and complete profile/document onboarding, but medicine and batch changes are locked until a paid subscription is active.
- Public pharmacy catalogues are served only while both the tenant website is active and its paid subscription has not expired. Expiry is enforced at request time; overdue subscriptions are shown as past due and catalogue editing is blocked until renewal.
- The Super Admin pharmacy directory distinguishes Live, Payment pending and Inactive workspaces. Manual payments and subscription changes are included in the audit history.

## Limitations before production
- Cloudflare Worker and database are not deployed; no Supabase project is connected.
- Self-service password change is implemented for Super Admin and Client Admin accounts; it verifies the current password, updates the salted PBKDF2 hash and revokes all existing sessions. Email-based password reset, email invitations and MFA remain pending. P2 adds Super Admin operational health, deduplicated alert records, email alerts and scheduled monitoring; alert email requires RESEND_API_KEY, EMAIL_FROM and ALERT_EMAIL. Repeated sign-in attempts are throttled per email/IP pair in a rolling 15-minute window.
- Subscriptions are paid-only: Monthly ₹149 + 18% GST (₹175.82 total) and Yearly ₹999 + 18% GST (₹1,178.82 total), each with an initial quota of 5,000 unique medicine records and 25,000 batch records. Super Admin can record offline UPI, bank transfer, cash, cheque or other payments. The Client Admin billing panel includes a simulated Demo Gateway for non-production testing: select a plan and simulate successful, failed or cancelled payment without transferring money. Prices and GST are calculated server-side; successful demo payments activate the test subscription and create a clearly labelled demo receipt, while failed/cancelled payments do not activate it. The separate Cashfree sandbox API integration is retained for a later test phase and no live gateway mode is enabled.
- Custom domains use a unique DNS TXT ownership token (`_mediwebsite-verify.<domain>`). Super Admin verification performs a DNS-over-HTTPS TXT lookup; manual verification without a matching token is blocked. Cloudflare custom-hostname attachment, wildcard subdomain routing and live HTTPS activation still require the dedicated platform-domain setup.
- Pharmacy documents can be uploaded as PDF/JPEG/PNG/WebP (10 MB max) into a private R2 bucket binding named DOCUMENTS. The API checks file signatures, stores tenant-scoped object keys, and serves files only to the owning Client Admin or Super Admin through an authenticated endpoint. Pending/rejected submissions can be removed; verified records are locked. Create the dedicated private R2 bucket and add the DOCUMENTS binding before deployment.
- Public website publication is gated: the pharmacy profile must contain current licence and pharmacist details, the licence must not be expired, stock must have been confirmed within the last 7 days, and the drug licence, pharmacist registration and pharmacist photo documents must all be verified by Super Admin.
- Pharmacy website QR-code generation and counter print view are implemented.
- Batch editing is implemented. Public PTR/PTC is displayed for configured hospital/in-patient pharmacies when batch values are present. Client Admin bulk catalogue/inventory import accepts CSV and Excel (.xlsx/.xls) workbooks using the first worksheet.
- Tenant-scoped audit history records profile, weekly stock, batch and document actions; Super Admin can review platform-wide events.
- Super Admin compliance alerts list expired/soon-to-expire licences, overdue weekly stock confirmations and incomplete latest document verifications.
- Publication checks use the latest submitted document for each required type; an older approved document cannot override a newer pending or rejected replacement.
- Where PTR/PTC disclosure is applicable to a hospital/in-patient pharmacy, publication also requires PTR and PTC values for all current positive-stock batches.
- GitHub Actions runs D1 schema and regression tests for tenant isolation, domain uniqueness, latest-document review, deletion rules, subscription/payment constraints, and authenticated API role/tenant boundaries.
- Weekly reminder notifications remain pending until the dedicated scheduler and email delivery provider are configured.
- Batch expiry dates are validated as real calendar dates, not only date-shaped strings. Billing/date helpers have automated regression tests.
- No patient records should be stored. This product is a pharmacy catalogue/storefront, not an electronic medical record.
- Do not claim pharmacy regulatory compliance until current requirements are verified from official sources.


## Payment testing and safety
- The committed Wrangler configuration remains APP_ENV=production and does not enable demo payments by default.
- The committed Wrangler configuration remains APP_ENV=production and does not enable demo payments by default. For simulated payment testing, use an isolated non-production Worker and isolated D1 database with APP_ENV=development and PAYMENT_MODE=demo. Never set these values on the production Worker or connect a demo Worker to production customer data.
- The demo flow lets an authenticated Client Admin simulate success, failure and cancellation. A simulated success is recorded as test_succeeded (not manual_paid or a real gateway-paid state); it only activates a subscription inside the explicitly enabled non-production environment.
- Super Admin manual payment recording is a separate authenticated endpoint. It stores amount, billing cycle, payment method, reference, payment date, notes and recording admin, then activates/renews the paid subscription and writes an audit entry. A uniquely numbered downloadable HTML payment receipt is generated for each manual payment. It is explicitly a payment receipt, not a GST tax invoice; GST invoice generation needs verified supplier GST/legal details.
- Live gateway integration, signed webhook verification, GST invoices and automatic recurring collection are not implemented yet.


## Customer-ready storefront actions
- Live pharmacy pages create click-to-call and WhatsApp links from the pharmacy's saved contact number, plus Google Maps directions from the saved premises address and city. Missing contact details hide the relevant action rather than showing sample data.
- Pharmacy description is displayed on the storefront when provided. Page title and meta description are updated from the live pharmacy profile for basic search sharing.
- These are contact and discovery links only; online ordering, payment and delivery remain out of scope.


## Custom domains and pharmacy subdomains
- Each pharmacy can request up to three custom domains from its authenticated workspace. Requests are stored as pending until the Super Admin verifies DNS routing and domain ownership.
- The Super Admin has a domain-review queue and can verify ownership only by checking the pharmacy-provided DNS TXT token; rejected requests can be closed with a review note. Verified domains are resolved to the pharmacy tenant by the public API using the incoming Host header.
- Platform subdomains use the `slug.<PLATFORM_DOMAIN>` pattern; set `PLATFORM_DOMAIN` to the actual platform base domain when Cloudflare is configured. The default code fallback is `mediwebsite.in`.
- A verified custom domain can load the same pharmacy storefront without a query-string slug. The browser page uses `/api/public/site` and the Worker resolves the hostname.
- Important infrastructure dependency: this code does not create DNS records, validate ownership automatically, or attach Cloudflare custom hostnames/routes. Those steps require the dedicated MediWebsite Cloudflare setup and must be completed before a requested domain can resolve publicly. No other Cloudflare Worker or Pages project should be modified.

## P1 workflows
- Password recovery uses one-time, hashed reset tokens with a one-hour expiry and revokes existing sessions after a successful reset.
- Email is queued in the D1 outbox and delivered through the Resend API adapter. Before live email delivery, configure `APP_BASE_URL` in Worker vars with the actual platform URL, and set `RESEND_API_KEY` and `EMAIL_FROM` as Worker secrets (`npx wrangler secret put RESEND_API_KEY --config worker/wrangler.toml` and `npx wrangler secret put EMAIL_FROM --config worker/wrangler.toml`). Failed sends retry up to five attempts, with pending delivery checked every 15 minutes. The platform URL and verified sender domain must be configured before password reset links or notification emails can be delivered.
- Weekly stock reminders are scheduled for Monday at 09:00 India time (03:30 UTC). A tenant receives at most one reminder per week; the reminder is queued only when stock confirmation is older than six days.
- Pharmacy creation and document review notifications are queued to the pharmacy admin.
- Super Admin reports summarize pharmacies, subscription states, recorded payments, document verification, licence alerts and overdue stock.
- CSV/Excel imports now show row validation and duplicate checks before the user confirms valid rows. Import remains sequential and reports row-level processing errors.
- For an existing database, apply migrations in order: `0002_p0_workflows.sql` (if not already applied), `0003_p1_notifications.sql`, `0004_p2_operations.sql`, `0005_fourth_theme.sql`, then `0006_cashfree_sandbox.sql`. Apply each migration only once; do not rerun an already-applied migration. Example for the final theme migration: `npx wrangler d1 execute mediwebsite-db --remote --file=worker/migrations/0005_fourth_theme.sql --config worker/wrangler.toml`. A new database should apply the latest `worker/schema.sql` once. The signup flow now saves the customer's selected Monthly or Yearly billing cycle; it does not charge a customer or activate a subscription until a real payment is verified.

## P2 operations, backup and recovery
- Super Admin > Platform operations shows D1 health, pending/failed email counts, latest verified backup metadata and open operational alerts. Alert resolution is audited.
- A Worker monitor runs every 15 minutes and flags exhausted email retries, a delayed email queue, monitor failures and a missing/stale verified backup. Email alerts are deduplicated by alert code and rate-limited to one notification per hour.
- Set Worker variable `ALERT_EMAIL` to the operations mailbox. Configure `RESEND_API_KEY` and `EMAIL_FROM` as described above to receive operational alerts. Without these values, alert records still appear in the Super Admin dashboard but no email is sent.
- A GitHub Actions workflow runs a D1 export every Sunday at 02:15 UTC and supports manual backup runs. It uploads the SQL export and SHA-256 checksum to a dedicated private R2 bucket, downloads the uploaded object again to verify its checksum, and records the verified backup metadata in D1.
- Configure GitHub repository Actions secrets `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, and `MEDIWEBSITE_BACKUP_BUCKET` only after the dedicated MediWebsite Cloudflare account resources and D1 database are ready. The backup workflow intentionally skips when these secrets are absent.
- Before enabling backups, create the dedicated private R2 bucket and replace the placeholder D1 database ID in worker/wrangler.toml. Do not reuse another product's bucket or database.
- To restore safely, first create a separate empty D1 database for recovery/testing. Set `MEDIWEBSITE_BACKUP_BUCKET`, `BACKUP_KEY`, `RESTORE_DATABASE` (the new empty D1 database name) and `RESTORE_CONFIRM=RESTORE`, then run `bash worker/scripts/restore-d1.sh` from the repository root. The script downloads the SQL and checksum from R2, verifies SHA-256, removes dump transaction wrappers if present, and applies the SQL to that new database. Validate the restored app against the recovery database before changing the Worker binding. Do not restore over the live database directly.
- Configure an R2 lifecycle rule to expire old backup objects after the retention period chosen by the operator (recommended starting point: 30 days). Test restore in a separate staging D1 database before relying on production recovery.
- Logs and stack traces are written to Worker console logs; operational alert emails contain a sanitized error message and no user passwords, session tokens or uploaded document contents.
- P2 code is implemented, but backups, live alert delivery and restore have not run because Cloudflare/D1/R2 are not connected or deployed yet.


### Simulated Demo Gateway (non-production only)
- Configure an isolated non-production Worker with APP_ENV=development and PAYMENT_MODE=demo. Keep the committed production Worker configuration unchanged.
- The Client Admin billing panel offers success, failure and cancellation scenarios. Successful tests activate a test subscription and create a demo receipt; failed/cancelled tests leave the subscription inactive. No payment provider, bank account or real money is involved.
- Server-calculated totals are ₹175.82 monthly and ₹1,178.82 yearly, inclusive of 18% GST. The browser cannot supply or override the amount.
- Use an isolated D1 database for demo tests. Do not enable the simulated gateway against production pharmacy data.

### Cashfree sandbox setup (later phase; non-production only)
- Apply `worker/migrations/0006_cashfree_sandbox.sql` once to an existing D1 database; a fresh database created from the latest `worker/schema.sql` already has the original payment table, but still needs the added gateway metadata columns from migration 0006 unless the schema is subsequently consolidated.
- Configure only on a separate non-production Worker: `APP_ENV=development`, `PAYMENT_MODE=cashfree_sandbox`, and secrets `CASHFREE_APP_ID` and `CASHFREE_SECRET_KEY` from the Cashfree test environment. Do not add production Cashfree keys to a test Worker.
- The Cashfree sandbox backend routes and signature verification remain available for a later phase. They are not used by the current simulated Demo Gateway. When ready, connect Cashfree test credentials on a separate isolated Worker and restore a hosted sandbox checkout UI.
- Test successful, failed, cancelled and abandoned payments. Only a verified PAID sandbox order activates the test subscription. Test records are labelled `test_succeeded`; they are not real collections, invoices or production payments.
- Before live launch, configure approved plan prices on the server, build a separate production gateway mode with production credentials, perform a full security review and reconcile webhooks, refunds, duplicate events and late payment outcomes. Do not switch `APP_ENV` or payment mode on the production Worker to sandbox.
