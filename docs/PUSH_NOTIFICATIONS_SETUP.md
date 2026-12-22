# Vynk Push Notifications & Background Call Setup Guide

Vynk uses **Firebase Cloud Messaging (FCM)** exclusively for remote background/terminated push wake-ups, paired with the existing **FastAPI + MongoDB + JWT + WebSockets + WebRTC** stack (`₹0` recurring notification infrastructure cost at pre-seed stage).

---

## Architecture Overview

- **Foreground active app:** FastAPI pushes live messages, reactions, date updates, and incoming calls over the authenticated WebSocket (`/ws`). Duplicate FCM banners are suppressed whenever the recipient has an active foreground WebSocket.
- **Backgrounded / Locked / Terminated app:** FastAPI (`PushNotificationService`) checks server-side privacy (`notif_show_preview`), category toggles (`notif_messages`, `notif_matches_likes`, `notif_calls`, `notif_dates`), mutes (`muted_conversations`), and blocks (`blocked_users`), then sends FCM:
  - Messages, matches, likes, compliments, dates, missed calls -> notification + data payload targeted to dedicated Android notification channels (`vynk_messages_v1`, `vynk_social_v1`, `vynk_dates_v1`).
  - Voice & Video incoming calls + caller cancellation -> **high-priority data-only** FCM payload (`vynk_calls_v2`) handled in `vynkFirebaseBackgroundHandler` to show the Android full-screen incoming call alert with **Accept** and **Decline** actions.
- **Media:** WebRTC peer-to-peer still carries audio and video after call acceptance; STUN/TURN configuration remains unchanged.

---

## 1. Create / Select a Firebase Project

1. Open [Firebase Console](https://console.firebase.google.com/) and create or select your Vynk project (the Spark free plan covers unlimited FCM notifications).
2. Enable **Cloud Messaging** (enabled by default in new Firebase projects). Do **not** enable Firebase Auth or Firestore.

## 2. Register the Android Application

1. In Firebase Console, click **Add app -> Android**.
2. Enter the exact Android package name (`applicationId` in `frontend/android/app/build.gradle.kts`):
   ```
   com.example.frontend
   ```
   *(If you later change `applicationId` to `com.vynk.app`, re-download `google-services.json` matching the new ID.)*
3. Download **`google-services.json`** and place it locally at:
   ```
   frontend/android/app/google-services.json
   ```
   > This file is listed in `.gitignore`. Gradle automatically applies the `com.google.gms.google-services` plugin as soon as `google-services.json` is present.

## 3. Configure Backend Firebase Admin Credentials (Server-Side Only)

1. In Firebase Console -> **Project Settings -> Service accounts -> Generate new private key**.
2. **Never commit** this JSON file to Git or embed it in Flutter.
3. Set ONE of the environment variables on your FastAPI server (e.g., Render Dashboard -> `vynk-api` -> **Environment**):
   - **Option A (Recommended for Render):**
     `FIREBASE_SERVICE_ACCOUNT_JSON` = paste the entire single-line JSON contents of the downloaded service-account key.
   - **Option B (Local / VPS file path):**
     `GOOGLE_APPLICATION_CREDENTIALS=/secure/path/to/service-account.json`

See [`backend/.env.example`](../backend/.env.example) for reference.

## 4. Build & Verify Token Registration

1. Build and install on two real Android devices:
   ```bash
   cd frontend
   flutter build apk --release --split-per-abi
   adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
   ```
2. Sign in with Account A on Phone 1 and Account B on Phone 2.
3. Grant Android notification permission when prompted on entering Vynk.
4. Confirm in MongoDB (`device_push_tokens` collection) that each device has an `enabled: true` record with its `user_id`, `device_id`, `platform: "android"`, and `fcm_token`.

## 5. Verification Checklist

- **Background / Terminated Message:** Put Phone B in background or swipe Vynk away from recents -> send a message from Phone A -> confirm notification appears -> tap -> Vynk opens directly to the chat with A and loads authoritative MongoDB messages.
- **Foreground No-Duplicate Check:** Keep A & B open in the same chat -> send message -> confirm realtime delivery without duplicate OS push banners.
- **Lockscreen Privacy & Mute:** Disable `Lockscreen Message Previews` in Settings (`New message from <Name>`) or mute A in chat -> verify server suppresses message preview/push.
- **Incoming Call (Locked / Background / Terminated):** Lock Phone B or close Vynk -> start Voice or Video call from A -> verify Phone B wakes/rings with **Accept / Decline**:
  - **Accept:** opens Vynk, validates `/api/calls/{call_id}`, reconnects WS, and connects WebRTC audio/video.
  - **Decline:** declines call cleanly without keeping Vynk ringing and notifies A.
  - **Caller Cancel:** A hangs up before answer -> B's ringing notification dismisses automatically.
  - **Missed Timeout:** let ring >40s -> transitions to `missed`, sends missed-call notification, and prevents joining if stale notification is tapped later.
- **Logout Cleanup:** Log out Phone B -> verify only that `device_id` row becomes `enabled: false` and stops receiving alerts for that account.

---

## Future Cost Considerations at Scale

Everything in this architecture has **$0 recurring notification service cost** at pre-seed stage. At larger scale, the main non-FCM infrastructure costs to plan for are:
- Dedicated managed **TURN relay bandwidth** if peer-to-peer STUN fails behind strict carrier NATs
- **Object storage + CDN** (e.g., Cloudflare R2 / S3) for profile photos and voice/media assets instead of MongoDB
- **Redis** pub/sub once running multiple Uvicorn workers or horizontally scaled backend instances
