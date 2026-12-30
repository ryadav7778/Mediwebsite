import test from "node:test";
import assert from "node:assert/strict";
import { cashfreeRequest, verifyCashfreeWebhook } from "../src/cashfree.js";

test("Cashfree webhook signature accepts the exact timestamp plus raw body", async () => {
  const raw = '{"type":"PAYMENT_SUCCESS_WEBHOOK","data":{"order":{"order_id":"mwtest_123"}}}';
  const timestamp = "1700000000000";
  const secret = "sandbox-test-secret";
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(timestamp + raw));
  const signature = btoa(String.fromCharCode(...new Uint8Array(mac)));
  assert.equal(await verifyCashfreeWebhook(raw, timestamp, signature, secret), true);
  assert.equal(await verifyCashfreeWebhook(raw + " ", timestamp, signature, secret), false);
  assert.equal(await verifyCashfreeWebhook(raw, timestamp, signature, "wrong-secret"), false);
});

test("Cashfree webhook signature rejects missing headers", async () => {
  assert.equal(await verifyCashfreeWebhook("{}", "", "sig", "secret"), false);
});

test("Cashfree API refuses to run without server-side credentials", async () => {
  await assert.rejects(() => cashfreeRequest({}, "/orders"), /credentials are not configured/);
});
