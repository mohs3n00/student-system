-- =============================================================================
-- Migration 016: Teacher Grade Fees
-- =============================================================================
-- Dedicated grade-level monthly pricing model: Teacher -> Grade -> Monthly Fee
-- Decoupled from individual courses/groups.
-- =============================================================================

CREATE TABLE IF NOT EXISTS teacher_grade_fees (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES organizations(id),
  teacher_id UUID NOT NULL REFERENCES teachers(id) ON DELETE CASCADE,
  grade TEXT NOT NULL,
  monthly_fee NUMERIC(10, 2) NOT NULL DEFAULT 0.0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (teacher_id, grade)
);

-- RLS
ALTER TABLE teacher_grade_fees ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "teachers_manage_own_grade_fees" ON teacher_grade_fees;
CREATE POLICY "teachers_manage_own_grade_fees" ON teacher_grade_fees
  FOR ALL TO authenticated
  USING (teacher_id IN (SELECT id FROM teachers WHERE profile_id = auth.uid()))
  WITH CHECK (teacher_id IN (SELECT id FROM teachers WHERE profile_id = auth.uid()));

DROP POLICY IF EXISTS "admin_read_grade_fees" ON teacher_grade_fees;
CREATE POLICY "admin_read_grade_fees" ON teacher_grade_fees
  FOR SELECT TO authenticated
  USING (public.is_admin());
