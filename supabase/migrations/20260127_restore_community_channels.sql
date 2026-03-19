-- RECOVERY SCRIPT: RESTORE COMMUNITY CHANNELS AND RE-SYNC
-- Run this in your Supabase SQL Editor

-- 1. Re-create the Community Channels table (if missing)
CREATE TABLE IF NOT EXISTS public.community_channels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL DEFAULT 'text', -- text, voice, announcement, files
    is_private BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 2. Enable RLS and set open policies
ALTER TABLE public.community_channels ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow all on community_channels" ON public.community_channels;
CREATE POLICY "Allow all on community_channels" ON public.community_channels FOR ALL USING (true) WITH CHECK (true);
GRANT ALL ON public.community_channels TO anon, authenticated, service_role;

-- 3. RE-SYNC: Generate default "General" and "Announcements" channels for ALL existing communities
-- This ensures no community is left "broken" or empty.
INSERT INTO public.community_channels (community_id, name, type, description)
SELECT id, 'General', 'text', 'Main discussion channel'
FROM public.communities
ON CONFLICT DO NOTHING;

INSERT INTO public.community_channels (community_id, name, type, description)
SELECT id, 'Announcements', 'announcement', 'Official community updates'
FROM public.communities
ON CONFLICT DO NOTHING;

-- 4. FIX JOIN ISSUE: Ensure users can join and members are updated
-- Granting permissions to the membership table again just in case
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow all on community_members" ON public.community_members;
CREATE POLICY "Allow all on community_members" ON public.community_members FOR ALL USING (true) WITH CHECK (true);
GRANT ALL ON public.community_members TO anon, authenticated, service_role;
