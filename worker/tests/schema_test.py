import pathlib
import sqlite3
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCHEMA = ROOT / "worker" / "schema.sql"


class MediWebsiteSchemaTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.db.execute("PRAGMA foreign_keys = ON")
        self.db.executescript(SCHEMA.read_text(encoding="utf-8"))
        self.db.execute(
            "INSERT INTO tenants(id,name,slug,city) VALUES('t1','Test Pharmacy','test-pharmacy','Bareilly')"
        )
        self.db.execute(
            "INSERT INTO users(id,email,password_salt,password_hash,role,tenant_id) VALUES('u1','owner@example.in','salt','hash','client_admin','t1')"
        )

    def tearDown(self):
        self.db.close()

    def test_core_tables_and_indexes_exist(self):
        names = {row[0] for row in self.db.execute(
            "SELECT name FROM sqlite_master WHERE type='table'"
        )}
        for table in (
            "tenants", "users", "sessions", "medicines", "medicine_batches",
            "pharmacy_documents", "audit_logs", "tenant_subscriptions",
            "subscription_payments", "tenant_domains", "login_attempts",
        ):
            self.assertIn(table, names)

    def test_document_types_and_states_are_constrained(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO pharmacy_documents(id,tenant_id,document_type,label,document_url,uploaded_by) VALUES('d0','t1','passport','ID','https://example.in/id','u1')"
            )
        self.db.execute(
            "INSERT INTO pharmacy_documents(id,tenant_id,document_type,label,document_url,uploaded_by) VALUES('d1','t1','drug_licence','Retail licence','https://example.in/licence','u1')"
        )
        self.db.execute(
            "UPDATE pharmacy_documents SET verification_status='verified' WHERE id='d1'"
        )
        self.assertEqual(
            self.db.execute("SELECT verification_status FROM pharmacy_documents WHERE id='d1'").fetchone()[0],
            "verified",
        )

    def test_domain_is_unique_case_insensitively_and_status_is_constrained(self):
        self.db.execute(
            "INSERT INTO tenant_domains(id,tenant_id,domain,requested_by) VALUES('dom1','t1','store.example.in','u1')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO tenant_domains(id,tenant_id,domain,requested_by) VALUES('dom2','t1','STORE.EXAMPLE.IN','u1')"
            )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "UPDATE tenant_domains SET status='live' WHERE id='dom1'"
            )

    def test_paid_plan_and_payment_states_are_constrained(self):
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO tenant_subscriptions(tenant_id,plan_key,status) VALUES('t1','free','active')"
            )
        self.db.execute(
            "INSERT INTO tenant_subscriptions(tenant_id,plan_key,status,renewal_date) VALUES('t1','monthly','active','2030-01-01')"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.db.execute(
                "INSERT INTO subscription_payments(id,tenant_id,plan_key,billing_cycle,amount_rupees,payment_mode,status) VALUES('p1','t1','monthly','monthly',100,'upi','paid')"
            )

    def test_tenant_deletion_cascades_owned_records(self):
        self.db.execute(
            "INSERT INTO medicines(id,tenant_id,name) VALUES('m1','t1','Paracetamol')"
        )
        self.db.execute(
            "INSERT INTO pharmacy_documents(id,tenant_id,document_type,label,document_url,uploaded_by) VALUES('d2','t1','other','Supporting file','https://example.in/file','u1')"
        )
        self.db.execute("DELETE FROM tenants WHERE id='t1'")
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM medicines").fetchone()[0], 0)
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM pharmacy_documents").fetchone()[0], 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
