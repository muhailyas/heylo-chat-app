# 🚀 Step-by-Step Push Notification Deployment Guide

Since notifications when the app is **minimized/closed** require a server to "wake up" the device, you must deploy the Supabase Edge Function I prepared.

Follow these exact steps.

---

## 🛑 Prerequisites

1.  **Supabase CLI**: Ensure you have the Supabase CLI installed.
    *   *Mac*: `brew install supabase/tap/supabase`
2.  **Firebase Service Account**:
    *   Go to **Firebase Console** > Project Overview > Project Settings > Service accounts.
    *   Click **Generate new private key**.
    *   A `.json` file will download. This is your authentication key.

---

## 1. Login to Supabase CLI

Open your terminal in the project root (`heylo/`) and run:
```bash
supabase login
```
(Follow the browser instructions to log in).

Then link your local project to your remote Supabase project:
```bash
# Find your Reference ID in Supabase Dashboard URL: https://supabase.com/dashboard/project/<REFERENCE_ID>
supabase link --project-ref zbagrsrnklpqyjibypkw
```
*(Enter your DB password if prompted)*.

---

## 2. Set Secrets

The Edge Function needs your Firebase credentials to talk to Google servers.

Replace the values below with your real data and run this command:

```bash
# 1. Open your 'service-account-file.json' and copy the ENTIRE content.
# 2. Run this command (paste the JSON inside single quotes):

supabase secrets set FIREBASE_SERVICE_ACCOUNT='{
  "project_info": {
    "project_number": "227317399698",
    "project_id": "heylo-8f3a3",
    "storage_bucket": "heylo-8f3a3.firebasestorage.app"
  },
  "client": [
    {
      "client_info": {
        "mobilesdk_app_id": "1:227317399698:android:b76abae387468face5664b",
        "android_client_info": {
          "package_name": "com.example.heylo"
        }
      },
      "oauth_client": [],
      "api_key": [
        {
          "current_key": "AIzaSyDSh5-XonojJxrvgbcsUxb-eFn1RV7j8p8"
        }
      ],
      "services": {
        "appinvite_service": {
          "other_platform_oauth_client": []
        }
      }
    }
  ],
  "configuration_version": "1"
}'

# 3. Set the Project ID (it is also inside the JSON, usually "project_id" field)
supabase secrets set FIREBASE_PROJECT_ID='heylo-8f3a3'
```

---

## 3. Deploy the Function

Now push the code I wrote in `supabase/functions/push_notification/index.ts` to the cloud:

```bash
supabase functions deploy push_notification
```

**Note the URL** output by this command (e.g., `https://xyz.supabase.co/functions/v1/push_notification`). You will need it in the next step.

---

## 4. Setup the Database Trigger

This tells Supabase: *"Every time a row is added to `messages` table, call my function."*

1.  Go to **Supabase Dashboard** > **SQL Editor**.
2.  Create a **New Query**.
3.  Copy and Paste the code below. **CRITICAL: Replace the URL and KEY!**

```sql
-- 1. Enable HTTP Extension (if not enabled)
create extension if not exists pg_net;

-- 2. Create the Trigger Function
create or replace function public.handle_new_message()
returns trigger as $$
begin
  -- REPLACE WITH YOUR ACTUAL URL AND SERVICE_ROLE_KEY
  perform
    net.http_post(
      url := 'https://zbagrsrnklpqyjibypkw.supabase.co/functions/v1/push_notification',
      headers := '{"Content-Type": "application/json", "Authorization": "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpiYWdyc3Jua2xwcXlqaWJ5cGt3Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc2NTc4MDYyOCwiZXhwIjoyMDgxMzU2NjI4fQ.DpC9wGYWCx4cc8m2NmAZVty2k0RkjkxSVzbBJFi8dVM"}'::jsonb,
      body := jsonb_build_object('record', to_jsonb(NEW))
    );
  
  return new;
end;
$$ language plpgsql security definer;

-- 3. Bind Trigger to Messages Table
drop trigger if exists on_message_created on public.messages;
create trigger on_message_created
  after insert on public.messages
  for each row execute procedure public.handle_new_message();
```

*   **YOUR_REF_ID**: Your project reference ID (e.g., `abcdefghijklm`).
*   **YOUR_SERVICE_ROLE_KEY**: Go to Dashboard > Settings > API > **service_role (secret)**. Copy that long string.

Run the query.

---

## 5. Verify

1.  Kill the app on your phone (swipe up/close).
2.  Send a message from another device or manually insert a row in the `messages` table via Dashboard.
3.  **Result**: Your phone should buzz with a notification!

---

### Troubleshooting

*   **Function Logs**: If it doesn't work, verify the function logs:
    `supabase functions logs --no-verify-jwt`
*   **Permissions**: Ensure `pg_net` extension is enabled in Database > Extensions.
