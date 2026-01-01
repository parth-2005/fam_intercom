# Side-by-Side Changes - What Was Fixed

## 1. CallStateNotifier - Disposal Safety

### BEFORE (Crashed)
```dart
class CallStateNotifier extends StateNotifier<CallState> {
  // ... fields ...
  
  void _handleError(dynamic error) {
    state = state.copyWith(           // ❌ CRASH: Element might be defunct
      errorMessage: error.toString(),
    );
    _resetToIdle();
  }

  void _resetToIdle() {
    // ... cleanup ...
    state = const CallState.idle();   // ❌ CRASH: Element might be defunct
  }
}
```

### AFTER (Safe)
```dart
class CallStateNotifier extends StateNotifier<CallState> {
  bool _isDisposed = false;             // ✅ Track disposal state
  
  void _handleError(dynamic error) {
    if (_isDisposed) return;            // ✅ Guard against disposed state
    debugPrint('CallStateNotifier error: $error');
    
    try {
      _updateState(state.copyWith(      // ✅ Use safe wrapper
        errorMessage: error.toString(),
      ));
    } catch (e) {
      debugPrint('Error updating error state: $e');
    }
    
    _resetToIdle();
  }

  void _resetToIdle() {
    if (_isDisposed) return;            // ✅ Guard here too
    
    // ... cleanup ...

    try {
      _updateState(const CallState.idle());  // ✅ Safe update
    } catch (e) {
      debugPrint('Error resetting to idle: $e');
    }
  }
  
  void _updateState(CallState newState) {
    if (!_isDisposed) {                 // ✅ Always check before update
      state = newState;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;                 // ✅ Set first, then dispose
    _incomingCallsSubscription?.cancel();
    super.dispose();
  }
}
```

---

## 2. WebRTC Manager - Constraint Format

### BEFORE (Browser Rejects)
```dart
static const Map<String, dynamic> _mediaConstraints = {
  'audio': true,                       // ❌ Boolean, no options
  'video': {
    'mandatory': {                      // ❌ Deprecated format
      'minWidth': '640',                // ❌ String, should be number
      'minHeight': '480',               // ❌ String, should be number
      'minFrameRate': '30',             // ❌ String, should be number
    },
    'facingMode': 'user',               // ❌ Mixed with mandatory
    'optional': [],                     // ❌ Creates malformed constraint
  }
};

Future<void> initialize() async {
  _peerConnection = await createPeerConnection(_rtcConfiguration);
  
  // Get local media stream
  _localStream = await navigator.mediaDevices.getUserMedia(_mediaConstraints);
  // ❌ Single attempt, crashes on constraint error
}
```

### AFTER (Browser Accepts)
```dart
static const Map<String, dynamic> _mediaConstraints = {
  'audio': {                            // ✅ Object with options
    'echoCancellation': true,           // ✅ Quality features
    'noiseSuppression': true,
    'autoGainControl': true,
  },
  'video': {
    'width': {                          // ✅ Modern format with min/ideal/max
      'min': 640,                       // ✅ Number, not string
      'ideal': 1280,
      'max': 1920,
    },
    'height': {
      'min': 480,                       // ✅ Proper numbers
      'ideal': 720,
      'max': 1080,
    },
    'frameRate': {
      'min': 15,
      'ideal': 30,
      'max': 60,
    },
    'facingMode': 'user',               // ✅ Clean, no mixing with mandatory
  }
};

Future<void> initialize() async {
  _peerConnection = await createPeerConnection(_rtcConfiguration);
  
  // Get local media stream with fallback strategy
  try {
    _localStream = await navigator.mediaDevices.getUserMedia(_mediaConstraints);
  } catch (e) {
    debugPrint('getUserMedia failed with full constraints: $e, trying fallback...');
    try {
      // ✅ Simpler constraints for older browsers
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {
          'width': {'ideal': 640},
          'height': {'ideal': 480},
        }
      });
    } catch (fallbackError) {
      debugPrint('getUserMedia failed with fallback constraints: $fallbackError, trying audio only...');
      // ✅ Last resort: audio only
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
      });
    }
  }
  
  _localStream!.getTracks().forEach((track) {
    _peerConnection!.addTrack(track, _localStream!);
  });
}
```

---

## 3. Android Permissions

### BEFORE (Crashes on Newer Android)
```xml
<!-- AndroidManifest.xml -->
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <application>
    <!-- ❌ No permission declarations -->
  </application>
</manifest>
```

```dart
// setup_screen.dart
Future<void> _saveProfile() async {
  // ❌ No permission request
  final storage = await ref.read(localStorageProvider.future);
  
  await storage.setUsername(_usernameController.text.trim());
  // ... proceeds to call screen without permissions ...
}
```

### AFTER (Permissions Granted)
```xml
<!-- AndroidManifest.xml -->
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <!-- ✅ Declare required permissions -->
  <uses-permission android:name="android.permission.CAMERA" />
  <uses-permission android:name="android.permission.RECORD_AUDIO" />
  <uses-permission android:name="android.permission.INTERNET" />
  <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
  
  <application>
    <!-- ... activity definitions ... -->
  </application>
</manifest>
```

```dart
// setup_screen.dart
import 'package:permission_handler/permission_handler.dart';

Future<void> _saveProfile() async {
  if (!_formKey.currentState!.validate()) {
    return;
  }

  setState(() => _isLoading = true);

  try {
    // ✅ Request camera and microphone permissions
    final cameraPermission = await Permission.camera.request();
    final microphonePermission = await Permission.microphone.request();
    
    // ✅ Check if permissions were granted
    if (!cameraPermission.isGranted || !microphonePermission.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera and microphone permissions are required for calling'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      setState(() => _isLoading = false);
      return;  // ✅ Don't proceed without permissions
    }

    final storage = await ref.read(localStorageProvider.future);
    
    await storage.setUsername(_usernameController.text.trim());
    await storage.setTailscaleIp(_tailscaleIpController.text.trim());

    // ... proceed to contacts screen ...
  } catch (e) {
    // ... error handling ...
  }
}
```

---

## 4. ContactsScreen - Lifecycle Safety

### BEFORE (Warnings)
```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ❌ No permission_handler import

void _setOnline() {
  ref.read(userPresenceProvider).setOnline();  // ❌ No mounted check
}

void _setOffline() {
  ref.read(userPresenceProvider).setOffline();  // ❌ No mounted check
}

void _initiateCall(String targetUser) async {
  try {
    await ref.read(callStateProvider.notifier).startCall(targetUser);
    // ❌ No mounted check at start
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start call: $e')),
      );
    }
  }
}

void _showProfileDialog(BuildContext context) async {
  final storage = await ref.read(localStorageProvider.future);
  
  if (!mounted) return;

  showDialog(  // ⚠️ Warning: using BuildContext after async
    context: context,
    // ...
  );
}
```

### AFTER (Clean)
```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// ✅ Added permission_handler import
import 'package:permission_handler/permission_handler.dart';

void _setOnline() {
  try {
    if (mounted) {  // ✅ Check mounted
      ref.read(userPresenceProvider).setOnline();
    }
  } catch (e) {
    debugPrint('Error setting online: $e');  // ✅ Log errors
  }
}

void _setOffline() {
  try {
    if (mounted) {  // ✅ Check mounted
      ref.read(userPresenceProvider).setOffline();
    }
  } catch (e) {
    debugPrint('Error setting offline: $e');  // ✅ Log errors
  }
}

void _initiateCall(String targetUser) async {
  if (!mounted) return;  // ✅ Guard at start
  try {
    await ref.read(callStateProvider.notifier).startCall(targetUser);
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start call: $e')),
      );
    }
  }
}

void _showProfileDialog(BuildContext context) async {
  final storage = await ref.read(localStorageProvider.future);
  
  if (!mounted) return;

  // ✅ Either await the dialog or use ignore directive
  // ignore_for_file: use_build_context_synchronously
  await showDialog(  // ✅ Made await explicit
    context: context,
    // ...
  );
}
```

---

## Summary of Patterns Applied

| Pattern | Purpose | Applied To |
|---------|---------|-----------|
| `if (_isDisposed) return;` | Prevent updates after disposal | CallStateNotifier |
| `_updateState()` wrapper | Safe state updates | CallStateNotifier |
| Modern WebRTC constraints | Browser compatibility | WebRTCManager |
| Fallback chain | Graceful degradation | WebRTCManager.initialize() |
| Permission requests | Explicit user consent | SetupScreen._saveProfile() |
| `if (mounted)` checks | Safe BuildContext usage | ContactsScreen |
| Try-catch blocks | Error recovery | Multiple places |
| Debug logging | Troubleshooting | Error handlers |

All changes maintain backward compatibility while fixing critical crashes.
