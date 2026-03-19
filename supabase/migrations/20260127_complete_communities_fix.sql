-- COMPREHENSIVE COMMUNITIES SETUP & FIX
-- This script creates all missing tables and sets up open RLS policies for development.
-- Run this in your Supabase SQL Editor.

--------------------------------------------------------------------------------
-- 1. TABLES SETUP
--------------------------------------------------------------------------------

-- Communities Table
CREATE TABLE IF NOT EXISTS public.communities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    description TEXT,
    avatar_url TEXT,
    banner_url TEXT,
    creator_id TEXT REFERENCES public.users(uid),
    category TEXT DEFAULT 'General',
    member_count INT DEFAULT 1,
    is_verified BOOLEAN DEFAULT false,
    is_public BOOLEAN DEFAULT true,
    settings JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Community Members Table
CREATE TABLE IF NOT EXISTS public.community_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'member', -- owner, admin, moderator, member, guest
    joined_at TIMESTAMPTZ DEFAULT now(),
    UNIQUE(community_id, user_id)
);

-- Community Channels Table
CREATE TABLE IF NOT EXISTS public.community_channels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL DEFAULT 'text', -- text, voice, announcement, files
    is_private BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Community Messages Table
CREATE TABLE IF NOT EXISTS public.community_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    channel_id UUID NOT NULL REFERENCES public.community_channels(id) ON DELETE CASCADE,
    sender_id TEXT NOT NULL REFERENCES public.users(uid),
    content TEXT,
    media_url TEXT,
    type TEXT DEFAULT 'text',
    reply_to_id UUID REFERENCES public.community_messages(id) ON DELETE SET NULL,
    duration_ms INT,
    reactions JSONB DEFAULT '{}'::jsonb,
    is_revoked BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

--------------------------------------------------------------------------------
-- 2. RLS POLICIES (Development Mode: Open Access)
--------------------------------------------------------------------------------

ALTER TABLE public.communities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_messages ENABLE ROW LEVEL SECURITY;

-- Communities
DROP POLICY IF EXISTS "Allow all on communities" ON public.communities;
CREATE POLICY "Allow all on communities" ON public.communities FOR ALL USING (true) WITH CHECK (true);

-- Community Members
DROP POLICY IF EXISTS "Allow all on community_members" ON public.community_members;
CREATE POLICY "Allow all on community_members" ON public.community_members FOR ALL USING (true) WITH CHECK (true);

-- Community Channels
DROP POLICY IF EXISTS "Allow all on community_channels" ON public.community_channels;
CREATE POLICY "Allow all on community_channels" ON public.community_channels FOR ALL USING (true) WITH CHECK (true);

-- Community Messages
DROP POLICY IF EXISTS "Allow all on community_messages" ON public.community_messages;
CREATE POLICY "Allow all on community_messages" ON public.community_messages FOR ALL USING (true) WITH CHECK (true);

--------------------------------------------------------------------------------
-- 3. PERMISSIONS
--------------------------------------------------------------------------------

GRANT ALL ON ALL TABLES IN SCHEMA public TO anon;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;

--------------------------------------------------------------------------------
-- 4. REALTIME SETUP
--------------------------------------------------------------------------------

-- Ensure publication exists
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    CREATE PUBLICATION supabase_realtime;
  END IF;
END $$;

-- Add tables to realtime (Safe check)
DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.community_messages;
EXCEPTION WHEN OTHERS THEN 
    RAISE NOTICE 'Skipping community_messages addition to realtime (already added)';
END $$;

DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.communities;
EXCEPTION WHEN OTHERS THEN 
    RAISE NOTICE 'Skipping communities addition to realtime (already added)';
END $$;
