-- Minimal self-service registration and email OTP verification.
ALTER TABLE users ADD COLUMN owner_name TEXT NOT NULL DEFAULT '';
ALTER TABLE users ADD COLUMN mobile TEXT NOT NULL DEFAULT '';
CREATE TABLE IF NOT EXISTS signup_email_otps(
 id TEXT PRIMARY KEY,
 email TEXT NOT NULL COLLATE NOCASE,
 code_hash TEXT NOT NULL,
 expires_at TEXT NOT NULL,
 verified_at TEXT,
 created_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_signup_email_otps_email ON signup_email_otps(email,created_at DESC);
