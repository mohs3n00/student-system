-- =============================================================================
-- Migration 013: Eliminate profiles RLS recursion without weakening RLS
-- =============================================================================
-- The old admin policies queried public.profiles directly from policies on that
-- same table. PostgreSQL correctly rejects that circular policy evaluation with
-- 42P17. Role lookups must go through SECURITY DEFINER helpers instead.

CREATE OR REPLACE FUNCTION public.auth_role()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  current_role text;
BEGIN
  SELECT p.role INTO current_role
  FROM public.profiles AS p
  WHERE p.id = auth.uid();
  RETURN current_role;
END;
$$;

CREATE OR REPLACE FUNCTION public.auth_org_id()
RETURNS uuid
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  current_org_id uuid;
BEGIN
  SELECT p.organization_id INTO current_org_id
  FROM public.profiles AS p
  WHERE p.id = auth.uid();
  RETURN current_org_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  RETURN COALESCE(public.auth_role() = 'admin', false);
END;
$$;

CREATE OR REPLACE FUNCTION public.is_teacher_or_admin()
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  RETURN COALESCE(public.auth_role() IN ('teacher', 'admin'), false);
END;
$$;

CREATE OR REPLACE FUNCTION public.is_parent()
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  RETURN COALESCE(public.auth_role() = 'parent', false);
END;
$$;

-- Profiles policies must never subquery profiles directly.
DROP POLICY IF EXISTS "profiles_org_read" ON public.profiles;
DROP POLICY IF EXISTS "admin_all_profiles" ON public.profiles;

CREATE POLICY "profiles_org_read" ON public.profiles
  FOR SELECT TO authenticated
  USING (
    id <> auth.uid()
    AND organization_id = public.auth_org_id()
    AND public.is_teacher_or_admin()
  );

CREATE POLICY "admin_all_profiles" ON public.profiles
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Replace the unsafe admin policies created by migration 008 on every other
-- protected table. Admin authorization remains server-side and RLS stays on.
DO $$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'organizations', 'licenses', 'teachers', 'parents', 'students',
    'student_parents', 'courses', 'groups', 'enrollments', 'subscriptions',
    'payments', 'sessions', 'attendance', 'devices', 'sync_events',
    'audit_logs'
  ] LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I',
      'admin_all_' || table_name, table_name);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR ALL TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin())',
      'admin_all_' || table_name, table_name);
  END LOOP;
END;
$$;

-- Helper functions expose only the caller's own boolean/role/org context.
REVOKE ALL ON FUNCTION public.auth_role() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.auth_org_id() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.is_teacher_or_admin() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.is_parent() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.auth_role() TO authenticated;
GRANT EXECUTE ON FUNCTION public.auth_org_id() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_teacher_or_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_parent() TO authenticated;
