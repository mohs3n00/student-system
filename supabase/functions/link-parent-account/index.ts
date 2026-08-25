// Edge Function: link-parent-account
// Links a newly registered parent auth account to their pre-existing parent record.
//
// Called automatically on first parent login when the phone-based auth account
// is created but the parent record already exists (created by the teacher).
//
// Request:  POST /functions/v1/link-parent-account
//           Authorization: Bearer <parent_jwt>
//
// Response: { success: true, children_count: number }

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return new Response(
      JSON.stringify({ success: false, error: "Unauthorized" }),
      { status: 401, headers: { "Content-Type": "application/json" } }
    );
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
  });
  const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return new Response(
      JSON.stringify({ success: false, error: "Unauthorized" }),
      { status: 401, headers: { "Content-Type": "application/json" } }
    );
  }

  let phone = user.phone;
  if (!phone) {
    const { data: profile } = await adminClient
      .from("profiles")
      .select("phone")
      .eq("id", user.id)
      .single();
    phone = profile?.phone;
  }

  if (!phone) {
    return new Response(
      JSON.stringify({ success: false, error: "No phone number on account" }),
      { status: 400, headers: { "Content-Type": "application/json" } }
    );
  }

  // Find matching parent records by phone number
  const { data: parentRecords } = await adminClient
    .from("parents")
    .select("id, organization_id")
    .eq("phone", phone)
    .is("profile_id", null); // Only unlinked records

  if (!parentRecords || parentRecords.length === 0) {
    // No parent records to link — still create profile and succeed
    return new Response(
      JSON.stringify({ success: true, children_count: 0 }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  }

  // Get org from the first parent record
  const organizationId = parentRecords[0].organization_id;

  // Link all matching parent records to this auth user
  await adminClient
    .from("parents")
    .update({ profile_id: user.id })
    .eq("phone", phone)
    .is("profile_id", null);

  // Update the profile with org and role
  await adminClient.from("profiles").update({
    organization_id: organizationId,
    role: "parent",
  }).eq("id", user.id);

  // Count linked children
  const { count } = await adminClient
    .from("student_parents")
    .select("id", { count: "exact", head: true })
    .in("parent_id", parentRecords.map((p) => p.id));

  return new Response(
    JSON.stringify({
      success: true,
      children_count: count ?? 0,
    }),
    { status: 200, headers: { "Content-Type": "application/json" } }
  );
});
