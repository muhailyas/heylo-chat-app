-- Create Missing Storage Buckets for Communities, Stories, etc.
-- Run this in your Supabase SQL Editor

-- 1. Create Communities Bucket
INSERT INTO storage.buckets (id, name, public) 
VALUES ('communities', 'communities', true) 
ON CONFLICT (id) DO UPDATE SET public = true;

-- 2. Create Stories Bucket
INSERT INTO storage.buckets (id, name, public) 
VALUES ('stories', 'stories', true) 
ON CONFLICT (id) DO UPDATE SET public = true;

-- 3. Ensure Avatars Bucket exists
INSERT INTO storage.buckets (id, name, public) 
VALUES ('avatars', 'avatars', true) 
ON CONFLICT (id) DO UPDATE SET public = true;

-- 4. Ensure Chat Media Bucket exists
INSERT INTO storage.buckets (id, name, public) 
VALUES ('chat_media', 'chat_media', true) 
ON CONFLICT (id) DO UPDATE SET public = true;

-- 5. Set up Storage Policies (Open access for development)
-- We use a DO block to safely drop and recreate policies
DO $$
BEGIN
    -- Drop existing policies for storage.objects if they exist
    DROP POLICY IF EXISTS "Public Select" ON storage.objects;
    DROP POLICY IF EXISTS "Public Insert" ON storage.objects;
    DROP POLICY IF EXISTS "Public Update" ON storage.objects;
    DROP POLICY IF EXISTS "Public Delete" ON storage.objects;
    
    -- Recreate policies for all buckets (open access)
    CREATE POLICY "Public Select" ON storage.objects FOR SELECT USING (true);
    CREATE POLICY "Public Insert" ON storage.objects FOR INSERT WITH CHECK (true);
    CREATE POLICY "Public Update" ON storage.objects FOR UPDATE USING (true);
    CREATE POLICY "Public Delete" ON storage.objects FOR DELETE USING (true);
END $$;
