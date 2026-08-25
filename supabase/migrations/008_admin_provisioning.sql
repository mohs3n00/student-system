-- =============================================================================
-- Migration 008: Admin Provisioning & Global Access
-- =============================================================================

-- Add force_password_change to profiles
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS force_password_change BOOLEAN DEFAULT FALSE;

-- Add device_limit to licenses
ALTER TABLE licenses ADD COLUMN IF NOT EXISTS device_limit INTEGER NOT NULL DEFAULT 1;

-- =============================================================================
-- Grant Admin FULL Access (Additive Policies)
-- Admins need access to all tables. We add these safely without dropping others.
-- =============================================================================

DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'organizations', 'profiles', 'licenses', 'teachers', 'parents',
    'students', 'student_parents', 'courses', 'groups', 'enrollments', 
    'subscriptions', 'payments', 'sessions', 'attendance', 'devices', 
    'sync_events', 'audit_logs'
  ] LOOP
    -- Drop the admin_all policy if it exists so this script is idempotent
    EXECUTE format('DROP POLICY IF EXISTS "admin_all_%s" ON %s', t, t);
    
    -- Create the policy granting ALL access to admins
    EXECUTE format(
      'CREATE POLICY "admin_all_%s" ON %s FOR ALL USING (auth.uid() IN (SELECT id FROM profiles WHERE role = ''admin''))',
      t, t
    );
  END LOOP;
END;
$$;
