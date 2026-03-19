// deno-lint-ignore-file no-explicit-any
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { JWT } from "npm:google-auth-library@9";

// Configuration
const SUPABASE_URL = Deno.env.get('SUPABASE_URL') || '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '';
// You must set this in your .env or Supabase Secrets
const FIREBASE_PROJECT_ID = Deno.env.get('FIREBASE_PROJECT_ID') || 'heylo-chat';
const FIREBASE_SERVICE_ACCOUNT = Deno.env.get('FIREBASE_SERVICE_ACCOUNT'); // JSON string

serve(async (req: Request) => {
    console.log(`[Push] Invoked with method: ${req.method}`);

    if (req.method === 'OPTIONS') {
        return new Response('ok', { headers: { 'Access-Control-Allow-Origin': '*' } })
    }

    try {
        const bodyText = await req.text();
        console.log(`[Push] Body: ${bodyText}`);

        if (!bodyText) {
            return new Response('Empty body', { status: 400 });
        }

        const { record } = JSON.parse(bodyText);

        // Only handle inserts
        if (!record) {
            console.log('[Push] No record found in body');
            return new Response('No record', { status: 400 });
        }

        const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

        // 1. Identify Recipient
        let receiverId = record.receiver_id;
        let title = 'New Message';
        let body = record.is_revoked ? 'Message revoked' : (record.content || 'Sent a message');

        // Handle specific types
        if (record.type === 'image') body = '📷 Photo';
        if (record.type === 'voice') body = '🎤 Voice Message';
        if (record.type === 'video') body = '🎥 Video';
        if (record.type === 'file') body = '📁 File';

        console.log(`[Push] Processing message from ${record.sender_id} to ${receiverId || record.group_id}`);

        // If Group Message, we need to find ALL recipients (exclude sender)
        let recipientIds: string[] = [];

        if (record.group_id) {
            // Fetch group members
            const { data: members, error: groupError } = await supabase
                .from('group_members')
                .select('user_id')
                .eq('group_id', record.group_id);

            if (groupError) console.error('[Push] Group Fetch Error:', groupError);

            if (members) {
                recipientIds = members
                    .map((m: any) => m.user_id)
                    .filter((uid: string) => uid !== record.sender_id);
            }

            // Fetch Group Name for Title
            const { data: group } = await supabase
                .from('groups')
                .select('name')
                .eq('id', record.group_id)
                .single();

            if (group) title = group.name;
        } else if (receiverId) {
            // 1-on-1
            recipientIds = [receiverId];

            // Fetch Sender Name for Title
            const { data: sender } = await supabase
                .from('users')
                .select('name, avatar_url')
                .eq('uid', record.sender_id)
                .single();

            if (sender) {
                title = sender.name;
                // Add avatar to record for usage below
                (record as any).sender_avatar = sender.avatar_url;
            }
        }

        if (recipientIds.length === 0) {
            console.log('[Push] No recipients found');
            return new Response('No recipients', { status: 200 });
        }

        // 2. Fetch FCM Tokens for all recipients
        const { data: devices } = await supabase
            .from('user_devices')
            .select('fcm_token, user_id')
            .in('user_id', recipientIds)
            .not('fcm_token', 'is', null);

        if (!devices || devices.length === 0) {
            console.log('[Push] No devices found with tokens');
            return new Response('No devices found', { status: 200 });
        }

        console.log(`[Push] Found ${devices.length} devices to notify`);

        // 3. Get Access Token for FCM v1
        const serviceAccount = JSON.parse(FIREBASE_SERVICE_ACCOUNT || '{}');
        if (!serviceAccount.private_key) {
            throw new Error('Missing FIREBASE_SERVICE_ACCOUNT');
        }

        const jwtClient = new JWT({
            email: serviceAccount.client_email,
            key: serviceAccount.private_key,
            scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
        });

        const tokens = await jwtClient.authorize();
        const accessToken = tokens.access_token;

        // 4. Send Notifications
        const results = await Promise.all(devices.map(async (device: any) => {
            const message = {
                message: {
                    token: device.fcm_token,
                    notification: {
                        title: title,
                        body: body,
                    },
                    data: {
                        type: "chat",
                        peer_id: record.group_id ? record.group_id : record.sender_id,
                        is_group: record.group_id ? 'true' : 'false',
                        click_action: "FLUTTER_NOTIFICATION_CLICK",
                        sender_avatar: (record as any).sender_avatar || ""
                    },
                    android: {
                        priority: "HIGH",
                        notification: {
                            channel_id: "high_importance_channel",
                            default_sound: true,
                            notification_priority: "PRIORITY_MAX",
                            visibility: "PUBLIC"
                        }
                    },
                    apns: {
                        payload: {
                            aps: {
                                sound: "default"
                            }
                        }
                    }
                }
            };

            const res = await fetch(
                `https://fcm.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/messages:send`,
                {
                    method: 'POST',
                    headers: {
                        'Authorization': `Bearer ${accessToken}`,
                        'Content-Type': 'application/json',
                    },
                    body: JSON.stringify(message),
                }
            );

            const responseText = await res.text();
            console.log(`[Push] FCM Response: ${res.status} ${responseText}`);
            return res.status;
        }));

        return new Response(JSON.stringify({ sent: results.length }), {
            headers: { 'Content-Type': 'application/json' }
        });

    } catch (err: any) {
        console.error('[Push] Error:', err);
        return new Response(JSON.stringify({ error: err.message || 'Unknown error' }), { status: 500 });
    }
})
