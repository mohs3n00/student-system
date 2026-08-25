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

  const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
  });
  
  // Service client to bypass RLS for admin operations
  const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

  // 1. Authenticate the caller
  const { data: { user: caller }, error: authError } = await supabase.auth.getUser();
  if (authError || !caller) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  // 2. Verify caller is an admin
  const { data: callerProfile, error: profileError } = await adminClient
    .from("profiles")
    .select("role, organization_id")
    .eq("id", caller.id)
    .single();

  if (profileError || callerProfile.role !== "admin") {
    return errorResponse("Forbidden: Admins only", "forbidden", 403);
  }

  const body = await req.json();
  const { phone, password, name, specialty } = body;

  if (!phone || !password || !name) {
    return errorResponse("Missing required fields (phone, password, name)", "invalid_request");
  }

  // Enforce phone login contract by generating internal email
  let internalEmail = phone.includes("@") ? phone : `${phone}@hodori.app`;
  if (phone.startsWith("0")) {
    internalEmail = `+2${phone}@hodori.app`;
  }

  // 3. Create the auth user
  const { data: newUser, error: createUserError } = await adminClient.auth.admin.createUser({
    email: internalEmail,
    password,
    email_confirm: true,
  });

  if (createUserError || !newUser.user) {
    return errorResponse(createUserError?.message || "Failed to create user", "user_creation_failed");
  }

  const teacherId = newUser.user.id;

  // 4. Update Profile with Admin's Organization
  const orgId = callerProfile.organization_id;

  const { error: updateProfileError } = await adminClient
    .from("profiles")
    .update({
      full_name: name,
      phone: phone,
      role: "teacher",
      organization_id: orgId
    })
    .eq("id", teacherId);

  if (updateProfileError) {
    // Rollback user creation
    await adminClient.auth.admin.deleteUser(teacherId);
    return errorResponse("Failed to update profile", "profile_update_failed");
  }

  // 5. Create License (valid for 1 year)
  const expiresAt = new Date();
  expiresAt.setFullYear(expiresAt.getFullYear() + 1);
  const licenseKey = `LIC-${crypto.randomUUID().toUpperCase().split('-')[0]}-${Date.now().toString(36).toUpperCase()}`;

  const { error: licenseError } = await adminClient
    .from("licenses")
    .insert({
      license_key: licenseKey,
      teacher_id: teacherId,
      organization_id: orgId,
      plan: "annual_mesarak_gift",
      status: "active",
      expires_at: expiresAt.toISOString(),
      max_students: 500
    });

  if (licenseError) {
    return errorResponse("Failed to create license", "license_creation_failed");
  }

  // 6. Create Teacher specific entry
  const { error: teacherEntryError } = await adminClient
    .from("teachers")
    .insert({
      profile_id: teacherId,
      organization_id: orgId,
      display_name: name,
      specialty: specialty || null,
      is_active: true
    });

  if (teacherEntryError) {
    return errorResponse("Failed to create teacher entry", "teacher_entry_failed");
  }

  return new Response(
    JSON.stringify({
      success: true,
      teacher: {
        id: teacherId,
        email: internalEmail,
        name,
        organization_id: orgId
      },
    }),
    { status: 200, headers: { "Content-Type": "application/json" } }
  );
});
