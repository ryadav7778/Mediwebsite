import test from "node:test";
import assert from "node:assert/strict";
import worker from "../src/index.js";

function makeEnv(user = null) {
  const calls = [];
  return {
    calls,
    DB: {
      prepare(sql) {
        const statement = {
          bind(...args) { calls.push({ sql, args }); return statement; },
          async first() { if (sql.includes("FROM sessions s")) return user; if (sql.includes("SELECT 1 AS ok")) return { ok: 1 }; if (sql.includes("FROM email_outbox")) return { pending: 0, failed: 0, oldest_pending: null }; if (sql.includes("FROM sessions WHERE")) return { expired: 0 }; if (sql.includes("FROM tenants")) return { total: 0 }; return null; },
          async all() {
            if (sql.includes("FROM pharmacy_documents WHERE tenant_id=?")) {
              return { results: [{ id: "doc-alpha", tenant_id: "tenant-alpha" }] };
            }
            return { results: [] };
          },
          async run() { return { meta: { changes: 0 } }; },
        };
        return statement;
      },
    },
  };
}

async function request(path, user, method = "GET", body) {
  const env = makeEnv(user);
  const response = await worker.fetch(new Request("https://mediwebsite.test" + path, {
    method,
    headers: { cookie: user ? "mw_session=test-session" : "" , ...(body ? { "content-type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  }), env);
  return { response, env };
}

const client = { id: "user-alpha", email: "alpha@example.test", role: "client_admin", tenant_id: "tenant-alpha", tenant_name: "Alpha", tenant_slug: "alpha" };
const root = { id: "root", email: "root@example.test", role: "super_admin", tenant_id: null, tenant_name: null, tenant_slug: null };

test("private API rejects requests without a session", async () => {
  const { response } = await request("/api/tenants", null);
  assert.equal(response.status, 401);
});

test("Client Admin cannot list or create pharmacy tenants", async () => {
  const list = await request("/api/tenants", client);
  assert.equal(list.response.status, 403);
  const create = await request("/api/tenants", client, "POST", {
    name: "Attempted tenant", slug: "attempted", city: "Rampur",
    adminEmail: "other@example.test", temporaryPassword: "a-very-long-password",
  });
  assert.equal(create.response.status, 403);
});

test("Super Admin cannot access a pharmacy-only store profile endpoint", async () => {
  const { response } = await request("/api/store", root);
  assert.equal(response.status, 403);
});

test("Client Admin document listing is bound to the authenticated tenant", async () => {
  const { response, env } = await request("/api/documents", client);
  assert.equal(response.status, 200);
  const result = await response.json();
  assert.deepEqual(result.documents, [{ id: "doc-alpha", tenant_id: "tenant-alpha" }]);
  const query = env.calls.find(x => x.sql.includes("FROM pharmacy_documents WHERE tenant_id=?"));
  assert.deepEqual(query.args, ["tenant-alpha"]);
});

test("Client Admin cannot download another tenant's document", async () => {
  const env = makeEnv(client);
  env.DB.prepare = sql => ({
    bind(...args) {
      env.calls.push({ sql, args });
      return {
        async first() {
          if (sql.includes("FROM sessions s")) return client;
          if (sql.includes("FROM pharmacy_documents WHERE id=?")) {
            return { tenant_id: "tenant-beta", storage_key: "tenant-beta/secret.pdf", content_type: "application/pdf" };
          }
          return null;
        },
        async all() { return { results: [] }; },
        async run() { return { meta: { changes: 0 } }; },
      };
    },
  });
  const response = await worker.fetch(new Request("https://mediwebsite.test/api/documents/11111111-1111-4111-8111-111111111111/file", {
    headers: { cookie: "mw_session=test-session" },
  }), { DB: env.DB, DOCUMENTS: { async get() { throw new Error("must not read another tenant's object"); } } });
  assert.equal(response.status, 403);
});

test("Client Admin cannot run Super Admin DNS ownership verification", async () => {
  const { response } = await request("/api/domains/22222222-2222-4222-8222-222222222222/check-dns", client, "POST");
  assert.equal(response.status, 403);
});

test("password recovery request does not reveal whether an email exists", async () => {
  const env = makeEnv(null);
  const response = await worker.fetch(new Request("https://mediwebsite.test/api/password/forgot", {
    method: "POST", headers: { "content-type": "application/json" },
    body: JSON.stringify({ email: "unknown@example.test" }),
  }), env);
  assert.equal(response.status, 200);
  assert.match((await response.json()).message, /If an active account matches/);
});

test("Client Admin cannot access Super Admin reporting", async () => {
  const { response } = await request("/api/reports/overview", client);
  assert.equal(response.status, 403);
});

test("Client Admin cannot view platform operations or resolve alerts", async () => {
  const status = await request("/api/ops/status", client);
  assert.equal(status.response.status, 403);
  const alerts = await request("/api/ops/alerts", client);
  assert.equal(alerts.response.status, 403);
  const resolve = await request("/api/ops/alerts/33333333-3333-4333-8333-333333333333/resolve", client, "POST");
  assert.equal(resolve.response.status, 403);
});

test("Super Admin can read platform health summary", async () => {
  const { response } = await request("/api/ops/status", root);
  assert.equal(response.status, 200);
  const result = await response.json();
  assert.equal(result.status.database.ok, true);
  assert.equal(typeof result.status.emailQueue.pending, "number");
});
