-- Migration: Advanced Communities Feature (Isolated from Groups)

-- 1. Extend communities table
ALTER TABLE public.communities ADD COLUMN IF NOT EXISTS is_public BOOLEAN DEFAULT true;
ALTER TABLE public.communities ADD COLUMN IF NOT EXISTS settings JSONB DEFAULT '{}'::jsonb;

-- 2. Community Members (Separate from group_members)
CREATE TABLE IF NOT EXISTS public.community_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    user_id TEXT NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
    role TEXT NOT NULL DEFAULT 'member', -- owner, admin, moderator, member, guest
    joined_at TIMESTAMPTZ DEFAULT now(),
    UNIQUE(community_id, user_id)
);

-- 3. Community Channels (Sub-topics)
CREATE TABLE IF NOT EXISTS public.community_channels (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id UUID NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL DEFAULT 'text', -- text, voice, announcement, files
    is_private BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Community Messages (Isolated from public.messages)
CREATE TABLE IF NOT EXISTS public.community_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    channel_id UUID NOT NULL REFERENCES public.community_channels(id) ON DELETE CASCADE,
    sender_id TEXT NOT NULL REFERENCES public.users(uid),
    content TEXT,
    media_url TEXT,
    type TEXT DEFAULT 'text',
    reply_to_id UUID REFERENCES public.community_messages(id) ON DELETE SET NULL,
    reactions JSONB DEFAULT '{}'::jsonb,
    is_revoked BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 5. Enable RLS
ALTER TABLE public.community_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_messages ENABLE ROW LEVEL SECURITY;

-- 6. RLS Policies for Communities (Select is public if group is public)
CREATE POLICY "Public communities are viewable by everyone" 
ON public.communities FOR SELECT 
USING (is_public = true OR EXISTS (
    SELECT 1 FROM public.community_members 
    WHERE community_id = public.communities.id AND user_id = auth.uid()::text
));

-- 7. RLS Policies for Community Members
CREATE POLICY "Members can see other members" 
ON public.community_members FOR SELECT 
USING (EXISTS (
    SELECT 1 FROM public.community_members AS me 
    WHERE me.community_id = community_members.community_id AND me.user_id = auth.uid()::text
));

-- 8. RLS Policies for Community Channels
CREATE POLICY "Members can view channels" 
ON public.community_channels FOR SELECT 
USING (EXISTS (
    SELECT 1 FROM public.community_members 
    WHERE community_id = public.community_channels.community_id AND user_id = auth.uid()::text
));

-- 9. RLS Policies for Community Messages
CREATE POLICY "Members can view channel messages" 
ON public.community_messages FOR SELECT 
USING (EXISTS (
    SELECT 1 FROM public.community_members 
    JOIN public.community_channels ON community_channels.community_id = community_members.community_id
    WHERE community_channels.id = community_messages.channel_id AND community_members.user_id = auth.uid()::text
));

CREATE POLICY "Members can insert messages" 
ON public.community_messages FOR INSERT 
WITH CHECK (EXISTS (
    SELECT 1 FROM public.community_members 
    JOIN public.community_channels ON community_channels.community_id = community_members.community_id
    WHERE community_channels.id = channel_id AND community_members.user_id = auth.uid()::text
));

-- 10. Default channels for existing communities
INSERT INTO public.community_channels (community_id, name, description, type)
SELECT id, 'General', 'Main discussion channel', 'text' FROM public.communities
ON CONFLICT DO NOTHING;

INSERT INTO public.community_channels (community_id, name, description, type)
SELECT id, 'Announcements', 'Official community updates', 'announcement' FROM public.communities
ON CONFLICT DO NOTHING;
