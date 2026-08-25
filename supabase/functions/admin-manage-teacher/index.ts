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
  const { action, teacher_id, payload } = body;

  if (!action || !teacher_id) {
    return errorResponse("Missing action or teacher_id", "invalid_request");
  }

  try {
    switch (action) {
      case "disable":
        await adminClient.auth.admin.updateUserById(teacher_id, { ban_duration: "876000h" }); // Ban for 100 years
        await adminClient.from("teachers").update({ is_active: false }).eq("profile_id", teacher_id);
        break;
      case "enable":
        await adminClient.auth.admin.updateUserById(teacher_id, { ban_duration: "none" });
        await adminClient.from("teachers").update({ is_active: true, deleted_at: null }).eq("profile_id", teacher_id);
        break;
      case "delete":
        await adminClient.auth.admin.updateUserById(teacher_id, { ban_duration: "876000h" });
        await adminClient.from("teachers").update({ is_active: false, deleted_at: new Date().toISOString() }).eq("profile_id", teacher_id);
        break;
      case "reset_password":
        if (!payload?.password) {
            return errorResponse("Missing new password in payload", "invalid_request");
        }
        await adminClient.auth.admin.updateUserById(teacher_id, { password: payload.password });
        await adminClient.from("profiles").update({ force_password_change: true }).eq("id", teacher_id);
        break;
      default:
        return errorResponse("Invalid action", "invalid_action");
    }

    return new Response(
      JSON.stringify({ success: true, message: `Action ${action} completed for ${teacher_id}` }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    return errorResponse(`Action failed: ${error}`, "action_failed", 500);
  }
});
