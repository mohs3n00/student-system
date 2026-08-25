-- =============================================================================
-- Migration 007: Payment System
-- Student Management System
-- =============================================================================

-- 1. Add Billing Policy to GROUPS
ALTER TABLE groups 
  ADD COLUMN IF NOT EXISTS billing_cycle TEXT DEFAULT 'monthly' CHECK (billing_cycle IN ('monthly', 'weekly', 'course')),
  ADD COLUMN IF NOT EXISTS billing_mode TEXT DEFAULT 'advance' CHECK (billing_mode IN ('advance', 'arrears')),
  ADD COLUMN IF NOT EXISTS due_day INTEGER DEFAULT 1,
  ADD COLUMN IF NOT EXISTS grace_period_days INTEGER DEFAULT 3,
  ADD COLUMN IF NOT EXISTS price NUMERIC(10, 2) DEFAULT 0.0;

-- 2. Add Billing Overrides to ENROLLMENTS
ALTER TABLE enrollments
  ADD COLUMN IF NOT EXISTS custom_price NUMERIC(10, 2),
  ADD COLUMN IF NOT EXISTS custom_grace_period_days INTEGER;

-- 3. Modify SUBSCRIPTIONS (Billing Periods)
-- The old constraint on status: ('active', 'paid', 'pending', 'expired', 'cancelled')
-- We need to drop it and add the new one.
ALTER TABLE subscriptions DROP CONSTRAINT IF EXISTS subscriptions_status_check;

ALTER TABLE subscriptions
  ADD COLUMN IF NOT EXISTS due_date DATE,
  ADD COLUMN IF NOT EXISTS grace_until_date DATE;

-- The system will compute the real-time status in the client or a view based on dates,
-- but the stored status will be simplified.
ALTER TABLE subscriptions
  ADD CONSTRAINT subscriptions_status_check 
  CHECK (status IN ('paid', 'due', 'grace_period', 'overdue', 'waived', 'cancelled'));

-- 4. Modify PAYMENTS (Transactions)
ALTER TABLE payments
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'valid' CHECK (status IN ('valid', 'voided')),
  ADD COLUMN IF NOT EXISTS client_event_id UUID UNIQUE; -- Idempotency key for offline sync

-- 5. Create Sync Event tracking for Payments
-- This allows syncing payments from the offline app.
-- (No structural change needed, sync_events table already handles this)
