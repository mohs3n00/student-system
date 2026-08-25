-- =============================================================================
-- Fix for Infinite Recursion in Profiles and Admin License Bypass
-- Please copy and paste this entire script into your Supabase SQL Editor and run it.
-- =============================================================================

-- 1. Fix the infinite recursion on the profiles table
DROP POLICY IF EXISTS "profiles_org_read" ON profiles;

CREATE POLICY "profiles_org_read" ON profiles
  FOR SELECT USING (
    id != auth.uid() 
    AND organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

-- 2. Update has_active_license to allow admins to bypass the license check,
--    and ensure suspended teachers (is_active = false) are restricted.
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
