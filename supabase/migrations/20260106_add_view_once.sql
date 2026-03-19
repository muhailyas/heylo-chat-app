-- Add "View Once" support columns
ALTER TABLE public.messages 
ADD COLUMN IF NOT EXISTS is_view_once boolean DEFAULT false,
ADD COLUMN IF NOT EXISTS is_opened boolean DEFAULT false;
