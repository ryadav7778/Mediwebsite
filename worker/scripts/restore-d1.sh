#!/usr/bin/env bash
set -euo pipefail
: "${MEDIWEBSITE_BACKUP_BUCKET:?Set MEDIWEBSITE_BACKUP_BUCKET to the dedicated private R2 bucket name}"
: "${BACKUP_KEY:?Set BACKUP_KEY to an exact mediwebsite/d1/*.sql object key}"
: "${RESTORE_DATABASE:?Set RESTORE_DATABASE to a newly created empty D1 database name}"
if [[ "${RESTORE_CONFIRM:-}" != "RESTORE" ]]; then echo "Refusing restore. Set RESTORE_CONFIRM=RESTORE after confirming the target D1 database."; exit 2; fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"
mkdir -p .backups
FILE=".backups/restore.sql"
CHECKSUM=".backups/restore.sql.sha256"
npx wrangler r2 object get "${MEDIWEBSITE_BACKUP_BUCKET}/${BACKUP_KEY}" --file "$FILE" --remote --config worker/wrangler.toml
npx wrangler r2 object get "${MEDIWEBSITE_BACKUP_BUCKET}/${BACKUP_KEY}.sha256" --file "$CHECKSUM" --remote --config worker/wrangler.toml
EXPECTED="$(cat "$CHECKSUM")"
ACTUAL="$(sha256sum "$FILE" | awk '{print $1}')"
test -n "$EXPECTED" && test "$EXPECTED" = "$ACTUAL" || { echo "Backup checksum mismatch; restore aborted."; exit 3; }
echo "Verified backup $BACKUP_KEY. This operation writes into the new remote D1 database: $RESTORE_DATABASE."
APPLY_FILE=".backups/restore-apply.sql"
sed -E '/^[[:space:]]*(BEGIN TRANSACTION|COMMIT);[[:space:]]*$/Id' "$FILE" > "$APPLY_FILE"
npx wrangler d1 execute "$RESTORE_DATABASE" --remote --yes --file "$APPLY_FILE" --config worker/wrangler.toml
echo "Restore SQL applied. Verify application data and platform health before reopening traffic."
