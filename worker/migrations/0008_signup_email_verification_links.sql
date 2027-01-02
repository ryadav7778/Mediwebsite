-- One-time email verification links for self-service pharmacy signup.
CREATE TABLE IF NOT EXISTS signup_email_verifications(
 id TEXT PRIMARY KEY,
 email TEXT NOT NULL COLLATE NOCASE,
 token_hash TEXT NOT NULL UNIQUE,
 expires_at TEXT NOT NULL,
 verified_at TEXT,
 created_at TEXT NOT NULL DEFAULT(datetime('now'))
);
CREATE INDEX IF NOT EXISTS idx_signup_email_verifications_email ON signup_email_verifications(email,created_at DESC);
