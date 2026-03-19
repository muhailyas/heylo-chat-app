-- Fix user_devices and trigger logic if needed

-- 1. Ensure user_devices RLS allows inserts (or is open)
alter table public.user_devices enable row level security;
drop policy if exists "Enable all access for devices" on public.user_devices;
create policy "Enable all access for devices"
on public.user_devices
for all
using (true)
with check (true);

-- 2. Check if fcm_token is being saved
-- This is just a debug query, run it manually:
-- select * from user_devices;
