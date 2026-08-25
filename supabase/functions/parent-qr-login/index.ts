import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const { phone, qr_code } = await req.json();

    if (!phone || !qr_code) {
      return new Response(JSON.stringify({ error: "Phone and QR code are required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      { auth: { persistSession: false } }
    );

    // 1. Verify the QR code belongs to a student
    const { data: student, error: studentError } = await supabaseAdmin
      .from("students")
      .select("id")
      .or(`id.eq.${qr_code},qr_token.eq.${qr_code}`)
      .single();

    if (studentError || !student) {
      return new Response(JSON.stringify({ error: "Invalid credentials or unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // 2. Verify the student is linked to a parent with this phone number
    const { data: parentLinks, error: parentError } = await supabaseAdmin
      .from("student_parents")
      .select("parent_id, parents!inner(id, profile_id, phone)")
      .eq("student_id", student.id)
      .eq("parents.phone", phone);

    if (parentError || !parentLinks || parentLinks.length === 0) {
      return new Response(JSON.stringify({ error: "Invalid credentials or unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Extract the parent record. We take the first match.
    // Ensure we handle array vs object correctly from the joined syntax.
    const parentRecord = Array.isArray(parentLinks[0].parents) ? parentLinks[0].parents[0] : parentLinks[0].parents;

    // 3. Provision or find the Auth User for this phone number
    const email = `${phone}@mesarak.parent`; // internal email mapping
    let userId = parentRecord.profile_id;
    
    // We will generate a secure pseudo-random password to give to the client
    const tempPassword = crypto.randomUUID();

    if (!userId) {
      // Check if user exists in profiles by phone
      const { data: profile } = await supabaseAdmin.from("profiles").select("id").eq("phone", phone).maybeSingle();
      if (profile?.id) {
        userId = profile.id;
      }
    }

    if (userId) {
      // Update password
      const { error: updateError } = await supabaseAdmin.auth.admin.updateUserById(userId, { password: tempPassword });
      if (updateError) throw updateError;
    } else {
      // Create user
      const { data: newUser, error: createError } = await supabaseAdmin.auth.admin.createUser({
        email: email,
        password: tempPassword,
        email_confirm: true,
      });
      if (createError) throw createError;
      userId = newUser.user.id;
    }

    // 4. Ensure they have a profile as 'parent'
    await supabaseAdmin.from("profiles").upsert({
      id: userId,
      role: "parent",
      phone: phone,
      full_name: "Parent", // Generic name
    }, { onConflict: "id" });

    // 5. Link the parent record to this profile_id if not already linked
    if (parentRecord.profile_id !== userId) {
      await supabaseAdmin
        .from("parents")
        .update({ profile_id: userId })
        .eq("id", parentRecord.id);
    }

    // 6. Now that the password is set, use a non-admin client to sign in and generate a real session.
    const supabaseAnon = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { auth: { persistSession: false } }
    );

    const { data: authData, error: authError } = await supabaseAnon.auth.signInWithPassword({
      email: email,
      password: tempPassword,
    });

    if (authError || !authData.session) {
      throw new Error("Failed to generate session for parent.");
    }

    // Return ONLY the safe session tokens, never the password.
    return new Response(JSON.stringify({ 
      session: {
        access_token: authData.session.access_token,
        refresh_token: authData.session.refresh_token,
        expires_at: authData.session.expires_at,
      } 
    }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
      status: 200,
    });

  } catch (error) {
    console.error("QR Login Error:", error);
    return new Response(JSON.stringify({ error: "Internal Server Error" }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
