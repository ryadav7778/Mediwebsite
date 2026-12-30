-- Apply once to an existing MediWebsite D1 database.
CREATE TABLE IF NOT EXISTS password_reset_tokens(id TEXT PRIMARY KEY,user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,token_hash TEXT NOT NULL UNIQUE,expires_at TEXT NOT NULL,used_at TEXT,created_at TEXT NOT NULL DEFAULT(datetime('now')));
CREATE INDEX IF NOT EXISTS idx_password_reset_user ON password_reset_tokens(user_id,created_at DESC);
CREATE TABLE IF NOT EXISTS email_outbox(id TEXT PRIMARY KEY,recipient TEXT NOT NULL,subject TEXT NOT NULL,html_body TEXT NOT NULL,text_body TEXT NOT NULL DEFAULT '',status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','sent','failed')),attempts INTEGER NOT NULL DEFAULT 0,last_error TEXT DEFAULT '',created_at TEXT NOT NULL DEFAULT(datetime('now')),sent_at TEXT);
CREATE INDEX IF NOT EXISTS idx_email_outbox_pending ON email_outbox(status,created_at);
CREATE TABLE IF NOT EXISTS notification_logs(id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,notification_type TEXT NOT NULL,period_key TEXT NOT NULL,recipient TEXT NOT NULL,created_at TEXT NOT NULL DEFAULT(datetime('now')),UNIQUE(tenant_id,notification_type,period_key));
