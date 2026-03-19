-- Migration: Complete Communities Bootstrap (Schema + Seed Data)

-- 1. Create the base communities table if it doesn't exist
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

-- 2. Create community members table
CREATE TABLE IF NOT EXISTS public.community_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'member', -- owner, admin, moderator, member, guest
    joined_at TIMESTAMPTZ DEFAULT now(),
    UNIQUE(community_id, user_id)
);

-- 3. Create community channels table
CREATE TABLE IF NOT EXISTS public.community_channels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL DEFAULT 'text', -- text, voice, announcement, files
    is_private BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Enable RLS
ALTER TABLE public.communities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_channels ENABLE ROW LEVEL SECURITY;

-- 4.1. Policies
-- Communities
DROP POLICY IF EXISTS "Public communities are viewable by everyone" ON public.communities;
CREATE POLICY "Public communities are viewable by everyone" ON public.communities 
FOR SELECT USING (is_public = true);

DROP POLICY IF EXISTS "Users can create communities" ON public.communities;
CREATE POLICY "Users can create communities" ON public.communities 
FOR INSERT WITH CHECK (auth.uid()::text = creator_id);

-- Community Members
DROP POLICY IF EXISTS "Users can join communities" ON public.community_members;
CREATE POLICY "Users can join communities" ON public.community_members 
FOR INSERT WITH CHECK (auth.uid()::text = user_id);

DROP POLICY IF EXISTS "Users can leave communities" ON public.community_members;
CREATE POLICY "Users can leave communities" ON public.community_members 
FOR DELETE USING (auth.uid()::text = user_id);

DROP POLICY IF EXISTS "Users can see their own memberships" ON public.community_members;
CREATE POLICY "Users can see their own memberships" ON public.community_members 
FOR SELECT USING (auth.uid()::text = user_id);

-- Channels
DROP POLICY IF EXISTS "Public channels are viewable" ON public.community_channels;
CREATE POLICY "Public channels are viewable" ON public.community_channels 
FOR SELECT USING (true); 

-- 5. Seed High-Quality Preview Data
INSERT INTO public.communities (name, description, category, banner_url, is_verified, member_count)
VALUES 
(
    'Creative Designers', 
    'A premium space for UI/UX designers, illustrators, and artists to share their craft and get high-quality feedback.', 
    'Lifestyle', 
    'https://images.unsplash.com/photo-1558655146-d09347e92766?auto=format&fit=crop&q=80&w=1000', 
    true, 
    1240
),
(
    'Street Photography', 
    'Exploring the beauty of everyday life through the lens. Share your best shots from around the globe.', 
    'Entertainment', 
    'https://images.unsplash.com/photo-1542038784456-1ea8e935640e?auto=format&fit=crop&q=80&w=1000', 
    true, 
    8920
),
(
    'Startup Founders', 
    'The ultimate network for early-stage entrepreneurs. Discuss fundraising, product-market fit, and scaling.', 
    'Business', 
    'https://images.unsplash.com/photo-1556761175-5973dc0f32e7?auto=format&fit=crop&q=80&w=1000', 
    false, 
    450
),
(
    'Cyber Security', 
    'Deep dives into ethical hacking, infrastructure security, and the latest digital privacy trends.', 
    'Tech', 
    'https://images.unsplash.com/photo-1550751827-4bd374c3f58b?auto=format&fit=crop&q=80&w=1000', 
    true, 
    3450
);

-- 6. Ensure default channels exist for all communities
INSERT INTO public.community_channels (community_id, name, description, type)
SELECT id, 'General Chat', 'The main hangout for everyone.', 'text' 
FROM public.communities
ON CONFLICT DO NOTHING;

INSERT INTO public.community_channels (community_id, name, description, type)
SELECT id, 'Showcase', 'Share your latest work or findings.', 'files' 
FROM public.communities
ON CONFLICT DO NOTHING;
