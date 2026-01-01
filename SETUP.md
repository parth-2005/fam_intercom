# Environment Setup Checklist

## Prerequisites Installation

### 1. Flutter SDK ✅

Check if installed:
```bash
flutter --version
```

If not installed:
- Visit: https://docs.flutter.dev/get-started/install
- Download for your OS
- Add to PATH
- Run: `flutter doctor`

Expected version: **3.10.4 or higher**

### 2. Dart SDK ✅

Usually comes with Flutter. Verify:
```bash
dart --version
```

### 3. FlutterFire CLI 🔧

Install globally:
```bash
dart pub global activate flutterfire_cli
```

Add to PATH if needed (usually automatic).

### 4. Firebase Project 🔥

1. Go to: https://console.firebase.google.com/
2. Click "Add Project"
3. Enter project name: `fam-intercom` (or your choice)
4. Enable Google Analytics: **Optional**
5. Wait for project creation

### 5. Firestore Database 💾

In Firebase Console:
1. Navigate to "Build" → "Firestore Database"
2. Click "Create Database"
3. **Select "Start in test mode"** (for development)
4. Choose location (closest to you)
5. Click "Enable"

### 6. Tailscale Account 🌐

1. Visit: https://tailscale.com/
2. Click "Get Started"
3. Sign up with Google/Microsoft/GitHub
4. Verify email

## Project Setup

### Step 1: Install Dependencies

From project root:
```bash
cd e:\projects\intercom\fam_intercom
flutter pub get
```

Expected output:
```
Running "flutter pub get" in fam_intercom...
Resolving dependencies...
+ flutter_riverpod 2.6.1
+ firebase_core 3.8.1
+ cloud_firestore 5.5.1
...
Changed 20 dependencies!
```

### Step 2: Configure Firebase

**Option A: Automatic (Recommended)**
```bash
flutterfire configure
```

Follow prompts:
1. Select/Create project: `fam-intercom`
2. Select platforms: iOS, Android, Web, macOS, Windows
3. Wait for configuration...

This creates:
- `lib/firebase_options.dart`
- `android/app/google-services.json`
- `ios/Runner/GoogleService-Info.plist`

**Option B: Manual**

1. **Android**:
   - Firebase Console → Project Settings → Add app → Android
   - Package name: `com.example.fam_intercom`
   - Download `google-services.json`
   - Place in: `android/app/`

2. **iOS**:
   - Firebase Console → Project Settings → Add app → iOS
   - Bundle ID: `com.example.famIntercom`
   - Download `GoogleService-Info.plist`
   - Place in: `ios/Runner/`

### Step 3: Update Firestore Rules

Firebase Console → Firestore Database → Rules:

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

Click **"Publish"**.

### Step 4: Install Tailscale

**Windows**:
1. Download: https://tailscale.com/download/windows
2. Run installer
3. Sign in with your account
4. Check system tray for Tailscale icon (should be green)

**macOS**:
```bash
brew install tailscale
sudo tailscale up
```

**Linux**:
```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

**iOS/Android**:
- Download from App Store / Play Store
- Sign in with your account

### Step 5: Get Tailscale IP

**All Platforms**:
1. Open Tailscale app/icon
2. Look for "This device"
3. Note the IP address (e.g., `100.64.0.1`)
4. Write it down for app setup

**Command Line** (optional):
```bash
tailscale ip -4
```

## Verify Setup ✅

### Check 1: Flutter
```bash
flutter doctor
```

Expected:
```
[✓] Flutter (Channel stable, 3.10.4)
[✓] Android toolchain
[✓] Chrome
[✓] Visual Studio Code
[!] Connected device (no devices available)
```

### Check 2: Firebase Files

**Android**:
```bash
ls android/app/google-services.json
```

**iOS**:
```bash
ls ios/Runner/GoogleService-Info.plist
```

### Check 3: Dependencies
```bash
flutter pub outdated
```

Should show all packages are up to date.

### Check 4: Tailscale
```bash
tailscale status
```

Expected:
```
100.64.0.1   your-machine-name  you@   windows active; relay "sfo", tx 1234 rx 5678
```

## Common Issues & Fixes

### Issue: "flutter: command not found"
**Fix**: Add Flutter to PATH
```bash
# Windows (PowerShell - Admin)
$env:PATH += ";C:\flutter\bin"

# macOS/Linux
export PATH="$PATH:$HOME/flutter/bin"
```

### Issue: "flutterfire: command not found"
**Fix**: Ensure Dart bin is in PATH
```bash
# Find Dart bin location
dart pub global run flutterfire_cli:flutterfire --version

# Add to PATH (example)
export PATH="$PATH:$HOME/.pub-cache/bin"
```

### Issue: "Firebase initialization error"
**Fix**: 
1. Verify `firebase_options.dart` exists
2. Check `google-services.json` is in `android/app/`
3. Run `flutterfire configure` again

### Issue: "Tailscale not connected"
**Fix**:
1. Open Tailscale app
2. Click "Connect"
3. Verify green status icon

### Issue: "No devices available"
**Fix**:
- For Android: Enable USB debugging
- For iOS: Trust computer
- For desktop: It should work by default

## Run the App 🚀

### Mobile (Android/iOS)

1. Connect device or start emulator
2. Check device:
```bash
flutter devices
```

3. Run:
```bash
flutter run
```

### Desktop (Windows)
```bash
flutter run -d windows
```

### Desktop (macOS)
```bash
flutter run -d macos
```

### Desktop (Linux)
```bash
flutter run -d linux
```

### Web (Chrome)
```bash
flutter run -d chrome
```

## Expected First Run

1. **Setup Screen** appears
2. Enter your name (e.g., "John")
3. Enter Tailscale IP (e.g., "100.64.0.1")
4. Click "Get Started"
5. **Contacts Screen** appears
6. Should say "No family members online" (first run)

## Multi-Device Testing

### Device 1 Setup:
1. Install Tailscale → Get IP: `100.64.0.1`
2. Run app → Setup: Name="Alice", IP="100.64.0.1"
3. See Contacts screen

### Device 2 Setup:
1. Install Tailscale → Get IP: `100.64.0.2`
2. Run app → Setup: Name="Bob", IP="100.64.0.2"
3. See Contacts screen

### Expected Result:
- Alice sees "Bob" in her contacts
- Bob sees "Alice" in his contacts
- Both show green online indicator

### Make a Call:
1. Alice taps call icon next to Bob
2. Bob's app shows incoming call
3. Bob accepts
4. Video call starts!

## Troubleshooting Commands

```bash
# Clean build
flutter clean
flutter pub get

# Check dependencies
flutter pub outdated

# Analyze code
flutter analyze

# Check Firebase
firebase projects:list

# Check Tailscale
tailscale status
tailscale ping 100.64.0.2

# View logs
flutter run --verbose
```

## Environment Variables (Optional)

For CI/CD or scripted setup:

```bash
# .env (not tracked in git)
FIREBASE_PROJECT_ID=fam-intercom
TAILSCALE_AUTH_KEY=tskey-auth-xxx
```

## Development Tips

### Hot Reload
- Save file → Hot reload (r)
- Full restart → (R)
- Quit → (q)

### Debugging
- VS Code: F5 to start debugging
- DevTools: `flutter pub global activate devtools`
- Logs: Watch console output

### Firebase Console
- View Firestore data in real-time
- Check for /users/{username} documents
- Monitor /calls/ during active calls

### Tailscale Admin
- View all devices: https://login.tailscale.com/admin
- See connection graph
- Manage access controls

## Next Steps

After successful setup:

1. ✅ Complete QUICKSTART.md
2. ✅ Read ARCHITECTURE.md
3. ✅ Test call flow
4. ✅ Deploy to family devices

---

**Setup complete! You're ready to build and run the Family Intercom app! 🎉**
