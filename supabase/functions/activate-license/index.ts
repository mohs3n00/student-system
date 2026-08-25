// Edge Function: activate-license
// Activates a license key for a teacher and binds it to their account.
//
// Called by the Windows app after a teacher enters their license key.
// Mesarak provisions licenses by calling Supabase admin API or this function.
//
// Request:  POST /functions/v1/activate-license
//           Authorization: Bearer <teacher_jwt>
//           Body: { license_key: string, device_name?: string }
//
// Response (success): { success: true, license: { status, expires_at, plan, max_students } }
// Response (error):   { success: false, error: string, code: string }

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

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

  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  // Authenticate the teacher
  const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
  });
  const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  const body = await req.json() as { license_key: string; device_name?: string };
  const { license_key, device_name } = body;

  if (!license_key?.trim()) {
    return errorResponse("license_key is required", "invalid_request");
  }

  // Find the license
  const { data: license, error: licenseError } = await adminClient
    .from("licenses")
    .select("*")
    .eq("license_key", license_key.trim().toUpperCase())
    .single();

  if (licenseError || !license) {
    return errorResponse(
      "License key not found. Please check the key and try again.",
      "license_not_found",
      404
    );
  }

  // Check if license is already bound to a different teacher
  if (license.teacher_id && license.teacher_id !== user.id) {
    return errorResponse(
      "This license key is already activated by another account.",
      "license_already_used",
      409
    );
  }

  // Check license status
  if (license.status === "revoked") {
    return errorResponse("This license has been revoked.", "license_revoked");
  }
  if (license.status === "suspended") {
    return errorResponse("This license is suspended.", "license_suspended");
  }

  const now = new Date();
  const expiresAt = new Date(license.expires_at);

  if (expiresAt < now && license.status === "expired") {
    return errorResponse(
      "This license has expired. Please renew your subscription.",
      "license_expired"
    );
  }

  // Ensure the teacher has a profile and organization
  const { data: profile } = await adminClient
    .from("profiles")
    .select("id, organization_id")
    .eq("id", user.id)
    .single();

  let organizationId = profile?.organization_id ?? license.organization_id;

  // Create organization if teacher doesn't have one yet
  if (!organizationId) {
    const { data: org } = await adminClient
      .from("organizations")
      .insert({
        name: profile ? "My Organization" : "Organization",
        type: "individual",
      })
      .select()
      .single();
    organizationId = org?.id;

    // Update profile with org
    if (profile && organizationId) {
      await adminClient
        .from("profiles")
        .update({ organization_id: organizationId })
        .eq("id", user.id);
    }
  }

  // Activate the license
  const { error: updateError } = await adminClient
    .from("licenses")
    .update({
      teacher_id: user.id,
      organization_id: organizationId,
      status: expiresAt > now ? "active" : "grace",
      activated_at: license.activated_at ?? now.toISOString(),
      updated_at: now.toISOString(),
    })
    .eq("id", license.id);

  if (updateError) {
    console.error("License activation error:", updateError);
    return errorResponse("Failed to activate license", "db_error", 500);
  }

  // Register device
  if (device_name) {
    await adminClient.from("devices").upsert({
      profile_id: user.id,
      device_name,
      platform: "windows",
      last_seen_at: now.toISOString(),
    });
  }

  return new Response(
    JSON.stringify({
      success: true,
      license: {
        id: license.id,
        status: expiresAt > now ? "active" : "grace",
        plan: license.plan,
        max_students: license.max_students,
        expires_at: license.expires_at,
        organization_id: organizationId,
      },
    }),
    { status: 200, headers: { "Content-Type": "application/json" } }
  );
});
