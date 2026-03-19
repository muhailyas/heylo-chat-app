# How to Debug Notification Issues

Since notifications involve multiple moving parts, we need to verify each step in the chain.

## 1. Verify User Device Calculation
Check if your current device is actually registered in the database.
Open **Supabase Dashboard** > **Table Editor** > .
*   Filter by your .
*   Ensure there is a row with  filled in.
*   **Most Important**: Check . The function typically sends to recently active devices.

## 2. Verify Encryption/Secrets
Did you upload the full JSON for ? 
*   Supabase Secrets are environment variables.
*   Sometimes copy-pasing JSON into CLI limits characters or escapes them wrong.
*   Go to **Supabase Dashboard** > **Settings** > **Edge Functions**.
*   Verify  is set.

## 3. Monitor Edge Function Logs
Since the CLI command for logs changed/failed, the reliable way is via the Dashboard.
1.  Go to **Supabase Dashboard** > **Edge Functions**.
2.  Click on .
3.  Click **Logs** tab.
4.  **Send a test message** from the app (or insert a row in  table manually).
5.  Watch the logs.
    *   **"No record"**: Trigger didn't send data.
    *   **"No recipients"**: Logic couldn't find who to send to.
    *   **"No devices found"**: The recipient exists but has no  in .
    *   **"Missing FIREBASE_SERVICE_ACCOUNT"**: Secret is missing/malformed.
    *   **Error 401/403**: Firebase credentials are wrong (wrong Project ID or key).
    *   **Sent: 1**: Success!
    
## 4. Verify Database Trigger
If the logs are *completely empty* when you send a message, the database trigger is NOT working.
*   Go to **Database** > **Triggers**.
*   Ensure  is enabled.
*   **Debug Trigger**:
    *   Go to **Database** > **Extensions** -> Ensure  is enabled.
    *   If you see 401 Unauthorized in Trigger logs (if accessible), your key might be wrong.
    
## 5. Verify Firebase
*   Go to **Firebase Console** -> **Cloud Messaging**.
*   Try sending a *Test Message* directly to your FCM Token (you can copy it from the  table).
*   If this fails, your App/Phone setup is wrong (permissions, internet, background restriction).
*   If this works, the problem is your Supabase Function.

