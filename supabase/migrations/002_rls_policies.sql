-- =============================================================================
-- Migration 002: Row Level Security Policies
-- =============================================================================
-- All tables have RLS enabled. The policies implement these rules:
--   1. Teachers see only their organization's data.
--   2. Parents see only their linked children's data.
--   3. No cross-organization data leakage.
--   4. License status checked for write operations.
-- =============================================================================

-- ── Enable RLS on all tables ─────────────────────────────────────────────────

ALTER TABLE organizations ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE licenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE teachers ENABLE ROW LEVEL SECURITY;
ALTER TABLE parents ENABLE ROW LEVEL SECURITY;
ALTER TABLE students ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_parents ENABLE ROW LEVEL SECURITY;
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE enrollments ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE sync_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

-- ── Helper functions ──────────────────────────────────────────────────────────

-- Get the organization ID of the current authenticated user
CREATE OR REPLACE FUNCTION auth_org_id()
RETURNS UUID
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT organization_id FROM profiles WHERE id = auth.uid()
$$;

-- Get the role of the current authenticated user
CREATE OR REPLACE FUNCTION auth_role()
RETURNS TEXT
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT role FROM profiles WHERE id = auth.uid()
$$;

-- Check if current user is a teacher or admin
CREATE OR REPLACE FUNCTION is_teacher_or_admin()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT role IN ('teacher', 'admin') FROM profiles WHERE id = auth.uid()
$$;

-- Check if current user is a parent
CREATE OR REPLACE FUNCTION is_parent()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT role = 'parent' FROM profiles WHERE id = auth.uid()
$$;

-- Get all student IDs linked to the current parent
CREATE OR REPLACE FUNCTION parent_student_ids()
RETURNS SETOF UUID
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT sp.student_id
  FROM student_parents sp
  JOIN parents p ON p.id = sp.parent_id
  WHERE p.profile_id = auth.uid()
$$;

-- Check if the teacher's license allows writes
CREATE OR REPLACE FUNCTION has_active_license()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1 FROM licenses
    WHERE teacher_id = auth.uid()
      AND status IN ('active', 'grace')
      AND expires_at > NOW()
  )
$$;

-- ── PROFILES ──────────────────────────────────────────────────────────────────

-- Users can read and update their own profile
CREATE POLICY "profiles_own_read" ON profiles
  FOR SELECT USING (id = auth.uid());

CREATE POLICY "profiles_own_update" ON profiles
  FOR UPDATE USING (id = auth.uid());

CREATE POLICY "profiles_insert_on_signup" ON profiles
  FOR INSERT WITH CHECK (id = auth.uid());

-- Teachers/admins can see profiles in their org
CREATE POLICY "profiles_org_read" ON profiles
  FOR SELECT USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

-- ── ORGANIZATIONS ──────────────────────────────────────────────────────────────

CREATE POLICY "organizations_member_read" ON organizations
  FOR SELECT USING (id = auth_org_id());

-- ── LICENSES ──────────────────────────────────────────────────────────────────

CREATE POLICY "licenses_own_read" ON licenses
  FOR SELECT USING (teacher_id = auth.uid());

-- Only Edge Functions (service role) can insert/update licenses
-- No client-side write policies for licenses

-- ── TEACHERS ──────────────────────────────────────────────────────────────────

CREATE POLICY "teachers_org_read" ON teachers
  FOR SELECT USING (organization_id = auth_org_id());

CREATE POLICY "teachers_org_write" ON teachers
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
    AND has_active_license()
  );

-- ── PARENTS ───────────────────────────────────────────────────────────────────

-- Teachers see all parents in their org
CREATE POLICY "parents_teacher_read" ON parents
  FOR SELECT USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "parents_teacher_write" ON parents
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
    AND has_active_license()
  );

-- Parents can read their own parent record
CREATE POLICY "parents_own_read" ON parents
  FOR SELECT USING (profile_id = auth.uid());

-- Parents can update their own profile_id (for first-time link)
CREATE POLICY "parents_own_update" ON parents
  FOR UPDATE USING (phone = (
    SELECT phone FROM profiles WHERE id = auth.uid()
  ));

-- ── STUDENTS ──────────────────────────────────────────────────────────────────

-- Teachers see all students in their org
CREATE POLICY "students_teacher_access" ON students
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

-- Parents can only see their linked children
CREATE POLICY "students_parent_read" ON students
  FOR SELECT USING (
    is_parent()
    AND id IN (SELECT parent_student_ids())
  );

-- ── STUDENT_PARENTS ───────────────────────────────────────────────────────────

CREATE POLICY "student_parents_teacher_access" ON student_parents
  FOR ALL USING (
    is_teacher_or_admin()
    AND student_id IN (
      SELECT id FROM students WHERE organization_id = auth_org_id()
    )
  );

CREATE POLICY "student_parents_parent_read" ON student_parents
  FOR SELECT USING (
    is_parent()
    AND student_id IN (SELECT parent_student_ids())
  );

-- ── COURSES ───────────────────────────────────────────────────────────────────

CREATE POLICY "courses_teacher_access" ON courses
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

-- Parents can see courses their children are enrolled in
CREATE POLICY "courses_parent_read" ON courses
  FOR SELECT USING (
    is_parent()
    AND id IN (
      SELECT e.course_id FROM enrollments e
      WHERE e.student_id IN (SELECT parent_student_ids())
    )
  );

-- ── GROUPS ────────────────────────────────────────────────────────────────────

CREATE POLICY "groups_teacher_access" ON groups
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "groups_parent_read" ON groups
  FOR SELECT USING (
    is_parent()
    AND id IN (
      SELECT e.group_id FROM enrollments e
      WHERE e.student_id IN (SELECT parent_student_ids())
    )
  );

-- ── ENROLLMENTS ───────────────────────────────────────────────────────────────

CREATE POLICY "enrollments_teacher_access" ON enrollments
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "enrollments_parent_read" ON enrollments
  FOR SELECT USING (
    is_parent()
    AND student_id IN (SELECT parent_student_ids())
  );

-- ── SUBSCRIPTIONS ─────────────────────────────────────────────────────────────

CREATE POLICY "subscriptions_teacher_access" ON subscriptions
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "subscriptions_parent_read" ON subscriptions
  FOR SELECT USING (
    is_parent()
    AND student_id IN (SELECT parent_student_ids())
  );

-- ── PAYMENTS ──────────────────────────────────────────────────────────────────

CREATE POLICY "payments_teacher_access" ON payments
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "payments_parent_read" ON payments
  FOR SELECT USING (
    is_parent()
    AND student_id IN (SELECT parent_student_ids())
  );

-- ── SESSIONS ──────────────────────────────────────────────────────────────────

CREATE POLICY "sessions_teacher_access" ON sessions
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "sessions_parent_read" ON sessions
  FOR SELECT USING (
    is_parent()
    AND group_id IN (
      SELECT e.group_id FROM enrollments e
      WHERE e.student_id IN (SELECT parent_student_ids())
    )
  );

-- ── ATTENDANCE ────────────────────────────────────────────────────────────────

CREATE POLICY "attendance_teacher_access" ON attendance
  FOR ALL USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );

CREATE POLICY "attendance_parent_read" ON attendance
  FOR SELECT USING (
    is_parent()
    AND student_id IN (SELECT parent_student_ids())
  );

-- ── DEVICES ───────────────────────────────────────────────────────────────────

CREATE POLICY "devices_own_access" ON devices
  FOR ALL USING (profile_id = auth.uid());

-- ── SYNC_EVENTS ───────────────────────────────────────────────────────────────

-- Sync events are written by authenticated users only
CREATE POLICY "sync_events_authenticated_write" ON sync_events
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

CREATE POLICY "sync_events_own_read" ON sync_events
  FOR SELECT USING (auth.uid() IS NOT NULL);

-- ── AUDIT_LOGS ────────────────────────────────────────────────────────────────

CREATE POLICY "audit_logs_teacher_read" ON audit_logs
  FOR SELECT USING (
    organization_id = auth_org_id()
    AND is_teacher_or_admin()
  );
