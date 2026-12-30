#!/usr/bin/env bash
set -euo pipefail
: "${MEDIWEBSITE_BACKUP_BUCKET:?Set MEDIWEBSITE_BACKUP_BUCKET to the dedicated private R2 bucket name}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
KEY="mediwebsite/d1/${STAMP}.sql"
mkdir -p .backups
FILE=".backups/${STAMP}.sql"
CHECKSUM="${FILE}.sha256"
npx wrangler d1 export mediwebsite-db --remote --skip-confirmation --output "${FILE}" --config worker/wrangler.toml
test -s "$FILE"
sha256sum "$FILE" | awk '{print $1}' > "$CHECKSUM"
SIZE="$(wc -c < "$FILE" | tr -d ' ')"
HASH="$(cat "$CHECKSUM")"
npx wrangler r2 object put "${MEDIWEBSITE_BACKUP_BUCKET}/${KEY}" --file "$FILE" --content-type application/sql --remote --force --config worker/wrangler.toml
npx wrangler r2 object put "${MEDIWEBSITE_BACKUP_BUCKET}/${KEY}.sha256" --file "$CHECKSUM" --content-type text/plain --remote --force --config worker/wrangler.toml
VERIFY=".backups/verify-${STAMP}.sql"
npx wrangler r2 object get "${MEDIWEBSITE_BACKUP_BUCKET}/${KEY}" --file "$VERIFY" --remote --config worker/wrangler.toml
test "$(sha256sum "$VERIFY" | awk '{print $1}')" = "$HASH"
rm -f "$VERIFY"
printf "INSERT INTO platform_backups(id,backup_key,backup_size,checksum,status,verified_at) VALUES('%s','%s',%s,'%s','verified',datetime('now')) ON CONFLICT(backup_key) DO UPDATE SET backup_size=excluded.backup_size,checksum=excluded.checksum,status='verified',verified_at=datetime('now');\n" "$(cat /proc/sys/kernel/random/uuid)" "$KEY" "$SIZE" "$HASH" > .backups/metadata.sql
npx wrangler d1 execute mediwebsite-db --remote --yes --file .backups/metadata.sql --config worker/wrangler.toml
echo "Verified backup: $KEY ($SIZE bytes)"
