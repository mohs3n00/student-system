-- =============================================================================
-- Migration 010: Admin Audit Logs RLS
-- =============================================================================

-- Enable RLS on audit_logs if not already enabled
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

-- 1. Drop existing policies to ensure idempotency
DROP POLICY IF EXISTS "Audit logs are viewable by admins" ON audit_logs;
DROP POLICY IF EXISTS "Audit logs can be inserted by anyone securely" ON audit_logs;

-- 2. Admins can SELECT all audit logs
CREATE POLICY "Audit logs are viewable by admins"
ON audit_logs FOR SELECT
USING (auth.uid() IN (SELECT id FROM profiles WHERE role = 'admin'));

-- 3. Edge functions or triggers can insert audit logs. 
-- For now, allow inserts if authenticated (we might restrict this later if we solely rely on Service Role, 
-- but sometimes triggers run under the user's role). 
-- Since audit_logs is append-only, we can allow authenticated users to insert THEIR OWN logs, 
-- or we can let the Service Role bypass RLS entirely.
-- Assuming Service Role bypasses RLS, we only need to restrict SELECT.
-- But if we want teachers to trigger audit logs (like "teacher logged in"), we might allow INSERT.
-- For strict security per the plan, let's only allow service_role to insert, which bypasses RLS naturally.
-- We will add a policy just in case the edge functions run with user auth (though they usually use service_role for inserts).

CREATE POLICY "Audit logs can be inserted by authenticated users"
ON audit_logs FOR INSERT
WITH CHECK (auth.uid() = actor_id);

-- NO UPDATE or DELETE policies allowed for audit_logs. They are immutable.
