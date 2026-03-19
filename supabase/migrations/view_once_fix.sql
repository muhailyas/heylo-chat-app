-- Create the view once columns again to ensure they exist
ALTER TABLE public.messages 
ADD COLUMN IF NOT EXISTS is_view_once boolean DEFAULT false,
ADD COLUMN IF NOT EXISTS is_opened boolean DEFAULT false;
