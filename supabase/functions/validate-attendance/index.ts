// Edge Function: validate-attendance
// Validates a QR token and records attendance for a parent's linked child.
//
// Called by the Android app when a parent scans the attendance QR code.
// Server-side enforcement of all attendance business rules.
//
// Request:  POST /functions/v1/validate-attendance
//           Authorization: Bearer <parent_jwt>
//           Body: { qr_token: string, student_id: string }
//
// Response (success): { success: true, student_name: string, recorded_at: string }
// Response (error):   { success: false, error: string, code: string }

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { verify } from "https://deno.land/x/djwt@v3.0.2/mod.ts";

const QR_SECRET = Deno.env.get("QR_SECRET")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

async function getVerifyKey(): Promise<CryptoKey> {
  const encoder = new TextEncoder();
  const keyData = encoder.encode(QR_SECRET);
  return await crypto.subtle.importKey(
    "raw",
    keyData,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"]
  );
}

function errorResponse(error: string, code: string, status = 400) {
  return new Response(
    JSON.stringify({ success: false, error, code }),
    { status, headers: { "Content-Type": "application/json" } }
  );
}

serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  // 1. Authenticate the parent
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  const body = await req.json() as { qr_token: string; student_id: string };
  const { qr_token, student_id } = body;

  if (!qr_token || !student_id) {
    return errorResponse("qr_token and student_id are required", "invalid_request");
  }

  // 2. Verify QR token signature + expiry
  let tokenPayload: Record<string, unknown>;
  try {
    const key = await getVerifyKey();
    tokenPayload = await verify(qr_token, key) as Record<string, unknown>;
  } catch {
    return errorResponse(
      "QR code has expired or is invalid. Please scan the current code.",
      "qr_expired"
    );
  }

  const sessionId = tokenPayload.session_id as string;
  const organizationId = tokenPayload.organization_id as string;

  // Use service role for the actual write (bypasses RLS for the insert)
  // but we still verify ownership manually below
  const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

  // 3. Identity Binding Rule: A QR payload must never be treated as sufficient proof
  // of student identity. The authenticated account must be authorized to act on behalf
  // of the student represented by the QR (e.g. Parent of Ahmed).
  const { data: parentRecord } = await adminClient
    .from("parents")
    .select("id")
    .eq("profile_id", user.id)
    .maybeSingle();

  let isAuthorizedParent = false;
  
  if (parentRecord) {
    const { data: linkRecord } = await adminClient
      .from("student_parents")
      .select("student_id")
      .eq("parent_id", parentRecord.id)
      .eq("student_id", student_id)
      .maybeSingle();
      
    if (linkRecord) {
      isAuthorizedParent = true;
    }
  }

  // Also allow the Teacher of the session to act on behalf of the student
  const isAuthorizedTeacher = tokenPayload.teacher_id === user.id;

  if (!isAuthorizedParent && !isAuthorizedTeacher) {
    return errorResponse(
      "You are not authorized to act on behalf of this student.",
      "not_authorized",
      403
    );
  }

  // 4. Verify student is enrolled in this session's group
  const sessionPayload = tokenPayload as {
    session_id: string;
    group_id: string;
    course_id: string;
    organization_id: string;
  };

  const { data: enrollment } = await adminClient
    .from("enrollments")
    .select("id")
    .eq("student_id", student_id)
    .eq("group_id", sessionPayload.group_id)
    .eq("status", "active")
    .single();

  if (!enrollment) {
    return errorResponse(
      "Student is not enrolled in this course",
      "not_enrolled",
      403
    );
  }

  // 5. Verify session is still active
  const { data: session } = await adminClient
    .from("sessions")
    .select("id, status, session_date")
    .eq("id", sessionId)
    .single();

  if (!session || session.status !== "active") {
    return errorResponse(
      "Attendance session is no longer active",
      "session_inactive"
    );
  }

  // 6. Get student name for response
  const { data: student } = await adminClient
    .from("students")
    .select("full_name")
    .eq("id", student_id)
    .single();

  // 7. Insert attendance (ON CONFLICT DO NOTHING for idempotency)
  const clientEventId = crypto.randomUUID();
  const recordedDate = new Date();
  const recordedAt = recordedDate.toISOString();
  
  // Format YYYY-MM-DD for attendance_date based on current UTC time 
  // (In a real app, this should ideally be offset by the organization's timezone, 
  // but for simplicity, we use the server's UTC date here, or we can use the date of the session).
  const sessionDateString = session.session_date || recordedAt.split("T")[0];

  const { error: insertError } = await adminClient
    .from("attendance")
    .insert({
      organization_id: organizationId,
      session_id: sessionId,
      student_id: student_id,
      group_id: sessionPayload.group_id,
      teacher_id: tokenPayload.teacher_id as string,
      status: "present",
      attendance_date: sessionDateString,
      recorded_at: recordedAt,
      recorded_by_device: "parent_android",
      client_event_id: clientEventId,
      synced_at: recordedAt,
    });

  if (insertError) {
    if (insertError.code === "23505") {
      // Already attended — The system must clearly return ALREADY_PRESENT_TODAY
      return new Response(
        JSON.stringify({
          success: false,
          error: "Student has already been recorded as present today.",
          code: "ALREADY_PRESENT_TODAY"
        }),
        { status: 409, headers: { "Content-Type": "application/json" } }
      );
    }
    console.error("Attendance insert error:", insertError);
    return errorResponse("Failed to record attendance", "db_error", 500);
  }

  return new Response(
    JSON.stringify({
      success: true,
      student_name: student?.full_name ?? "Student",
      recorded_at: recordedAt,
    }),
    { status: 200, headers: { "Content-Type": "application/json" } }
  );
});
