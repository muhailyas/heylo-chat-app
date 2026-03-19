-- FIX FOR COMMUNITY MESSAGES
-- Run this in your Supabase SQL Editor to add the missing duration column.

ALTER TABLE public.community_messages 
ADD COLUMN IF NOT EXISTS duration_ms INT;
