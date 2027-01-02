import test from "node:test";
import assert from "node:assert/strict";
import { addBillingMonths, dateOk, renewalBaseDate, PLAN_LIMITS, PLAN_PRICES, priceBreakdown } from "../src/index.js";

test("dateOk accepts real calendar dates only", () => {
  assert.equal(dateOk("2028-02-29"), true);
  assert.equal(dateOk("2027-02-29"), false);
  assert.equal(dateOk("2027-13-01"), false);
  assert.equal(dateOk("2027-2-01"), false);
  assert.equal(dateOk("not-a-date"), false);
});

test("monthly renewal clamps month-end dates", () => {
  assert.equal(addBillingMonths("2027-01-31", 1), "2027-02-28");
  assert.equal(addBillingMonths("2028-01-31", 1), "2028-02-29");
  assert.equal(addBillingMonths("2027-03-31", 1), "2027-04-30");
});

test("yearly renewal preserves valid calendar day", () => {
  assert.equal(addBillingMonths("2028-02-29", 12), "2029-02-28");
  assert.equal(addBillingMonths("2027-06-15", 12), "2028-06-15");
});

test("only paid monthly and yearly plans are configured", () => {
  assert.deepEqual(Object.keys(PLAN_LIMITS).sort(), ["monthly", "yearly"]);
  assert.equal(PLAN_LIMITS.monthly.medicines, 5000);
  assert.equal(PLAN_LIMITS.yearly.batches, 25000);
});

test("monthly and yearly subscription prices add 18 percent GST exactly", () => {
  assert.deepEqual(priceBreakdown("monthly"), { base: 149, gstRate: 18, gst: 26.82, total: 175.82, currency: "INR" });
  assert.deepEqual(priceBreakdown("yearly"), { base: 999, gstRate: 18, gst: 179.82, total: 1178.82, currency: "INR" });
  assert.equal(PLAN_PRICES.monthly, 14900);
  assert.equal(PLAN_PRICES.yearly, 99900);
});
