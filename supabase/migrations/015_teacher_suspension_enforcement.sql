-- =============================================================================
-- Migration 015: Teacher Suspension Enforcement
-- =============================================================================
-- This fixes the requirement: "When suspended: Teacher should be denied 
-- protected operations server-side. A stale local session must NOT bypass suspension."

BEGIN;

CREATE OR REPLACE FUNCTION has_active_license() 
RETURNS BOOLEAN 
LANGUAGE plpgsql 
STABLE 
SECURITY DEFINER 
SET search_path = public 
AS $$
DECLARE 
  v_active BOOLEAN;
BEGIN 
  SELECT EXISTS (
    SELECT 1 
    FROM licenses l
    JOIN teachers t ON t.profile_id = l.teacher_id
    WHERE l.teacher_id = auth.uid() 
      AND l.status IN ('active', 'grace') 
      AND l.expires_at > NOW()
      AND t.is_active = true
  ) INTO v_active;
  RETURN COALESCE(v_active, false);
END;
$$;
ALTER FUNCTION has_active_license() OWNER TO postgres;

COMMIT;
