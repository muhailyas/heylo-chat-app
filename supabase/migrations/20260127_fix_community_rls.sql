-- Comprehensive RLS Fix for Community Tables
-- Run this in your Supabase SQL Editor

-- 1. Communities Table
ALTER TABLE public.communities ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow all on communities" ON public.communities;
CREATE POLICY "Allow all on communities" ON public.communities FOR ALL USING (true) WITH CHECK (true);

-- 2. Community Members Table
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow all on community_members" ON public.community_members;
CREATE POLICY "Allow all on community_members" ON public.community_members FOR ALL USING (true) WITH CHECK (true);

-- 3. Community Channels Table
ALTER TABLE public.community_channels ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow all on community_channels" ON public.community_channels;
CREATE POLICY "Allow all on community_channels" ON public.community_channels FOR ALL USING (true) WITH CHECK (true);

-- 4. Community Messages Table
ALTER TABLE public.community_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow all on community_messages" ON public.community_messages;
CREATE POLICY "Allow all on community_messages" ON public.community_messages FOR ALL USING (true) WITH CHECK (true);

-- GRANT ALL on new tables to roles
GRANT ALL ON public.communities TO anon;
GRANT ALL ON public.communities TO authenticated;
GRANT ALL ON public.communities TO service_role;

GRANT ALL ON public.community_members TO anon;
GRANT ALL ON public.community_members TO authenticated;
GRANT ALL ON public.community_members TO service_role;

GRANT ALL ON public.community_channels TO anon;
GRANT ALL ON public.community_channels TO authenticated;
GRANT ALL ON public.community_channels TO service_role;

GRANT ALL ON public.community_messages TO anon;
GRANT ALL ON public.community_messages TO authenticated;
GRANT ALL ON public.community_messages TO service_role;
