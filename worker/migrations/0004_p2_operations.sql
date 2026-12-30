-- Apply once to an existing MediWebsite D1 database after migrations 0002 and 0003.
CREATE TABLE IF NOT EXISTS ops_alerts(id TEXT PRIMARY KEY,code TEXT NOT NULL UNIQUE,severity TEXT NOT NULL CHECK(severity IN ('warning','error','critical')),message TEXT NOT NULL,occurrences INTEGER NOT NULL DEFAULT 1,first_seen_at TEXT NOT NULL DEFAULT(datetime('now')),last_seen_at TEXT NOT NULL DEFAULT(datetime('now')),last_notified_at TEXT,resolved_at TEXT);
CREATE INDEX IF NOT EXISTS idx_ops_alerts_open ON ops_alerts(resolved_at,last_seen_at DESC);
CREATE TABLE IF NOT EXISTS platform_backups(id TEXT PRIMARY KEY,backup_key TEXT NOT NULL UNIQUE,backup_size INTEGER NOT NULL CHECK(backup_size>=0),checksum TEXT NOT NULL,status TEXT NOT NULL CHECK(status IN ('verified','failed')),created_at TEXT NOT NULL DEFAULT(datetime('now')),verified_at TEXT);
CREATE INDEX IF NOT EXISTS idx_platform_backups_created ON platform_backups(created_at DESC);
