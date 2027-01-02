import test from "node:test";
import assert from "node:assert/strict";
import vm from "node:vm";
import { readFile } from "node:fs/promises";

const read = path => readFile(new URL("../../" + path, import.meta.url), "utf8");

test("dedicated live storefront contains every DOM target used by app.js", async () => {
  const [html, app] = await Promise.all([read("store.html"), read("app.js")]);
  const ids = [...app.matchAll(/querySelector\("#([^"]+)"\)/g)].map(match => match[1]);
  for (const id of new Set(ids)) assert.match(html, new RegExp('id="' + id + '"'), "missing storefront element #" + id);
  assert.match(html, /<script src="app\.js"><\/script>/);
});

test("all four storefront themes are selectable in both admin workspaces and styled publicly", async () => {
  const [admin, client, css] = await Promise.all([read("admin.html"), read("client.html"), read("store.css")]);
  for (const key of ["classic", "modern", "compact", "neighbourhood"]) {
    assert.match(admin, new RegExp('value="' + key + '"'));
    assert.match(client, new RegExp('value="' + key + '"'));
    if (key !== "classic") assert.ok(css.includes('data-template="' + key + '"' ) || css.includes('data-template=' + key));
  }
});

test("pharmacy previews and QR codes use the dedicated storefront page", async () => {
  const [adminJs, clientJs, store, app] = await Promise.all([read("admin.js"), read("client.js"), read("store.html"), read("app.js")]);
  assert.match(adminJs, /store\.html\?pharmacy=/);
  assert.match(clientJs, /new URL\("\/store\.html",location\.origin\)/);
  assert.match(store, /id="complianceDetails"/);
  assert.match(store, /id="storeActions"/);
  assert.match(await read("client.html"), /preview=1/);
  assert.match(app, /credentials:"same-origin"/);
  assert.match(await read("client.html"), /Preview my website design/);
  assert.match(app, /const preview=/);
});

test("self-service signup and pharmacy customer navigation are present", async () => {
  const signup = await read("signup.html");
  const js = await read("signup.js");
  const [worker, client] = await Promise.all([read("worker/src/index.js"), read("client.js")]);
  assert.match(signup, /Admin email \/ username/);
  assert.match(signup, /Send email verification link/);
  assert.match(signup, /No OTP required/);
  assert.match(signup, /Create account & continue/);
  assert.match(js, /\/api\/signup/);
  assert.match(signup, /name="pharmacyName"/);
  assert.match(signup, /name="ownerName"/);
  assert.match(signup, /name="phone"/);
  assert.match(js, /signup\/send-verification/);
  assert.match(js, /verifiedEmail/);
  assert.match(worker, /signup_email_verifications/);
  assert.match(worker, /Verify your email using the link/);
  assert.match(client, /demoForm\.elements\.plan\.value=s\.plan/);
  assert.match(client, /payment is not enabled in this environment/);
  assert.match(worker, /p===\"\/api\/signup\"/);
  const store = await read("store.html");
  for (const item of ["Home","Medicines","Categories","About pharmacy","Pharmacist","Stock updates","Contact"]) assert.ok(store.includes(item));
});

test("CSV and Excel inventory import validates size, rows, batches and existing catalogue matches", async () => {
  const client = await read("client.js");
  assert.match(client, /function parseCsvRecords\(source\)/);
  assert.match(client, /File is larger than 10 MB/);
  assert.match(client, /Maximum 5,000 data rows per import/);
  assert.match(client, /Multiple batches for one medicine are supported/);
  assert.match(client, /Batch already exists; edit it in Batch & expiry instead/);
  assert.match(client, /Existing medicine — skipped/);
  assert.match(client, /ptr:row\.ptr===""\?null:Number\(row\.ptr\)/);
  assert.match(client, /medicineIds=new Map\(data\.items\.map/);
});

test("CSV parser handles real line endings, quoted commas, escaped quotes and blank rows", async () => {
  const client = await read("client.js");
  const start = client.indexOf("function parseCsvRecords(source){");
  const end = client.indexOf('\n$("#csvFile").addEventListener', start);
  assert.ok(start >= 0 && end > start, "CSV parser source should be present");
  const parseCsvRecords = vm.runInNewContext("(" + client.slice(start, end) + ")");
  assert.deepEqual(JSON.parse(JSON.stringify(parseCsvRecords('name,detail,quantity\r\nParacetamol,"500 mg, tablet",10\r\n\r\n"Cough ""Care""","Bottle",5\n'))), [
    ["name", "detail", "quantity"],
    ["Paracetamol", "500 mg, tablet", "10"],
    ['Cough "Care"', "Bottle", "5"]
  ]);
  assert.throws(() => parseCsvRecords('name,detail\n"unfinished,field'), /unclosed quoted field/);
  assert.match(client, /\\.xlsx\?\$\/i/);
});

test("sample demo clearly labels its catalogue as illustrative and not for online ordering", async () => {
  const demo = await read("demo.html");
  assert.ok(demo.includes("store.html?design=classic"));
  assert.match(demo, /Explore pharmacy website designs/);
  assert.doesNotMatch(demo, /Add to cart|Checkout|Place order/i);
  const store = await read("store.html");
  assert.match(store, /Medicine availability/);
  assert.match(store, /Pharmacy information/);
  assert.match(store, /id="pharmacistName"/);
  for (const id of ["contactPhone","contactEmail","contactAddress","contactHours","hoursValue","footerPhone","footerEmail","footerAddress","footerHours","footerCopyrightName"]) assert.match(store, new RegExp(`id="${id}"`));
  assert.match(store, /class="footer-main"/);
  assert.match(store, /id="hours"/);
  assert.match(await read("app.js"), /function renderContactDetails/);
  assert.match(await read("store.css"), /\.footer-main/);
  assert.match(store, /id="demoCertificate"/);
  assert.match(store, /id="demoPharmacistPhoto"/);
  assert.match(await read("app.js"), /Sample pack/);
  assert.ok((await read("app.js")).includes("https://images.unsplash.com"));
  assert.match(await read("store.css"), /\.certificate-sheet/);
  assert.match(await read("demo.html"), /Open Classic preview/);
  assert.match(await read("demo.html"), /Open Modern preview/);
  assert.match(await read("demo.html"), /Open Clinic preview/);
  assert.match(await read("demo.html"), /Open Neighbourhood preview/);
  assert.match(await read("app.js"), /host.endsWith\("\.workers\.dev"\)/);
});

test("new pharmacy accounts must activate a paid subscription before setup writes", async () => {
  const [worker, client] = await Promise.all([read("worker/src/index.js"), read("client.js")]);
  assert.match(worker, /PAYMENT_REQUIRED/);
  assert.match(worker, /m!=="GET"&&m!=="HEAD"/);
  assert.match(worker, /activeSubscription\(env,a\.tenant_id\)/);
  assert.match(client, /function applyPaymentGate\(active\)/);
  assert.match(client, /applyPaymentGate\(s\.status==="active"\)/);
  assert.match(client, /Complete your Monthly or Yearly subscription payment/);
});
