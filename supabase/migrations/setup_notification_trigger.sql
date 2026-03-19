-- 1. Create the Function (Done via CLI usually, strictly we just need the Trigger here)

-- 2. Create Trigger
CREATE OR REPLACE FUNCTION public.handle_new_message()
RETURNS trigger AS $$
BEGIN
  -- Call Edge Function
  -- Note: You need to replace 'YOUR_PROJECT_REF' and 'ANON_KEY' or use a secure internal way if using pg_net.
  -- Simpler way for managed Supabase: Use Database Webhooks from the Dashboard.
  -- But if we use pg_net extension:
  
  PERFORM
    net.http_post(
      url := 'https://YOUR_PROJECT_REF.supabase.co/functions/v1/push_notification',
      headers := '{"Content-Type": "application/json", "Authorization": "Bearer YOUR_SERVICE_ROLE_KEY"}'::jsonb,
      body := jsonb_build_object('record', to_jsonb(NEW))
    );
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 3. Bind Trigger
DROP TRIGGER IF EXISTS on_message_created ON public.messages;
CREATE TRIGGER on_message_created
  AFTER INSERT ON public.messages
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_message();
