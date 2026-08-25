// Edge Function: generate-session-token
// Generates a short-lived signed JWT for attendance QR codes.
//
// Called by the Windows app when a teacher starts an attendance session.
// The signing secret (QR_SECRET) lives ONLY in this Edge Function's env.
// Never exposing it to any client.
//
// Request:  POST /functions/v1/generate-session-token
//           Authorization: Bearer <teacher_jwt>
//           Body: { session_id: string }
//
// Response: { token: string, expires_at: string, session_id: string }

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { create, getNumericDate } from "https://deno.land/x/djwt@v3.0.2/mod.ts";

const QR_SECRET = Deno.env.get("QR_SECRET")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const QR_TTL_SECONDS = parseInt(Deno.env.get("QR_TTL_SECONDS") ?? "90");

// Derive a CryptoKey from the QR_SECRET for signing
async function getSigningKey(): Promise<CryptoKey> {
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

serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  // Authenticate the teacher using their JWT
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return new Response("Unauthorized", { status: 401 });
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return new Response("Unauthorized", { status: 401 });
  }

  const body = await req.json() as { session_id: string };
  const { session_id } = body;

  if (!session_id) {
    return new Response(
      JSON.stringify({ error: "session_id is required" }),
      { status: 400, headers: { "Content-Type": "application/json" } }
    );
  }

  // Verify the teacher owns this session (RLS will enforce this on the query)
  const { data: session, error: sessionError } = await supabase
    .from("sessions")
    .select("id, teacher_id, group_id, course_id, organization_id, status")
    .eq("id", session_id)
    .single();

  if (sessionError || !session) {
    return new Response(
      JSON.stringify({ error: "Session not found or access denied" }),
      { status: 404, headers: { "Content-Type": "application/json" } }
    );
  }

  if (session.status !== "active") {
    return new Response(
      JSON.stringify({ error: "Session is not active" }),
      { status: 400, headers: { "Content-Type": "application/json" } }
    );
  }

  // Generate a nonce to make each token unique (prevents screenshot reuse)
  const nonce = crypto.randomUUID();
  const now = Math.floor(Date.now() / 1000);
  const expiresAt = now + QR_TTL_SECONDS;

  const payload = {
    sub: session_id,
    session_id,
    teacher_id: session.teacher_id,
    group_id: session.group_id,
    course_id: session.course_id,
    organization_id: session.organization_id,
    nonce,
    iat: now,
    exp: getNumericDate(QR_TTL_SECONDS),
  };

  const key = await getSigningKey();
  const token = await create({ alg: "HS256", typ: "JWT" }, payload, key);

  return new Response(
    JSON.stringify({
      token,
      expires_at: new Date(expiresAt * 1000).toISOString(),
      session_id,
    }),
    {
      status: 200,
      headers: {
        "Content-Type": "application/json",
        "Cache-Control": "no-store",
      },
    }
  );
});
