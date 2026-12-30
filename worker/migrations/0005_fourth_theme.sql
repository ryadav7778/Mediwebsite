-- Allow the fourth storefront theme for existing D1 databases.
-- Run with foreign-key enforcement disabled for the table rebuild; child tables
-- retain their REFERENCES tenants(id) definitions and existing rows.
PRAGMA foreign_keys = OFF;
CREATE TABLE tenants_new(
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE COLLATE NOCASE,
  city TEXT NOT NULL,
  phone TEXT DEFAULT '',
  address TEXT DEFAULT '',
  hours TEXT DEFAULT '',
  pharmacist TEXT DEFAULT '',
  about TEXT DEFAULT '',
  pharmacy_type TEXT NOT NULL DEFAULT 'retail' CHECK(pharmacy_type IN ('retail','hospital_inpatient')),
  template_key TEXT NOT NULL DEFAULT 'classic' CHECK(template_key IN ('classic','modern','compact','neighbourhood')),
  licence_number TEXT DEFAULT '',
  licence_holder TEXT DEFAULT '',
  licence_valid_until TEXT DEFAULT '',
  pharmacist_registration TEXT DEFAULT '',
  pharmacist_photo_url TEXT DEFAULT '',
  stock_updated_at TEXT,
  ptr_ptc_required INTEGER NOT NULL DEFAULT 0 CHECK(ptr_ptc_required IN (0,1)),
  status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive')),
  created_at TEXT NOT NULL DEFAULT(datetime('now')),
  updated_at TEXT NOT NULL DEFAULT(datetime('now'))
);
INSERT INTO tenants_new SELECT id,name,slug,city,phone,address,hours,pharmacist,about,pharmacy_type,template_key,licence_number,licence_holder,licence_valid_until,pharmacist_registration,pharmacist_photo_url,stock_updated_at,ptr_ptc_required,status,created_at,updated_at FROM tenants;
DROP TABLE tenants;
ALTER TABLE tenants_new RENAME TO tenants;
PRAGMA foreign_keys = ON;
