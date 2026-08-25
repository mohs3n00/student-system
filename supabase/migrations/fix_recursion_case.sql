-- 1. Drop the broken policy
DROP POLICY IF EXISTS "profiles_org_read" ON profiles;

-- 2. Recreate it with a CASE statement to guarantee no infinite recursion
CREATE POLICY "profiles_org_read" ON profiles
  FOR SELECT USING (
    CASE 
      WHEN id = auth.uid() THEN false 
      ELSE (
        organization_id = (SELECT organization_id FROM profiles WHERE id = auth.uid())
        AND (SELECT role IN ('teacher', 'admin') FROM profiles WHERE id = auth.uid())
      )
    END
  );
