import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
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

  const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: { user: caller }, error: authError } = await adminClient.auth.getUser(authHeader.replace("Bearer ", ""));
  if (authError || !caller) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  const { data: callerProfile, error: profileError } = await adminClient
    .from("profiles")
    .select("role")
    .eq("id", caller.id)
    .single();

  if (profileError || callerProfile?.role !== "admin") {
    return errorResponse("Forbidden: Admins only", "forbidden", 403);
  }

  const body = await req.json();
  const { action, license_id, payload } = body;

  if (!action || !license_id) {
    return errorResponse("Missing action or license_id", "invalid_request");
  }

  try {
    switch (action) {
      case "update":
        if (!payload) return errorResponse("Missing payload for update", "invalid_request");
        await adminClient.from("licenses").update(payload).eq("id", license_id);
        break;
      case "revoke":
        await adminClient.from("licenses").update({ status: "revoked" }).eq("id", license_id);
        break;
      case "unbind_device":
        // For unbind_device, we assume license_id is provided, but we also need device_id
        if (!payload?.device_id) return errorResponse("Missing device_id", "invalid_request");
        await adminClient.from("devices").delete().eq("id", payload.device_id);
        break;
      default:
        return errorResponse("Invalid action", "invalid_action");
    }

    return new Response(
      JSON.stringify({ success: true, message: `Action ${action} completed on license/device` }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    return errorResponse(`Action failed: ${error}`, "action_failed", 500);
  }
});
