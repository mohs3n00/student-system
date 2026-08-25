import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { SignJWT } from "https://deno.land/x/jose@v5.1.0/index.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
// Using ANON_KEY for simplicity in verification offline without leaking service role
const JWT_SECRET = Deno.env.get("LICENSE_JWT_SECRET") || SUPABASE_ANON_KEY;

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
  const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return errorResponse("Unauthorized", "unauthorized", 401);
  }

  const body = await req.json() as { device_id: string };
  const { device_id } = body;

  if (!device_id?.trim()) {
    return errorResponse("device_id is required", "invalid_request");
  }

  // Find the active license for this teacher
  const { data: license, error: licenseError } = await adminClient
    .from("licenses")
    .select("*")
    .eq("teacher_id", user.id)
    .in("status", ["active", "grace"])
    .order("expires_at", { ascending: false })
    .limit(1)
    .single();

  if (licenseError || !license) {
    return errorResponse(
      "No active license found for this account.",
      "license_not_found",
      404
    );
  }

  const now = new Date();
  const expiresAt = new Date(license.expires_at);

  if (expiresAt < now && license.status === "expired") {
    return errorResponse(
      "Your license has expired. Please renew your subscription.",
      "license_expired"
    );
  }

  // Check device limits
  const { data: devices, error: devicesError } = await adminClient
    .from("devices")
    .select("*")
    .eq("profile_id", user.id);

  if (devicesError) {
    return errorResponse("Failed to check device limits", "device_error");
  }

  const existingDevice = devices.find(d => d.device_name === device_id);
  
  if (!existingDevice) {
    const limit = license.device_limit || 1;
    if (devices.length >= limit) {
      return errorResponse(
        "Device limit reached. Please contact administration to revoke an old device.",
        "device_limit_reached",
        403
      );
    }
    
    // Register new device
    await adminClient.from("devices").insert({
      profile_id: user.id,
      device_name: device_id,
      platform: "windows",
      last_seen_at: now.toISOString(),
    });
  } else {
    // Update existing device
    await adminClient.from("devices").update({
      last_seen_at: now.toISOString(),
    }).eq("id", existingDevice.id);
  }

  // Calculate offline grace period (7 days from now)
  const offlineUntil = new Date(now.getTime() + 7 * 24 * 60 * 60 * 1000);
  
  // The actual expiration is the minimum of (License Expiry) and (Offline Grace Period)
  const validUntil = expiresAt < offlineUntil ? expiresAt : offlineUntil;

  // Sign JWT
  const secret = new TextEncoder().encode(JWT_SECRET);
  const token = await new SignJWT({
    teacher_id: user.id,
    device_id: device_id,
    organization_id: license.organization_id,
    plan: license.plan,
    max_students: license.max_students,
    license_expires_at: license.expires_at,
    offline_until: offlineUntil.toISOString(),
  })
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime(validUntil)
    .sign(secret);

  return new Response(
    JSON.stringify({
      success: true,
      entitlement_token: token,
      license: {
        id: license.id,
        status: license.status,
        expires_at: license.expires_at,
      },
    }),
    { status: 200, headers: { "Content-Type": "application/json" } }
  );
});
