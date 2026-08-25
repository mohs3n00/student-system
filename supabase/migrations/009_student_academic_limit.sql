-- =============================================================================
-- Migration 009: Student Academic Structure & Active Limit Trigger
-- =============================================================================

-- 1. Add Academic Structure fields to `students` table
ALTER TABLE students ADD COLUMN IF NOT EXISTS stage TEXT;
ALTER TABLE students ADD COLUMN IF NOT EXISTS track TEXT;
ALTER TABLE students ADD COLUMN IF NOT EXISTS academic_year TEXT;

-- 2. Create the Trigger to enforce the active student limit per teacher/organization
CREATE OR REPLACE FUNCTION enforce_active_student_limit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_active_count INTEGER;
  v_max_limit INTEGER;
BEGIN
  -- Only check limits when inserting an active student, or changing status to active
  IF (TG_OP = 'INSERT' AND NEW.status = 'active') OR 
     (TG_OP = 'UPDATE' AND NEW.status = 'active' AND OLD.status != 'active') THEN
    
    -- Get the maximum students limit from the active license of the organization
    SELECT max_students INTO v_max_limit
    FROM licenses
    WHERE organization_id = NEW.organization_id
      AND status = 'active'
    ORDER BY expires_at DESC
    LIMIT 1;

    -- If no active license is found, default to 0 to block creation (or allow a hardcoded fallback if preferred)
    IF v_max_limit IS NULL THEN
      v_max_limit := 0;
    END IF;

    -- Count existing active students (excluding the current one being updated)
    SELECT count(*) INTO v_active_count
    FROM students
    WHERE organization_id = NEW.organization_id
      AND status = 'active'
      AND id != NEW.id;

    -- Enforce the limit
    IF v_active_count >= v_max_limit THEN
      RAISE EXCEPTION 'student_limit_exceeded'
        USING MESSAGE = 'Teacher has reached the maximum allowed active students (' || v_max_limit || ').',
              ERRCODE = 'P0001';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

-- Apply the trigger to `students`
CREATE OR REPLACE TRIGGER trg_enforce_student_limit
  BEFORE INSERT OR UPDATE ON students
  FOR EACH ROW EXECUTE FUNCTION enforce_active_student_limit();

-- =============================================================================
-- 3. Verify Security (Teacher Account creation isolation)
-- =============================================================================
-- Teachers are currently not allowed to INSERT into `teachers` (only Admin).
-- We ensure the RLS policies remain tight by verifying `teachers` RLS.
-- (No explicit changes needed if RLS is already restricted to Admin/Service Role).
