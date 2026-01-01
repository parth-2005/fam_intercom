# Quick Start Guide - Family Intercom

## Step 1: Install Dependencies

Open a terminal in the project folder and run:

```bash
flutter pub get
```

## Step 2: Configure Firebase

### Option A: Using FlutterFire CLI (Recommended)

1. Install FlutterFire CLI:
```bash
dart pub global activate flutterfire_cli
```

2. Configure Firebase for all platforms:
```bash
flutterfire configure
```

This will:
- Create a Firebase project (or let you select existing one)
- Generate `lib/firebase_options.dart`
- Configure Android and iOS automatically

### Option B: Manual Setup

1. **Create Firebase Project**:
   - Go to https://console.firebase.google.com/
   - Click "Add Project"
   - Follow the setup wizard

2. **Enable Firestore**:
   - In Firebase Console → "Build" → "Firestore Database"
   - Click "Create Database"
   - Start in **Test Mode**

3. **Add Android App** (if targeting Android):
   - Firebase Console → Project Settings → Add app → Android
   - Download `google-services.json`
   - Place in `android/app/`

4. **Add iOS App** (if targeting iOS):
   - Firebase Console → Project Settings → Add app → iOS
   - Download `GoogleService-Info.plist`
   - Place in `ios/Runner/`

5. **Set Firestore Rules**:
   - Firebase Console → Firestore Database → Rules
   - Paste these rules:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if true;
    }
    match /calls/{callId} {
      allow read, write: if true;
      match /ice_candidates/{candidateId} {
        allow read, write: if true;
      }
    }
  }
}
```

## Step 3: Setup Tailscale

1. **Install Tailscale**:
   - Visit https://tailscale.com/download
   - Download for your OS
   - Install and sign up/login

2. **Get Your IP**:
   - Open Tailscale app
   - Find your IP (e.g., `100.64.0.1`)
   - Write it down

3. **Install on All Devices**:
   - Repeat on all family devices
   - All must join the same Tailscale network

## Step 4: Run the App

```bash
# Mobile (Android/iOS)
flutter run

# Windows
flutter run -d windows

# macOS
flutter run -d macos

# Linux
flutter run -d linux
```

## Step 5: First-Time Setup (In App)

1. Launch the app
2. Enter your name (e.g., "Dad")
3. Enter your Tailscale IP
4. Click "Get Started"

## Step 6: Test with Family

1. Have another family member install and setup the app
2. Both should appear in each other's contacts list
3. Tap the call icon to start a call!

## Troubleshooting

### "Firebase initialization error"
- Run `flutterfire configure` command
- Or manually add Firebase config files

### "No contacts appear"
- Check Tailscale is connected (green icon)
- Verify both devices are on same Tailscale network
- Check Firestore rules allow read/write

### "Call won't connect"
- Check internet connection
- Verify Tailscale IPs are correct
- Check STUN servers are accessible (need internet)

### "Permission denied"
- Grant camera/microphone permissions
- Check app settings on your device

## Platform Specific

### Android
- Minimum SDK 21
- Permissions auto-requested on first run

### iOS
- Add to `ios/Runner/Info.plist`:
```xml
<key>NSCameraUsageDescription</key>
<string>Video calls with family</string>
<key>NSMicrophoneUsageDescription</key>
<string>Audio calls with family</string>
```

### Windows/macOS/Linux
- No special setup needed
- Window size: 400x800

## What to Expect

✅ **Setup Screen** → Enter name and Tailscale IP
✅ **Contacts Screen** → See online family members
✅ **Call Screen** → Accept/reject calls, video chat

## Next Steps

After testing:
- Add Firebase Authentication for production
- Enable Firebase App Check for security
- Update Firestore rules to restrict access
- Add push notifications for background calls

---

**Need help?** Check the main README.md for detailed documentation!
