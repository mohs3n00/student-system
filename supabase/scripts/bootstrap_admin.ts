import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "http://127.0.0.1:54321";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

if (!SUPABASE_SERVICE_ROLE_KEY) {
  console.error("Error: SUPABASE_SERVICE_ROLE_KEY environment variable is required.");
  Deno.exit(1);
}

// Generate a random 11-digit Egyptian-style phone number: 010 + 8 random digits
const randomSuffix = Math.floor(10000000 + Math.random() * 90000000);
const phone = `010${randomSuffix}`;

// Generate a random 12-character secure password
const charset = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*";
let password = "";
for (let i = 0; i < 12; i++) {
  password += charset.charAt(Math.floor(Math.random() * charset.length));
}

const adminClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: {
    autoRefreshToken: false,
    persistSession: false,
  },
});

async function bootstrap() {
  console.log(`Bootstrapping Admin Account...`);
  console.log(`Generated Phone: ${phone}`);
  console.log(`Generated Password: ${password}`);
  
  // Format the internal pseudo-email just like the teacher auth contract
  const email = `+2${phone}@hodori.app`;

  // 1. Create the Auth User
  const { data: newUser, error: createUserError } = await adminClient.auth.admin.createUser({
    email: email,
    password: password,
    email_confirm: true,
    user_metadata: { full_name: "System Admin", role: "admin" }
  });

  if (createUserError || !newUser?.user) {
    console.error("Failed to create auth user:", createUserError?.message);
    Deno.exit(1);
  }

  const userId = newUser.user.id;
  console.log(`Auth user created successfully. ID: ${userId}`);

  try {
    // 2. Update the Profile as Admin (the trigger already created it)
    const { error: profileError } = await adminClient.from("profiles").update({
      role: "admin",
      full_name: "System Admin",
      phone: phone,
      force_password_change: false,
    }).eq("id", userId);

    if (profileError) throw profileError;
    console.log("Profile updated with 'admin' role.");

    // 3. Log the action (Audit Log)
    await adminClient.from("audit_logs").insert({
        actor_id: userId,
        action: "system_bootstrap_admin",
        target_table: "profiles",
        target_id: userId,
        new_value: { role: "admin", phone: phone }
    });

    console.log("==================================================");
    console.log("✅ Admin account provisioned successfully!");
    console.log(`Login Phone: ${phone}`);
    console.log(`Login Password: ${password}`);
    console.log("You can use this phone number in the Staff Login tab.");
    console.log("==================================================");
    
  } catch (error) {
    console.error("Provisioning failed. Attempting rollback...", error);
    await adminClient.auth.admin.deleteUser(userId);
    console.log("Rollback completed.");
    Deno.exit(1);
  }
}

bootstrap();
