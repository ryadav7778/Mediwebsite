-- Cashfree sandbox checkout metadata. Apply once after migrations 0002-0005.
ALTER TABLE subscription_payments ADD COLUMN gateway TEXT NOT NULL DEFAULT '';
ALTER TABLE subscription_payments ADD COLUMN gateway_order_id TEXT;
ALTER TABLE subscription_payments ADD COLUMN payment_session_id TEXT;
ALTER TABLE subscription_payments ADD COLUMN gateway_payment_id TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS idx_subscription_payments_gateway_order ON subscription_payments(gateway_order_id) WHERE gateway_order_id IS NOT NULL;
