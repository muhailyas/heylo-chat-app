# Heylo Notification Setup Guide

You have successfully implemented the client-side notification logic! To make push notifications work, you need to complete the following manual steps on your backend (Supabase).

## 1. Update Database Schema

You need to add an `fcm_token` column to your `user_devices` table so the app can save the device tokens.

Run this SQL command in your Supabase SQL Editor:

```sql
ALTER TABLE public.user_devices 
ADD COLUMN IF NOT EXISTS fcm_token text;
```

## 2. Setup Notification Sending Logic (Supabase Edge Function)

You typically need a Supabase Edge Function (or a Database Webhook) to listen for new messages and send notifications to the recipient.

Here is a roadmap for the Edge Function:

1.  **Create a Function** (e.g. `push-notifications`).
2.  **Listen to Database Changes** (Insert on `messages` table) OR call this function via a trigger.
    *   *Alternative:* You can simply query the database every time a message is inserted using a PostgreSQL Trigger + pg_net or a Supabase Database Webhook calling your function.
3.  **Function Logic (TypeScript)**:

```typescript
// Example Logic for Supabase Edge Function
import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

serve(async (req) => {
  const { record } = await req.json() // The new message record
  
  // 1. Check if message is valid
  if (!record || !record.peer_id) return new Response('No peer', { status: 200 })

  // 2. Init Supabase Admin (to read tokens)
  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  )

  // 3. Get Recipient's FCM Tokens
  // Note: peer_id in message usually points to a Chat Room or User.
  // If 1-on-1 chat, peer_id might be the room ID or the other user's ID. 
  // You need to resolve who should receive the notification.
  
  // Assume 'receiver_id' can be derived or fetched from group_members
  const receiverId = ...; 

  // Fetch active tokens
  const { data: devices } = await supabase
    .from('user_devices')
    .select('fcm_token')
    .eq('user_id', receiverId)
    .not('fcm_token', 'is', null)

  if (!devices || devices.length === 0) {
    return new Response('No devices', { status: 200 })
  }

  // 4. Send to Firebase Cloud Messaging (FCM)
  // Use Firebase Admin SDK or raw HTTP v1 API
  // Payload should look like this to match your Flutter app:
  /*
  {
      "token": device.fcm_token,
      "notification": {
          "title": "New Message",
          "body": record.content
      },
      "data": {
          "type": "chat",
          "peer_id": record.sender_id, // Or chat_id
          "is_group": "false",
           // Add other fields needed for navigation
      }
  }
  */

  return new Response(JSON.stringify({ success: true }), { headers: { 'Content-Type': 'application/json' } })
})
```

## 3. Firebase Configuration

Ensure your Firebase Console has the correct credentials:
*   **Android**: `google-services.json` is correct.
*   **iOS**: You have uploaded your APNs Authentication Key (.p8 file) to Firebase Console > Project Settings > Cloud Messaging > Apple app configuration.

## 4. Testing

1.  Restart the App.
2.  Login.
3.  Check `user_devices` table in Supabase. You should see `fcm_token` populated for your device.
4.  Send a test notification from Firebase Console to that token to verify the device receives it.
