-- =============================================================================
-- Migration 003: Indexes for Performance
-- =============================================================================

-- ── Students ──────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_students_org ON students(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_students_status ON students(organization_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_students_qr_token ON students(qr_token);
CREATE INDEX IF NOT EXISTS idx_students_updated_at ON students(updated_at);

-- ── Parents ───────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_parents_org ON parents(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_parents_phone ON parents(phone);
CREATE INDEX IF NOT EXISTS idx_parents_profile_id ON parents(profile_id) WHERE profile_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_parents_updated_at ON parents(updated_at);

-- ── Student-Parent ────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_student_parents_student ON student_parents(student_id);
CREATE INDEX IF NOT EXISTS idx_student_parents_parent ON student_parents(parent_id);

-- ── Courses ───────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_courses_org ON courses(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_courses_teacher ON courses(teacher_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_courses_updated_at ON courses(updated_at);

-- ── Groups ────────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_groups_org ON groups(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_groups_course ON groups(course_id);
CREATE INDEX IF NOT EXISTS idx_groups_teacher ON groups(teacher_id);
CREATE INDEX IF NOT EXISTS idx_groups_updated_at ON groups(updated_at);

-- ── Enrollments ───────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_enrollments_student ON enrollments(student_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_enrollments_group ON enrollments(group_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_enrollments_org ON enrollments(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_enrollments_updated_at ON enrollments(updated_at);

-- ── Subscriptions ─────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_subscriptions_student ON subscriptions(student_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_subscriptions_org ON subscriptions(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_subscriptions_status ON subscriptions(organization_id, status);
CREATE INDEX IF NOT EXISTS idx_subscriptions_updated_at ON subscriptions(updated_at);

-- ── Payments ──────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_payments_student ON payments(student_id);
CREATE INDEX IF NOT EXISTS idx_payments_subscription ON payments(subscription_id);
CREATE INDEX IF NOT EXISTS idx_payments_org ON payments(organization_id);
CREATE INDEX IF NOT EXISTS idx_payments_updated_at ON payments(updated_at);

-- ── Sessions ──────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_sessions_group ON sessions(group_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_sessions_org ON sessions(organization_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_sessions_date ON sessions(session_date DESC);
CREATE INDEX IF NOT EXISTS idx_sessions_status ON sessions(status);
CREATE INDEX IF NOT EXISTS idx_sessions_updated_at ON sessions(updated_at);

-- ── Attendance ────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_attendance_session ON attendance(session_id);
CREATE INDEX IF NOT EXISTS idx_attendance_student ON attendance(student_id);
CREATE INDEX IF NOT EXISTS idx_attendance_student_date ON attendance(student_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_attendance_group ON attendance(group_id);
CREATE INDEX IF NOT EXISTS idx_attendance_org ON attendance(organization_id);
CREATE INDEX IF NOT EXISTS idx_attendance_client_event ON attendance(client_event_id);
CREATE INDEX IF NOT EXISTS idx_attendance_updated_at ON attendance(updated_at);

-- ── Licenses ──────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_licenses_teacher ON licenses(teacher_id);
CREATE INDEX IF NOT EXISTS idx_licenses_key ON licenses(license_key);
CREATE INDEX IF NOT EXISTS idx_licenses_status ON licenses(status, expires_at);

-- ── Sync events ───────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_sync_events_client_event ON sync_events(client_event_id);

-- ── Audit logs ────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_audit_logs_org ON audit_logs(organization_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_actor ON audit_logs(actor_id, created_at DESC);
