-- Migration 012: Admin License Bypass and Teacher Suspension
-- Ensures that the admin role is exempt from teacher licensing restrictions.
-- Ensures that suspended teachers (is_active = false) cannot write to the database.

CREATE OR REPLACE FUNCTION has_active_license()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT 
    (SELECT role = 'admin' FROM profiles WHERE id = auth.uid()) 
    OR 
    (
      EXISTS (
        SELECT 1 FROM licenses
        WHERE teacher_id = auth.uid()
          AND status IN ('active', 'grace')
          AND expires_at > NOW()
      )
      AND
      EXISTS (
        SELECT 1 FROM teachers
        WHERE profile_id = auth.uid()
          AND is_active = TRUE
      )
    )
$$;
