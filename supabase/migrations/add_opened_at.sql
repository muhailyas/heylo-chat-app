ALTER TABLE public.messages 
ADD COLUMN IF NOT EXISTS opened_at timestamp with time zone;
