-- FORCE RESET: Drop table if exists to ensure schema is correct
DROP TABLE IF EXISTS public.stories CASCADE;

-- Create Stories Table
CREATE TABLE public.stories (
    id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id text NOT NULL REFERENCES public.users(uid) ON DELETE CASCADE,
    media_url text,
    media_type text NOT NULL DEFAULT 'image', -- image, video, text
    caption text,
    background_color text, -- For text stories
    created_at timestamp with time zone DEFAULT now(),
    expires_at timestamp with time zone NOT NULL
);

-- Index for efficient querying of active stories
CREATE INDEX IF NOT EXISTS idx_stories_expires_at ON public.stories(expires_at);

-- Add to Realtime Publication (Safe Block)
DO $$
BEGIN
    -- Check if publication is NOT 'for all tables' before adding
    IF NOT EXISTS (
        SELECT 1 
        FROM pg_publication 
        WHERE pubname = 'supabase_realtime' 
        AND puballtables = true
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.stories;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        -- If it fails (e.g., already added, or strange state), we ignore to let the script finish
        RAISE NOTICE 'Could not add stories to realtime publication (it might already be included or "for all tables"): %', SQLERRM;
END $$;

-- Disable RLS (Development Mode)
ALTER TABLE public.stories DISABLE ROW LEVEL SECURITY;

-- Grant permissions
GRANT ALL ON public.stories TO anon;
GRANT ALL ON public.stories TO authenticated;
GRANT ALL ON public.stories TO service_role;

-- Create Storage Bucket for Stories
INSERT INTO storage.buckets (id, name, public) 
VALUES ('stories', 'stories', true) 
ON CONFLICT (id) DO UPDATE SET public = true;

-- Storage Policies for Stories Bucket
-- We drop existing policies to ensure idempotency when re-running
DROP POLICY IF EXISTS "Public Information" ON storage.objects;
DROP POLICY IF EXISTS "Public Upload" ON storage.objects;
DROP POLICY IF EXISTS "Public Update" ON storage.objects;

CREATE POLICY "Public Information" ON storage.objects FOR SELECT USING (bucket_id = 'stories');
CREATE POLICY "Public Upload" ON storage.objects FOR INSERT WITH CHECK (bucket_id = 'stories');
CREATE POLICY "Public Update" ON storage.objects FOR UPDATE USING (bucket_id = 'stories');
