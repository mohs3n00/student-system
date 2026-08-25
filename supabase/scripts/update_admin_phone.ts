import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "http://127.0.0.1:54321";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

if (!SUPABASE_SERVICE_ROLE_KEY) {
  console.error("Error: SUPABASE_SERVICE_ROLE_KEY environment variable is required.");
  Deno.exit(1);
}

const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: {
    autoRefreshToken: false,
    persistSession: false,
  },
});

async function run() {
  console.log("Fetching admin users...");
  
  // 1. Get the admin profile
  const { data: profiles, error: profileError } = await adminClient
    .from("profiles")
    .select("id, phone")
    .eq("role", "admin");

  if (profileError) {
    console.error("Failed to fetch admin profiles", profileError);
    Deno.exit(1);
  }

  if (!profiles || profiles.length === 0) {
    console.log("No admin profiles found.");
    Deno.exit(0);
  }

  for (const profile of profiles) {
    const adminId = profile.id;
    
    // Generate random 11 digit phone number (e.g. Egyptian format 01X...)
    const randomSuffix = Math.floor(10000000 + Math.random() * 90000000); // 8 digits
    const newPhone = `011${randomSuffix}`;
    const newEmail = `+2${newPhone}@hodori.app`;

    console.log(`Updating admin ${adminId} to use phone: ${newPhone} and email: ${newEmail}`);

    // 2. Update auth.users
    const { error: updateAuthError } = await adminClient.auth.admin.updateUserById(adminId, {
      email: newEmail,
      phone: newPhone // update the actual auth phone field as well just in case
    });

    if (updateAuthError) {
      console.error(`Failed to update auth.users for ${adminId}:`, updateAuthError);
      continue;
    }

    // 3. Update public.profiles
    const { error: updateProfileError } = await adminClient
      .from("profiles")
      .update({ phone: newPhone })
      .eq("id", adminId);

    if (updateProfileError) {
      console.error(`Failed to update profile for ${adminId}:`, updateProfileError);
    } else {
      console.log(`Admin ${adminId} successfully updated to ${newPhone}!`);
    }
  }
}

run();
