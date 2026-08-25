import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";

const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: {
    autoRefreshToken: false,
    persistSession: false,
  },
});

async function test() {
  console.log("Attempting to create user...");
  const { data, error } = await adminClient.auth.admin.createUser({
    email: "test_admin123@gmail.com",
    password: "Password123!",
    email_confirm: true,
    user_metadata: { full_name: "Test Admin", role: "admin" }
  });

  if (error) {
    console.error("Full error object:");
    console.dir(error, { depth: null });
  } else {
    console.log("Success! User:", data.user.id);
  }
}

test();
