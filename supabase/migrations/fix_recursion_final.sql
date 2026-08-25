DROP POLICY IF EXISTS "profiles_org_read" ON profiles;

CREATE POLICY "profiles_org_read" ON profiles
  FOR SELECT USING (
    CASE 
      WHEN id = auth.uid() THEN false 
      ELSE (
        organization_id = (
          SELECT p.organization_id 
          FROM profiles p 
          WHERE p.id = auth.uid() AND p.id != profiles.id 
          LIMIT 1
        )
        AND (
          SELECT p.role 
          FROM profiles p 
          WHERE p.id = auth.uid() AND p.id != profiles.id 
          LIMIT 1
        ) IN ('teacher', 'admin')
      )
    END
  );
