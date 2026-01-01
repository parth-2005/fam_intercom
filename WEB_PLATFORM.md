# Web Platform Notes

## Firebase Configuration for Web

The web platform requires Firebase configuration. Run:

```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure for all platforms including web
flutterfire configure
```

This will create `lib/firebase_options.dart` with web configuration.

## Platform Limitations

### Web Platform
- ✅ Works in Chrome, Edge, Firefox, Safari
- ✅ Firebase Firestore for signaling
- ✅ WebRTC for video calls
- ❌ No window_manager (browser controls window)
- ❌ No Tailscale integration (browser limitation)
- ⚠️ May require TURN servers for NAT traversal

### Workaround for Web

For web platform, you'll need to:

1. **Use public IPs** instead of Tailscale IPs
2. **Configure TURN servers** for reliable connectivity:

```dart
// In webrtc_manager.dart, update configuration:
static const Map<String, dynamic> _rtcConfiguration = {
  'iceServers': [
    {
      'urls': 'stun:stun.l.google.com:19302',
    },
    {
      'urls': 'turn:YOUR_TURN_SERVER:3478',
      'username': 'YOUR_USERNAME',
      'credential': 'YOUR_PASSWORD',
    }
  ],
};
```

### Recommended Setup

For best experience:
- **Desktop/Mobile**: Full Tailscale integration
- **Web**: Use as fallback with TURN servers

## Running on Web

```bash
# Chrome
flutter run -d chrome

# Edge
flutter run -d edge

# Firefox  
flutter run -d firefox
```

## Testing

For web testing, both users need:
1. Public internet connection
2. Access to Firebase
3. TURN server access (optional but recommended)

## TURN Server Options

Free/Open Source:
- [CoTURN](https://github.com/coturn/coturn) - Self-hosted
- [Xirsys](https://xirsys.com/) - Free tier available
- [Twilio STUN/TURN](https://www.twilio.com/stun-turn) - Paid

## Web Permissions

Browser will ask for:
- Camera access
- Microphone access

Grant these when prompted.
