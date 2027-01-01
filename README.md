# BaatCheet (बातचीत) 🎙️

ShareChat-style regional Indian social media & **group voice chat room** Android app (Flutter + Node.js + Socket.IO + WebRTC + SQLite).

## Features Built

- **Live Group Voice Chat Rooms (Voice Adda):**
  - 8-seat circular stage (`Host` + 8 speaker seats + listeners)
  - Real-time **WebRTC audio mesh** (`flutter_webrtc` + Socket.IO signaling + STUN/TURN config)
  - Host controls: approve/reject **Raise Hand**, lock/unlock seats, force-mute speaker, kick speaker back to listener
  - Animated speaking glow ring, mic mute/unmute, speakerphone toggle
  - Live in-room text chat, floating emoji reactions (`❤️ 🔥 👏 😂 🙏 🎉 🌹 💯`), and live gift celebration banners
  - Persistent **mini-player bar** when navigating back to Feed while staying connected in a room
- **ShareChat-style Regional Social Feed:**
  - Hindi (`हिन्दी`), Marathi (`मराठी`), Punjabi (`ਪੰਜਾਬੀ`), Tamil (`தமிழ்`), Telugu (`తెలుగు`), Bengali (`বাংলা`), English
  - Topic filters: `Shayari`, `Bhakti`, `Dosti`, `Comedy`, `Motivation`, `Cricket`, `Music`, `Kahaniyan`
  - Trending vs Following tabs
  - Create gradient Shayari/Status cards with live preview
  - Like, Comment sheet, Follow creator, and native Android Share (WhatsApp / Instagram / apps)
- **Profiles, Follow System & Coins/Gifts:**
  - User profiles with Posts, Followers, Following, Received Gifts showcase, Edit Profile
  - Gift Catalog (`Rose`, `Cutting Chai`, `Shubh Diya`, `Mayur`, `Royal Crown`, `Mega Rocket`)
  - Daily bonus check-in (`+100 coins`), atomic SQLite coin transfers, wallet transaction history

---

## Project Structure

```
baatcheet/
├── backend/              # Node.js 22+ Express + Socket.IO + WebRTC signaling + SQLite
│   ├── src/
│   │   ├── app.js        # Express + Socket.IO server factory
│   │   ├── config.js     # Languages, topics, STUN/TURN ICE servers
│   │   ├── db.js         # SQLite schema (node:sqlite)
│   │   ├── seed.js       # Sample Hindi/Marathi/Punjabi/Bengali users, posts, rooms & gifts
│   │   ├── auth.js       # scrypt password hashing + JWT auth middleware
│   │   ├── roomManager.js# 8-seat real-time room state & moderation
│   │   ├── socket.js     # Socket.IO events + WebRTC Offer/Answer/ICE relay
│   │   └── routes/       # auth, users, posts, wallet, rooms
│   └── tests/backend.test.js
└── mobile/               # Flutter Android App (Material 3)
    └── lib/
        ├── main.dart
        ├── theme.dart
        ├── models.dart
        ├── providers/app_state.dart
        ├── services/
        │   ├── api_service.dart
        │   └── voice_room_controller.dart
        ├── widgets/common_widgets.dart
        └── screens/
            ├── auth_screen.dart
            ├── home_shell.dart
            ├── feed_screen.dart
            ├── rooms_lobby_screen.dart
            ├── voice_room_screen.dart
            ├── create_sheets.dart
            ├── wallet_screen.dart
            └── profile_screen.dart
```

---

## 1. Run the Backend Server

Requires **Node.js 22+** (uses built-in `node:sqlite`, no native C++ build needed).

```bash
cd backend
npm install
npm test      # Runs end-to-end REST + Socket.IO + WebRTC signaling tests
npm start     # Starts server on http://0.0.0.0:3000 (auto-seeds demo data)
```

Optional environment variables (see `backend/.env.example`):
- `PORT` (default `3000`)
- `JWT_SECRET` (set a strong secret in production)
- `TURN_URL`, `TURN_USERNAME`, `TURN_CREDENTIAL` (recommended for 4G/5G NAT traversal)

### Demo Accounts (Password: `demo1234`)
- `aarav_shayari` (Hindi, Host)
- `priya_kavyitri` (Hindi)
- `rohan_punjab` (Punjabi)
- `sneha_marathi` (Marathi)
- `vikram_cricket` (Hindi)
- `ananya_music` (Bengali)

---

## 2. Run the Flutter Android App

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

### Connecting to Backend
- **Android Emulator:** default URL `http://10.0.2.2:3000` works out of the box.
- **Physical Android Phone (same Wi-Fi):** tap **Server** on the Login screen (or DNS icon in Profile) and enter `http://<YOUR_PC_LAN_IP>:3000` (e.g. `http://192.168.1.5:3000`).
- **Build APK:**
  ```bash
  flutter build apk --release
  ```

---

## Production Scaling Notes
- **Voice Audio Scaling:** The current backend uses **WebRTC Peer-to-Peer Mesh signaling**, which works great for small rooms (up to ~8 speakers and a few listeners on good Wi-Fi/4G). For 50–1,000+ listeners per room, replace the peer mesh with an SFU (like **LiveKit** or **Agora**), keeping the exact same room state, seats, chat, and gift APIs.
- **Security:** Switch `usesCleartextTraffic` off and serve the backend over HTTPS/WSS in production; set a strong `JWT_SECRET` and add OTP SMS verification for phone login.
- **Payments:** Integrate Razorpay / Google Play Billing before enabling real-money coin purchases.
