import pathlib
import sqlite3
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCHEMA = ROOT / "worker" / "schema.sql"


class MediWebsiteSchemaTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.db.row_factory = sqlite3.Row
        self.db.execute("PRAGMA foreign_keys = ON")
        self.db.executescript(SCHEMA.read_text(encoding="utf-8"))
        self.db.execute(
            "INSERT INTO tenants(id,name,slug,city) VALUES"
            "('t1','Alpha Pharmacy','alpha','Bareilly'),"
            "('t2','Beta Pharmacy','beta','Rampur')"
        )
        self.db.execute(
            "INSERT INTO users(id,email,password_salt,password_hash,role,tenant_id) "
            "VALUES('u1','owner@alpha.test','salt','hash','client_admin','t1'),"
            "('u2','owner@beta.test','salt','hash','client_admin','t2'),"
            "('root','root@test.invalid','salt','hash','super_admin',NULL)"
        )

    def tearDown(self):
        self.db.close()

    def test_core_tables_exist(self):
        names = {r[0] for r in self.db.execute(
            "SELECT name FROM sqlite_master WHERE type='table'"
        )}
        for table in (
            "tenants", "users", "sessions", "medicines", "medicine_batches",
            "pharmacy_documents", "audit_logs", "tenant_subscriptions",
            "subscription_payments", "tenant_domains", "login_attempts", "subscription_receipts",
            "password_reset_tokens", "email_outbox", "notification_logs",
            "ops_alerts", "platform_backups",
        ):
            self.assertIn(table, names)

    def test_all_four_storefront_themes_are_allowed(self):
        self.db.execute(
            "INSERT INTO tenants(id,name,slug,city,template_key) "
            "VALUES('t3','Neighbourhood Pharmacy','neighbourhood-pharmacy','Bareilly','neighbourhood')"
        )
        value = self.db.execute(
            "SELECT template_key FROM tenants WHERE id='t3'"
        ).fetchone()[0]
        self.assertEqual(value, "neighbourhood")

    def test_existing_database_theme_migration_preserves_tenant_and_user(self):
        old_schema = SCHEMA.read_text(encoding="utf-8").replace(
            "('classic','modern','compact','neighbourhood')",
            "('classic','modern','compact')",
        )
        db = sqlite3.connect(":memory:")
        db.execute("PRAGMA foreign_keys = ON")
        db.executescript(old_schema)
        db.execute(
            "INSERT INTO tenants(id,name,slug,city) VALUES('legacy','Legacy Pharmacy','legacy','Bareilly')"
        )
        db.execute(
            "INSERT INTO users(id,email,password_salt,password_hash,role,tenant_id) "
            "VALUES('legacy-user','legacy@example.test','salt','hash','client_admin','legacy')"
        )
        db.commit()
        db.executescript((ROOT / "worker" / "migrations" / "0005_fourth_theme.sql").read_text(encoding="utf-8"))
        db.execute(
            "UPDATE tenants SET template_key='neighbourhood' WHERE id='legacy'"
        )
        self.assertEqual(db.execute("SELECT template_key FROM tenants WHERE id='legacy'").fetchone()[0], "neighbourhood")
        self.assertEqual(db.execute("SELECT tenant_id FROM users WHERE id='legacy-user'").fetchone()[0], "legacy")
        db.close()

    def test_tenant_scoped_catalogue_query(self):
        self.db.execute(
            "INSERT INTO medicines(id,tenant_id,name) VALUES"
            "('m1','t1','Paracetamol'),('m2','t2','Cetirizine')"
        )
        rows = self.db.execute(
            "SELECT id FROM medicines WHERE tenant_id=?", ("t1",)
        ).fetchall()
        self.assertEqual([r["id"] for r in rows], ["m1"])

    def test_custom_domain_is_unique_case_insensitively(self):
        self.db.execute(
            "INSERT INTO tenant_domains(id,tenant_id,domain,requested_by) "
            "VALUES('d1','t1','shop.example.com','u1')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO tenant_domains(id,tenant_id,domain,requested_by) "
                "VALUES('d2','t2','SHOP.EXAMPLE.COM','u2')"
            )

    def test_latest_document_review_controls_publication(self):
        self.db.execute(
            "INSERT INTO pharmacy_documents(id,tenant_id,document_type,label,document_url,uploaded_by,verification_status,created_at) "
            "VALUES('old','t1','drug_licence','Old licence','https://files.test/old','u1','verified','2026-01-01 00:00:00'),"
            "('new','t1','drug_licence','Renewed licence','https://files.test/new','u1','pending','2026-02-01 00:00:00'),"
            "('reg','t1','pharmacist_registration','Registration','https://files.test/reg','u1','verified','2026-01-01 00:00:00'),"
            "('photo','t1','pharmacist_photo','Photo','https://files.test/photo','u1','verified','2026-01-01 00:00:00')"
        )
        verified = self.db.execute(
            "SELECT COUNT(*) FROM ("
            "SELECT document_type,verification_status,"
            "ROW_NUMBER() OVER(PARTITION BY document_type ORDER BY created_at DESC,id DESC) AS position "
            "FROM pharmacy_documents WHERE tenant_id=? AND document_type IN "
            "('drug_licence','pharmacist_registration','pharmacist_photo')) latest "
            "WHERE position=1 AND verification_status='verified'",
            ("t1",)
        ).fetchone()[0]
        self.assertEqual(verified, 2)

    def test_only_unverified_documents_can_be_deleted(self):
        self.db.execute(
            "INSERT INTO pharmacy_documents(id,tenant_id,document_type,label,document_url,uploaded_by,verification_status) "
            "VALUES('pending','t1','other','Pending','https://files.test/pending','u1','pending'),"
            "('verified','t1','other','Verified','https://files.test/verified','u1','verified')"
        )
        pending = self.db.execute(
            "DELETE FROM pharmacy_documents WHERE id=? AND tenant_id=? AND verification_status!='verified'",
            ("pending", "t1")
        )
        verified = self.db.execute(
            "DELETE FROM pharmacy_documents WHERE id=? AND tenant_id=? AND verification_status!='verified'",
            ("verified", "t1")
        )
        self.assertEqual(pending.rowcount, 1)
        self.assertEqual(verified.rowcount, 0)

    def test_subscription_and_payment_states_are_constrained(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO tenant_subscriptions(tenant_id,plan_key,status) "
                "VALUES('t1','free','active')"
            )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO subscription_payments(id,tenant_id,plan_key,billing_cycle,amount_rupees,payment_mode,status) "
                "VALUES('p1','t1','monthly','monthly',100,'upi','paid')"
            )

    def test_document_storage_metadata_columns_exist(self):
        columns = {r[1] for r in self.db.execute("PRAGMA table_info(pharmacy_documents)")}
        self.assertTrue({"storage_key", "content_type", "file_size"}.issubset(columns))


    def test_subscription_receipt_is_one_to_one_with_payment(self):
        self.db.execute(
            "INSERT INTO subscription_payments(id,tenant_id,plan_key,billing_cycle,amount_rupees,payment_mode,status,payment_date) "
            "VALUES('pay1','t1','monthly','monthly',499,'upi','manual_paid','2026-12-30')"
        )
        self.db.execute(
            "INSERT INTO subscription_receipts(id,tenant_id,payment_id,receipt_number,amount_rupees,billing_cycle,payment_mode,payment_date) "
            "VALUES('r1','t1','pay1','MWR-20261230-0001',499,'monthly','upi','2026-12-30')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO subscription_receipts(id,tenant_id,payment_id,receipt_number,amount_rupees,billing_cycle,payment_mode,payment_date) "
                "VALUES('r2','t1','pay1','MWR-20261230-0002',499,'monthly','upi','2026-12-30')"
            )

    def test_domain_ownership_challenge_columns_exist(self):
        columns = {r[1] for r in self.db.execute("PRAGMA table_info(tenant_domains)")}
        self.assertTrue({"verification_token", "dns_verified_at"}.issubset(columns))


    def test_password_reset_tokens_are_one_time_and_expiring(self):
        self.db.execute(
            "INSERT INTO password_reset_tokens(id,user_id,token_hash,expires_at) "
            "VALUES('reset1','u1','hash1','2027-01-01 00:00:00')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO password_reset_tokens(id,user_id,token_hash,expires_at) "
                "VALUES('reset2','u1','hash1','2027-01-01 00:00:00')"
            )

    def test_weekly_notification_is_unique_per_tenant_and_period(self):
        self.db.execute(
            "INSERT INTO notification_logs(id,tenant_id,notification_type,period_key,recipient) "
            "VALUES('n1','t1','weekly_stock_reminder','2026-12-28','owner@alpha.test')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO notification_logs(id,tenant_id,notification_type,period_key,recipient) "
                "VALUES('n2','t1','weekly_stock_reminder','2026-12-28','owner@alpha.test')"
            )


    def test_operational_alerts_are_deduplicated_by_code(self):
        self.db.execute(
            "INSERT INTO ops_alerts(id,code,severity,message) "
            "VALUES('a1','api-internal-error','critical','Unexpected error')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO ops_alerts(id,code,severity,message) "
                "VALUES('a2','api-internal-error','critical','Repeated error')"
            )

    def test_backup_records_require_unique_key_and_checksum_status(self):
        self.db.execute(
            "INSERT INTO platform_backups(id,backup_key,backup_size,checksum,status) "
            "VALUES('b1','mediwebsite/d1/one.sql',100,'abc123','verified')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO platform_backups(id,backup_key,backup_size,checksum,status) "
                "VALUES('b2','mediwebsite/d1/one.sql',100,'abc123','verified')"
            )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO platform_backups(id,backup_key,backup_size,checksum,status) "
                "VALUES('b3','mediwebsite/d1/two.sql',100,'abc123','unknown')"
            )

    def test_tenant_deletion_cascades_owned_records(self):
        self.db.execute(
            "INSERT INTO medicines(id,tenant_id,name) VALUES('m1','t1','Paracetamol')"
        )
        self.db.execute(
            "INSERT INTO pharmacy_documents(id,tenant_id,document_type,label,document_url,uploaded_by) "
            "VALUES('d1','t1','other','Supporting file','https://files.test/file','u1')"
        )
        self.db.execute("DELETE FROM tenants WHERE id='t1'")
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM medicines").fetchone()[0], 0)
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM pharmacy_documents").fetchone()[0], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
