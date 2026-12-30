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
2. For a new database, apply worker/schema.sql. For an existing database created before the P0 workflows, apply worker/migrations/0002_p0_workflows.sql once with `npx wrangler d1 execute mediwebsite-db --remote --file=worker/migrations/0002_p0_workflows.sql --config worker/wrangler.toml`.
3. Replace the placeholder database_id in worker/wrangler.toml.
4. Deploy the Worker only after confirming its name is unique and its asset routing is correct.
5. Create a dedicated private R2 bucket (do not reuse another product bucket), uncomment the `DOCUMENTS` R2 binding in worker/wrangler.toml and set its actual bucket name. The Worker never exposes public R2 URLs; file reads go through authenticated API routes.
6. Set SETUP_SECRET using Wrangler secrets.
7. Call POST /api/setup with setupSecret, email and a password of at least 12 characters to create the first Super Admin. Setup refuses to run once a Super Admin exists.
8. Open auth.html to sign in.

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
- Self-service password change is implemented for Super Admin and Client Admin accounts; it verifies the current password, updates the salted PBKDF2 hash and revokes all existing sessions. Email-based password reset, email invitations, MFA and production monitoring remain pending until an email provider and production infrastructure are configured. Repeated sign-in attempts are throttled per email/IP pair in a rolling 15-minute window.
- Subscriptions are paid-only: Monthly and Yearly billing cycles, each with an initial quota of 5,000 unique medicine records and 25,000 batch records. Super Admin can record offline UPI, bank transfer, cash, cheque or other payments; recording a manual payment activates/renews the subscription and creates an audit event. Client Admin demo checkout is test-only and is rejected unless PAYMENT_MODE=demo and APP_ENV is not production. Demo outcomes are stored as test_succeeded/test_failed/test_cancelled and never represent real money collected. No live gateway is connected; production payment verification and webhooks remain pending.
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
- To test in a separate non-production Worker environment only, configure APP_ENV=development and PAYMENT_MODE=demo there. Never set these values on the production Worker.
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
- For existing databases, apply `worker/migrations/0003_p1_notifications.sql` once after the P0 migration (`npx wrangler d1 execute mediwebsite-db --remote --file=worker/migrations/0003_p1_notifications.sql --config worker/wrangler.toml`). New databases should apply the latest `worker/schema.sql`.
