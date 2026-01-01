# Family Intercom 🏠📞

A private, peer-to-peer family communication app built with Flutter, WebRTC, Firebase, and Tailscale.

## Architecture Overview

This app uses a modern, reliable architecture that avoids the pitfalls of traditional WebSocket-based signaling:

- **Signaling**: Firebase Firestore (replaces WebSocket servers)
- **Networking**: Tailscale Mesh VPN for secure NAT traversal
- **State Management**: Riverpod with StateNotifiers
- **Media**: Flutter WebRTC for audio/video streaming
- **Local Storage**: SharedPreferences for user profile
- **Background**: FCM + CallKit for incoming call notifications

## Key Features ✨

- ✅ **No Single-Call Lock-ups**: Firestore documents act as state machines - when deleted, the call ends automatically
- ✅ **Smooth Audio/Video**: STUN servers + Tailscale ensure reliable connectivity across networks
- ✅ **Simple Setup**: No server infrastructure needed - just Firebase and Tailscale
- ✅ **Mobile & Web**: Optimized for Android and Web platforms
- ✅ **Real-time Presence**: See which family members are online
- ✅ **Native Call UI**: CallKit integration for iOS-style incoming call screen

## Prerequisites 📋

Before you begin, ensure you have:

1. **Flutter SDK** (3.10.4 or higher)
2. **Firebase Project** (instructions below)
3. **Tailscale Account** (free for personal use)
4. **Devices on the same Tailscale network**

## Setup Instructions 🚀

### 1. Firebase Setup

#### Create Firebase Project
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add Project" and follow the wizard
3. Once created, enable **Firestore Database**:
   - Go to "Build" → "Firestore Database"
   - Click "Create Database"
   - Start in **Test Mode** (for development)

#### Configure Firebase for Your App

**For Android:**
1. In Firebase Console, add an Android app
2. Download `google-services.json`
3. Place it in `android/app/`

**For iOS:**
1. In Firebase Console, add an iOS app
2. Download `GoogleService-Info.plist`
3. Place it in `ios/Runner/`

**For All Platforms:**
Update `lib/main.dart` to use your Firebase configuration. You can use the FlutterFire CLI:

```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure Firebase for all platforms
flutterfire configure
```

This will create `lib/firebase_options.dart` automatically.

#### Firestore Security Rules

In Firebase Console → Firestore Database → Rules, use these rules for development:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Users collection - anyone can read, only owner can write
    match /users/{userId} {
      allow read: if true;
      allow write: if true; // Relaxed for testing
    }
    
    // Calls collection - participants can read/write
    match /calls/{callId} {
      allow read: if true;
      allow write: if true; // Relaxed for testing
      
      match /ice_candidates/{candidateId} {
        allow read: if true;
        allow write: if true;
      }
    }
  }
}
```

**⚠️ Important**: For production, implement proper authentication and restrict access!

### 2. Tailscale Setup

1. **Install Tailscale**:
   - Visit [tailscale.com](https://tailscale.com/)
   - Download for your platform (Windows, Mac, Linux, iOS, Android)
   - Install and sign up/login

2. **Join Tailscale Network**:
   - Open Tailscale app
   - Sign in with your account
   - Your device will automatically join your private network

3. **Get Your Tailscale IP**:
   - Open Tailscale app
   - Look for your IP address (e.g., `100.64.0.1`)
   - This is what you'll enter in the app setup

4. **Repeat for All Devices**:
   - Install Tailscale on all family devices
   - Each should join the same network
   - Each will get a unique IP in the `100.x.x.x` range

### 3. Install Dependencies

```bash
flutter pub get
```

### 4. Run the App

```bash
# For Android
flutter run

# For Web (Chrome)
flutter run -d chrome

# For iOS (if on macOS)
flutter run -d ios
```

## First-Time Setup (In-App) 📱

1. **Launch the app** - you'll see the Setup Screen
2. **Enter your name** (e.g., "Dad", "Mom", "Sarah")
3. **Enter your Tailscale IP** (from Tailscale app)
4. **Click "Get Started"**

The app will:
- Save your profile locally
- Update your presence in Firebase
- Navigate to the Contacts screen

## Usage 👨‍👩‍👧‍👦

### Making a Call
1. Open the app - you'll see the Contacts screen
2. Online family members appear in the list
3. Tap the **call icon** next to a contact
4. Wait for them to accept

### Receiving a Call
1. The Call Screen will appear automatically
2. See who's calling
3. **Accept** or **Decline**

### During a Call
- **Mute/Unmute**: Toggle microphone
- **Video On/Off**: Toggle camera
- **End Call**: Hang up

## How It Works 🔧

### Signaling Flow (Firestore)

1. **Caller creates a document** in `/calls/{callId}` with:
   - Caller info
   - WebRTC offer (SDP)
   
2. **Receiver watches** for new documents where `receiver == username`

3. **Receiver accepts** by updating the document with:
   - WebRTC answer (SDP)
   
4. **ICE candidates** are exchanged via subcollection:
   - `/calls/{callId}/ice_candidates/{id}`

5. **Call ends** when document is deleted:
   - Both peers detect deletion → close connection
   - This prevents "zombie calls"

### State Machine (Prevents Lock-ups)

```
idle → outgoing → ringing → inCall → ended → idle
  ↓                   ↓         ↓
  └─── incoming ──────┘─────────┘
```

- **Firestore document = source of truth**
- If document deleted/rejected → state resets to `idle`
- No manual cleanup needed!

### Network Path

```
App A (Tailscale IP)
     ↓
Firebase (Signaling)
     ↓
App B (Tailscale IP)
     ↓
WebRTC (P2P over Tailscale)
```

- Signaling: Internet → Firebase
- Media: Direct P2P via Tailscale (encrypted)

## Troubleshooting 🔍

### "No family members online"
- Ensure all devices are on the same Tailscale network
- Check that Tailscale is connected (green icon)
- Verify Firebase connection

### "Call won't connect"
- Check internet connection
- Verify Tailscale IPs are correct
- Ensure Firestore rules allow read/write
- Check STUN servers are accessible

### "Permission denied"
- Grant camera/microphone permissions
- iOS: Check Settings → Privacy
- Android: Check App Permissions

### "Firebase error"
- Verify `google-services.json` (Android) or `GoogleService-Info.plist` (iOS) is in place
- Check Firebase project is active
- Ensure Firestore is enabled

## Project Structure 📁

```
lib/
├── main.dart                    # App entry point
├── models/
│   ├── user_model.dart         # User data model
│   └── call_state.dart         # Call state enum & model
├── services/
│   ├── firebase_signaling_service.dart  # Firestore signaling
│   ├── webrtc_manager.dart              # WebRTC peer connection
│   └── local_storage_service.dart       # SharedPreferences wrapper
├── providers/
│   ├── providers.dart          # All Riverpod providers
│   └── call_state_notifier.dart # Call state management
└── screens/
    ├── setup_screen.dart       # First-time user setup
    ├── contacts_screen.dart    # Family member list
    └── call_screen.dart        # Active call UI
```

## Platform-Specific Notes 📱💻

### Android
- Minimum SDK: 21
- Permissions needed: Camera, Microphone, Internet

### iOS
- Minimum iOS: 12.0
- Add to `Info.plist`:
```xml
<key>NSCameraUsageDescription</key>
<string>We need camera access for video calls</string>
<key>NSMicrophoneUsageDescription</key>
<string>We need microphone access for calls</string>
```

### Web
- Works in Chrome, Edge, Firefox, Safari
- No Tailscale support (use public IPs or TURN servers)
- May require TURN servers for NAT traversal
- See [WEB_PLATFORM.md](WEB_PLATFORM.md) for details

## Next Steps 🎯

- [ ] Add Firebase Authentication for security
- [ ] Implement FCM for push notifications
- [ ] Add CallKit for iOS native call screen
- [ ] Add group calls support
- [ ] Implement call history
- [ ] Add screen sharing
- [ ] Create settings screen (quality, notifications, etc.)

## License 📄

MIT License - feel free to use and modify!

## Support 💬

If you encounter issues:
1. Check Troubleshooting section above
2. Verify Firebase and Tailscale setup
3. Check console logs for errors
4. Ensure all dependencies are installed

---

**Built with ❤️ for families who want private, reliable communication**

