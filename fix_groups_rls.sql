-- FIX: Restore Group Functionality by Disabling RLS
-- This restores the database to its previous state before RLS was strictly enforced.
-- Use this if you are using Supabase as a simple database without standard Supabase Auth.

-- 1. Disable RLS for Groups
ALTER TABLE IF EXISTS "public"."groups" DISABLE ROW LEVEL SECURITY;

-- 2. Disable RLS for Group Members
ALTER TABLE IF EXISTS "public"."group_members" DISABLE ROW LEVEL SECURITY;

-- 3. Cleanup existing policies to avoid confusion
DROP POLICY IF EXISTS "Select groups" ON "public"."groups"; 
DROP POLICY IF EXISTS "Insert groups" ON "public"."groups";
DROP POLICY IF EXISTS "Update groups" ON "public"."groups";
DROP POLICY IF EXISTS "Select members" ON "public"."group_members";
DROP POLICY IF EXISTS "Insert members" ON "public"."group_members";
DROP POLICY IF EXISTS "Delete members" ON "public"."group_members";

-- 4. Ensure public access (for anon role used in flutter)
-- Even with RLS disabled, some configurations might require explicit grants.
GRANT ALL ON TABLE "public"."groups" TO anon;
GRANT ALL ON TABLE "public"."groups" TO authenticated;
GRANT ALL ON TABLE "public"."groups" TO service_role;

GRANT ALL ON TABLE "public"."group_members" TO anon;
GRANT ALL ON TABLE "public"."group_members" TO authenticated;
GRANT ALL ON TABLE "public"."group_members" TO service_role;
