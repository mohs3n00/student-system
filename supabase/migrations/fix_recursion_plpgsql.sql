-- 1. Drop the problematic profiles policy
DROP POLICY IF EXISTS "profiles_org_read" ON profiles;

-- 2. Update all helper functions that query "profiles" to use plpgsql and bypass RLS properly
CREATE OR REPLACE FUNCTION auth_org_id()
RETURNS UUID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  org_id UUID;
BEGIN
  SELECT organization_id INTO org_id FROM profiles WHERE id = auth.uid();
  RETURN org_id;
END;
$$;

CREATE OR REPLACE FUNCTION auth_role()
RETURNS TEXT
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  r TEXT;
BEGIN
  SELECT role INTO r FROM profiles WHERE id = auth.uid();
  RETURN r;
END;
$$;

CREATE OR REPLACE FUNCTION is_teacher_or_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  is_valid BOOLEAN;
BEGIN
  SELECT role IN ('teacher', 'admin') INTO is_valid FROM profiles WHERE id = auth.uid();
  RETURN COALESCE(is_valid, false);
END;
$$;

CREATE OR REPLACE FUNCTION is_parent()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  is_p BOOLEAN;
BEGIN
  SELECT role = 'parent' INTO is_p FROM profiles WHERE id = auth.uid();
  RETURN COALESCE(is_p, false);
END;
$$;

-- 3. Recreate the policy using the updated functions
CREATE POLICY "profiles_org_read" ON profiles
  FOR SELECT USING (
    id != auth.uid() 
    AND organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );
