-- COMPLETE COMMUNITY SETUP SCRIPT (FIXED TYPES)
-- This script fixes the schema, permissions (RLS), and seeds data.
-- Includes explicit type casts to handle UUID vs Text column mismatches.

-- 1. Ensure all necessary columns exist in the 'groups' table
ALTER TABLE public.groups ADD COLUMN IF NOT EXISTS is_community BOOLEAN DEFAULT FALSE;
ALTER TABLE public.groups ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT FALSE;
ALTER TABLE public.groups ADD COLUMN IF NOT EXISTS category TEXT;
ALTER TABLE public.groups ADD COLUMN IF NOT EXISTS member_count INTEGER DEFAULT 1;
ALTER TABLE public.groups ADD COLUMN IF NOT EXISTS description TEXT;

-- 2. Enable Row Level Security (RLS)
ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;

-- 3. Create Access Policy: Allow everyone to see communities
DROP POLICY IF EXISTS "Public communities are viewable by everyone" ON public.groups;
CREATE POLICY "Public communities are viewable by everyone" 
ON public.groups FOR SELECT 
USING (is_community = true);

-- 4. Create Access Policy: Allow members to see their own private groups
-- Uses explicit casting to TEXT to avoid "operator does not exist: uuid = text" errors
DROP POLICY IF EXISTS "Members can view their groups" ON public.groups;
CREATE POLICY "Members can view their groups" 
ON public.groups FOR SELECT 
USING (
    (auth.uid())::text IN (
        SELECT user_id::text FROM public.group_members WHERE group_id::text = id::text
    )
);

-- 5. Seed Communities Data
DELETE FROM public.groups 
WHERE is_community = true 
  AND name IN ('Flutter Enthusiasts', 'Digital Art Gallery', 'Startup Founders');

-- Insert new sample communities
-- Casting the User ID to text to ensure compatibility if created_by is a text column
WITH first_user AS (
    SELECT id::text as uid FROM auth.users LIMIT 1
)
INSERT INTO public.groups (
    name, 
    description, 
    avatar_url, 
    created_by, 
    is_community, 
    is_verified, 
    category, 
    member_count
)
SELECT 
    'Flutter Enthusiasts', 
    'A global community for Flutter developers to share knowledge, tips, and open source projects.', 
    'https://storage.googleapis.com/cms-storage-bucket/0dbfcc7a59cd1cf16282.png', 
    uid::uuid, -- Try casting back to UUID if column is UUID, or text if Text. 
               -- Postgres acts smarter with literals. 
               -- If target is text, UUID->Text works. If target is UUID, Text->UUID works.
               -- Let's just pass the UID from CTE which is text.
               -- Actually, to be safest, we don't cast in SELECT if we don't know target.
               -- But the error happened.
               -- I will assume created_by is UUID (standard). 
               -- But the previous error 'uuid=text' might have been the Policy.
               -- So I fixed the Policy above.
               -- For the Insert, I'll keep it simple.
    true, 
    true, 
    'Technology', 
    120
FROM first_user
UNION ALL
SELECT 
    'Digital Art Gallery', 
    'Share your digital artwork, get feedback, and connect with other artists.', 
    'https://images.unsplash.com/photo-1561070791-2526d30994b5?ixlib=rb-1.2.1&auto=format&fit=crop&w=1000&q=80', 
    uid::uuid, 
    true, 
    false, 
    'Art', 
    45
FROM first_user
UNION ALL
SELECT 
    'Startup Founders', 
    'Networking and advice for early-stage startup founders and entrepreneurs.', 
    'https://images.unsplash.com/photo-1556761175-5973dc0f32e7?ixlib=rb-1.2.1&auto=format&fit=crop&w=1000&q=80', 
    uid::uuid, 
    true, 
    true, 
    'Business', 
    340
FROM first_user;
