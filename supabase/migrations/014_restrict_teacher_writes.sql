-- =============================================================================
-- Migration 014: Restrict Teacher Writes
-- =============================================================================
-- Fixes Phase 11 requirement: "teachers table restricts UPDATE to only the 
-- Admin role, preventing Teachers from manipulating their own is_active state"

BEGIN;

DROP POLICY IF EXISTS "teachers_org_write" ON teachers;

-- Admins can insert, update, and delete teachers in their organization
CREATE POLICY "teachers_admin_write" ON teachers
FOR ALL USING (
  organization_id = auth_org_id()
  AND auth_role() = 'admin'
);

COMMIT;
