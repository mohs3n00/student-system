-- =============================================================================
-- Migration 004: Triggers (auto-update updated_at)
-- =============================================================================

-- Generic trigger function for updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- Apply to all tables with updated_at
DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'organizations', 'profiles', 'licenses', 'teachers', 'parents',
    'students', 'courses', 'groups', 'enrollments', 'subscriptions',
    'payments', 'sessions', 'attendance'
  ] LOOP
    EXECUTE format(
      'CREATE OR REPLACE TRIGGER trg_%s_updated_at
       BEFORE UPDATE ON %s
       FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()',
      t, t
    );
  END LOOP;
END;
$$;

-- =============================================================================
-- Trigger: Auto-create profile on auth.users signup
-- =============================================================================

CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Create a default profile for every new auth user.
  -- Role and org will be set by the app or Edge Functions.
  INSERT INTO public.profiles (id, full_name, phone, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'New User'),
    NEW.phone,
    COALESCE(NEW.raw_user_meta_data->>'role', 'parent')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- =============================================================================
-- Trigger: Prevent duplicate attendance per student per session
-- =============================================================================

CREATE OR REPLACE FUNCTION check_attendance_duplicate()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM attendance
    WHERE student_id = NEW.student_id
      AND session_id = NEW.session_id
      AND id != NEW.id
  ) THEN
    RAISE EXCEPTION 'attendance_duplicate'
      USING MESSAGE = 'Student already has attendance for this session',
            ERRCODE = '23505';
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_attendance_no_duplicate
  BEFORE INSERT OR UPDATE ON attendance
  FOR EACH ROW EXECUTE FUNCTION check_attendance_duplicate();

-- =============================================================================
-- Trigger: Audit log for important changes
-- =============================================================================

CREATE OR REPLACE FUNCTION audit_log_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_actor_id UUID;
  v_org_id UUID;
BEGIN
  v_actor_id := auth.uid();

  -- Get org from new or old record
  IF TG_OP = 'DELETE' THEN
    v_org_id := (OLD.organization_id)::UUID;
  ELSE
    v_org_id := (NEW.organization_id)::UUID;
  END IF;

  INSERT INTO audit_logs (
    organization_id, actor_id, action, target_table, target_id,
    old_value, new_value
  ) VALUES (
    v_org_id,
    v_actor_id,
    TG_OP,
    TG_TABLE_NAME,
    CASE
      WHEN TG_OP = 'DELETE' THEN (OLD.id)::UUID
      ELSE (NEW.id)::UUID
    END,
    CASE WHEN TG_OP != 'INSERT' THEN row_to_json(OLD) ELSE NULL END,
    CASE WHEN TG_OP != 'DELETE' THEN row_to_json(NEW) ELSE NULL END
  );

  RETURN COALESCE(NEW, OLD);
END;
$$;

-- Apply audit logging to sensitive tables
DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['students', 'payments', 'attendance', 'subscriptions'] LOOP
    EXECUTE format(
      'CREATE OR REPLACE TRIGGER trg_%s_audit
       AFTER INSERT OR UPDATE OR DELETE ON %s
       FOR EACH ROW EXECUTE FUNCTION audit_log_changes()',
      t, t
    );
  END LOOP;
END;
$$;
