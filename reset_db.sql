-- Reset Database Content
-- WARNING: This will delete all user generated content (Messages, Groups, Stories, Calls).
-- It does NOT delete the user accounts (Auth).

TRUNCATE TABLE "public"."messages" CASCADE;
-- TRUNCATE TABLE "public"."story_views" CASCADE; -- Table does not exist in current schema
TRUNCATE TABLE "public"."stories" CASCADE;
TRUNCATE TABLE "public"."call_records" CASCADE;
TRUNCATE TABLE "public"."group_members" CASCADE;
TRUNCATE TABLE "public"."groups" CASCADE;

-- If you also want to clear all user profiles (forcing them to be re-created on next login):
-- TRUNCATE TABLE "public"."users" CASCADE;
