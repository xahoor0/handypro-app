// ─────────────────────────────────────────────────────────────────────────────
// HandyPro — Supabase Configuration
//
// Step 1: Go to https://supabase.com and create a FREE account + project
// Step 2: In Supabase dashboard → Settings → API
//         Copy "Project URL" and "anon public" key
// Step 3: Paste below replacing the placeholder strings
// Step 4: In Supabase dashboard → Authentication → Email → disable "Confirm email"
// Step 5: Run the SQL from lib/config/supabase_schema.sql in SQL Editor
// ─────────────────────────────────────────────────────────────────────────────

class SupabaseConfig {
  static const String url = 'https://mdacfzxmnoouvfhkryfj.supabase.co';
  static const String anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1kYWNmenhtbm9vdXZmaGtyeWZqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgxNzQ4NTIsImV4cCI6MjA5Mzc1MDg1Mn0.pbWFR-xHJUI4LOtm73UrCxYucjueLWofBC_K0FRUJAE';

  static bool get isConfigured =>
      url != 'YOUR_SUPABASE_PROJECT_URL' &&
      anonKey != 'YOUR_SUPABASE_ANON_KEY' &&
      url.startsWith('https://');
}
