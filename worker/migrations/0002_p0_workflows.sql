-- Apply once to an existing MediWebsite D1 database.
ALTER TABLE pharmacy_documents ADD COLUMN storage_key TEXT DEFAULT '';
ALTER TABLE pharmacy_documents ADD COLUMN content_type TEXT DEFAULT '';
ALTER TABLE pharmacy_documents ADD COLUMN file_size INTEGER;
ALTER TABLE tenant_domains ADD COLUMN verification_token TEXT DEFAULT '';
ALTER TABLE tenant_domains ADD COLUMN dns_verified_at TEXT;
CREATE TABLE IF NOT EXISTS subscription_receipts(id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,payment_id TEXT NOT NULL UNIQUE REFERENCES subscription_payments(id) ON DELETE CASCADE,receipt_number TEXT NOT NULL UNIQUE,amount_rupees REAL NOT NULL CHECK(amount_rupees>0),billing_cycle TEXT NOT NULL CHECK(billing_cycle IN ('monthly','yearly')),payment_mode TEXT NOT NULL,reference TEXT DEFAULT '',payment_date TEXT NOT NULL,issued_at TEXT NOT NULL DEFAULT(datetime('now')),issued_by TEXT REFERENCES users(id));
CREATE INDEX IF NOT EXISTS idx_subscription_receipts_tenant ON subscription_receipts(tenant_id,issued_at DESC);
