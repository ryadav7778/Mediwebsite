PRAGMA foreign_keys = ON;
CREATE TABLE IF NOT EXISTS tenants(id TEXT PRIMARY KEY,name TEXT NOT NULL,slug TEXT NOT NULL UNIQUE COLLATE NOCASE,city TEXT NOT NULL,phone TEXT DEFAULT '',address TEXT DEFAULT '',hours TEXT DEFAULT '',pharmacist TEXT DEFAULT '',about TEXT DEFAULT '',pharmacy_type TEXT NOT NULL DEFAULT 'retail' CHECK(pharmacy_type IN ('retail','hospital_inpatient')),template_key TEXT NOT NULL DEFAULT 'classic' CHECK(template_key IN ('classic','modern','compact')),licence_number TEXT DEFAULT '',licence_holder TEXT DEFAULT '',licence_valid_until TEXT DEFAULT '',pharmacist_registration TEXT DEFAULT '',pharmacist_photo_url TEXT DEFAULT '',stock_updated_at TEXT,ptr_ptc_required INTEGER NOT NULL DEFAULT 0 CHECK(ptr_ptc_required IN (0,1)),status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive')),created_at TEXT NOT NULL DEFAULT(datetime('now')),updated_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE TABLE IF NOT EXISTS users(id TEXT PRIMARY KEY,email TEXT NOT NULL UNIQUE COLLATE NOCASE,password_salt TEXT NOT NULL,password_hash TEXT NOT NULL,role TEXT NOT NULL CHECK(role IN ('super_admin','client_admin')),tenant_id TEXT REFERENCES tenants(id) ON DELETE CASCADE,active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),created_at TEXT NOT NULL DEFAULT(datetime('now')),CHECK((role='super_admin' AND tenant_id IS NULL) OR (role='client_admin' AND tenant_id IS NOT NULL)));
CREATE TABLE IF NOT EXISTS sessions(id TEXT PRIMARY KEY,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,token_hash TEXT NOT NULL UNIQUE,expires_at TEXT NOT NULL,created_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_sessions_expiry ON sessions(expires_at);
CREATE TABLE IF NOT EXISTS medicines(id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,name TEXT NOT NULL,detail TEXT DEFAULT '',category TEXT DEFAULT '',available INTEGER NOT NULL DEFAULT 1 CHECK(available IN (0,1)),manufacturer TEXT DEFAULT '',brand_name TEXT DEFAULT '',generic_name TEXT DEFAULT '',created_at TEXT NOT NULL DEFAULT(datetime('now')),updated_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_medicines_tenant_name ON medicines(tenant_id,name);
CREATE TABLE IF NOT EXISTS medicine_batches(id TEXT PRIMARY KEY,medicine_id TEXT NOT NULL REFERENCES medicines(id) ON DELETE CASCADE,tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,batch_number TEXT NOT NULL,quantity INTEGER NOT NULL DEFAULT 0 CHECK(quantity>=0),expiry_date TEXT NOT NULL,ptr REAL,ptc REAL,created_at TEXT NOT NULL DEFAULT(datetime('now')),updated_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_batches_tenant_expiry ON medicine_batches(tenant_id,expiry_date);

CREATE TABLE IF NOT EXISTS pharmacy_documents(id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,document_type TEXT NOT NULL CHECK(document_type IN ('drug_licence','pharmacist_registration','pharmacist_photo','other')),label TEXT NOT NULL,document_url TEXT NOT NULL,verification_status TEXT NOT NULL DEFAULT 'pending' CHECK(verification_status IN ('pending','verified','rejected')),review_note TEXT DEFAULT '',uploaded_by TEXT NOT NULL REFERENCES users(id),reviewed_by TEXT REFERENCES users(id),created_at TEXT NOT NULL DEFAULT(datetime('now')),reviewed_at TEXT);
CREATE INDEX IF NOT EXISTS idx_pharmacy_documents_tenant ON pharmacy_documents(tenant_id,created_at);
CREATE INDEX IF NOT EXISTS idx_pharmacy_documents_status ON pharmacy_documents(verification_status,created_at);

CREATE TABLE IF NOT EXISTS audit_logs(id TEXT PRIMARY KEY,tenant_id TEXT REFERENCES tenants(id) ON DELETE CASCADE,actor_id TEXT NOT NULL REFERENCES users(id),action TEXT NOT NULL,entity_type TEXT NOT NULL,entity_id TEXT,summary TEXT NOT NULL DEFAULT '',created_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_audit_tenant_created ON audit_logs(tenant_id,created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_created ON audit_logs(created_at DESC);

CREATE TABLE IF NOT EXISTS login_attempts(identity_hash TEXT PRIMARY KEY,attempts INTEGER NOT NULL DEFAULT 0,window_started_at TEXT NOT NULL DEFAULT(datetime('now')),blocked_until TEXT,updated_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_login_attempts_blocked ON login_attempts(blocked_until);

CREATE TABLE IF NOT EXISTS tenant_subscriptions(tenant_id TEXT PRIMARY KEY REFERENCES tenants(id) ON DELETE CASCADE,plan_key TEXT NOT NULL DEFAULT 'free' CHECK(plan_key IN ('free','starter','growth','pro')),status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('trial','active','past_due','cancelled')),started_at TEXT NOT NULL DEFAULT(datetime('now')),renewal_date TEXT,updated_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_subscriptions_status ON tenant_subscriptions(status,plan_key);

CREATE TABLE IF NOT EXISTS subscription_plans(
 id TEXT PRIMARY KEY,
 name TEXT NOT NULL UNIQUE,
 monthly_price_paise INTEGER NOT NULL DEFAULT 0 CHECK(monthly_price_paise>=0),
 yearly_price_paise INTEGER NOT NULL DEFAULT 0 CHECK(yearly_price_paise>=0),
 pharmacy_limit INTEGER NOT NULL DEFAULT 1 CHECK(pharmacy_limit>0),
 medicine_limit INTEGER NOT NULL DEFAULT 500 CHECK(medicine_limit>0),
 features_json TEXT NOT NULL DEFAULT '[]',
 active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
 created_at TEXT NOT NULL DEFAULT(datetime('now'))
);
INSERT OR IGNORE INTO subscription_plans(id,name,monthly_price_paise,yearly_price_paise,pharmacy_limit,medicine_limit,features_json) VALUES
 ('starter','Starter',0,0,1,500,'["Single pharmacy website","Medicine catalogue","CSV import","Basic templates"]'),
 ('growth','Growth',99900,999000,1,5000,'["All Starter features","Batch and expiry tracking","Compliance dashboard","Priority support"]'),
 ('pro','Professional',199900,1999000,3,20000,'["All Growth features","Multiple pharmacy locations","Custom domain support","Advanced reports"]'),
 ('enterprise','Enterprise',499900,4999000,25,100000,'["All Professional features","Multi-location controls","Dedicated onboarding","Advanced access controls"]');
CREATE TABLE IF NOT EXISTS tenant_subscriptions(
 id TEXT PRIMARY KEY,
 tenant_id TEXT NOT NULL UNIQUE REFERENCES tenants(id) ON DELETE CASCADE,
 plan_id TEXT NOT NULL REFERENCES subscription_plans(id),
 billing_cycle TEXT NOT NULL DEFAULT 'monthly' CHECK(billing_cycle IN ('monthly','yearly')),
 status TEXT NOT NULL DEFAULT 'trial' CHECK(status IN ('trial','active','past_due','cancelled')),
 starts_at TEXT NOT NULL DEFAULT(date('now')),
 renews_at TEXT,
 notes TEXT NOT NULL DEFAULT '',
 created_at TEXT NOT NULL DEFAULT(datetime('now')),
 updated_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_subscriptions_status ON tenant_subscriptions(status,renews_at);
