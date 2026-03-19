-- Debug Table
create table if not exists public.debug_logs (
    id serial primary key,
    message text,
    created_at timestamptz default now()
);

-- Updated Function with Logging
create or replace function public.handle_new_message()
returns trigger as $$
declare
  response_code int;
begin
  -- Log entry
  insert into public.debug_logs (message) values ('Trigger fired for message: ' || NEW.id);

  -- Call Edge Function (Async)
  perform
    net.http_post(
      url := 'https://zbagrsrnklpqyjibypkw.supabase.co/functions/v1/push_notification',
      headers := '{"Content-Type": "application/json", "Authorization": "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpiYWdyc3Jua2xwcXlqaWJ5cGt3Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc2NTc4MDYyOCwiZXhwIjoyMDgxMzU2NjI4fQ.DpC9wGYWCx4cc8m2NmAZVty2k0RkjkxSVzbBJFi8dVM"}'::jsonb,
      body := jsonb_build_object('record', to_jsonb(NEW))
    );

  insert into public.debug_logs (message) values ('HTTP Request Queued.');
  
  return new;
exception when others then
  insert into public.debug_logs (message) values ('Error: ' || SQLERRM);
  return new;
end;
$$ language plpgsql security definer;
