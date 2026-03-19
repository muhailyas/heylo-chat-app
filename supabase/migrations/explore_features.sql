-- Migration: Add Explore Features (Communities, Marketplace, Stickers)

-- 1. Public Communities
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
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 2. Marketplace Apps
CREATE TABLE IF NOT EXISTS public.marketplace_apps (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    description TEXT,
    icon_url TEXT,
    category TEXT, -- 'games', 'tools', 'productivity'
    rating DECIMAL(3,2) DEFAULT 4.5,
    developer TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 3. Stickers
CREATE TABLE IF NOT EXISTS public.sticker_packs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    author TEXT,
    thumbnail_url TEXT,
    sticker_urls TEXT[], -- Array of URLs
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Theme Presets
CREATE TABLE IF NOT EXISTS public.theme_presets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    primary_color TEXT, -- Hex
    background_color TEXT, -- Hex
    preview_url TEXT,
    is_premium BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Initial Data for Marketplace
INSERT INTO public.marketplace_apps (name, description, category, icon_url, developer)
VALUES 
('Quick Polls', 'Create and share interactive polls in any chat.', 'tools', 'https://api.dicebear.com/7.x/bottts/svg?seed=poll', 'Heylo Team'),
('Weather Bot', 'Get real-time weather updates directly in your chats.', 'tools', 'https://api.dicebear.com/7.x/bottts/svg?seed=weather', 'Heylo Team'),
('Snake Game', 'The classic arcade game now playable mini-app style.', 'games', 'https://api.dicebear.com/7.x/bottts/svg?seed=snake', 'ArcadeZone');

-- Initial Data for Communities
INSERT INTO public.communities (name, description, category, member_count)
VALUES 
('Flutter Developers', 'A global community for Heylo developers.', 'Tech', 1240),
('Global News', 'Stay updated with the latest happenings around the world.', 'News', 45032),
('Gaming Hub', 'Find tea-mates and discuss the latest games.', 'Gaming', 8920);
