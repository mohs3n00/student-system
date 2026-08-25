-- =============================================================================
-- Migration 006: Attendance Date Constraint
-- =============================================================================
-- The business rule dictates a student can only attend once per day, globally.
-- We must enforce this at the database level with a unique constraint on 
-- (student_id, attendance_date).

-- 1. Add the attendance_date column
ALTER TABLE attendance 
ADD COLUMN IF NOT EXISTS attendance_date DATE;

-- 2. Populate the attendance_date column from recorded_at for existing records
UPDATE attendance 
SET attendance_date = DATE(recorded_at AT TIME ZONE 'UTC') 
WHERE attendance_date IS NULL;

-- 3. Make attendance_date NOT NULL
ALTER TABLE attendance 
ALTER COLUMN attendance_date SET NOT NULL;

-- 4. Drop the old constraint which was (student_id, session_id)
-- Note: In 001_initial_schema.sql, the constraint was defined inline as UNIQUE (student_id, session_id)
-- Postgres usually names inline UNIQUE constraints as "tablename_column1_column2_key"
-- Let's drop it if it exists.
ALTER TABLE attendance 
DROP CONSTRAINT IF EXISTS attendance_student_id_session_id_key;

-- 5. Add the new constraint
ALTER TABLE attendance 
ADD CONSTRAINT attendance_student_id_attendance_date_key UNIQUE (student_id, attendance_date);
