# WebRTC Constraints Fix - Technical Details

## The Problem

### Old Constraint Format (Deprecated - Broke on Web)
```dart
static const Map<String, dynamic> _mediaConstraints = {
  'audio': true,
  'video': {
    'mandatory': {
      'minWidth': '640',
      'minHeight': '480',
      'minFrameRate': '30',
    },
    'facingMode': 'user',
    'optional': [],
  }
};

static const Map<String, dynamic> _offerConstraints = {
  'mandatory': {
    'OfferToReceiveAudio': true,
    'OfferToReceiveVideo': true,
  },
  'optional': [],
};
```

**Issues**:
1. Mixing mandatory/optional format (deprecated in WebRTC 1.0) with modern constraints
2. Video constraints had both 'mandatory' structure AND direct 'facingMode' property
3. Numbers were stored as strings ('640') instead of numbers (640)
4. Web browsers reject malformed constraint combinations
5. Error: "Cannot use both optional/mandatory and specific or advanced constraints"

### New Constraint Format (Modern WebRTC Spec)
```dart
static const Map<String, dynamic> _mediaConstraints = {
  'audio': {
    'echoCancellation': true,
    'noiseSuppression': true,
    'autoGainControl': true,
  },
  'video': {
    'width': {'min': 640, 'ideal': 1280, 'max': 1920},
    'height': {'min': 480, 'ideal': 720, 'max': 1080},
    'frameRate': {'min': 15, 'ideal': 30, 'max': 60},
    'facingMode': 'user',
  }
};

static const Map<String, dynamic> _offerConstraints = {
  'OfferToReceiveAudio': true,
  'OfferToReceiveVideo': true,
};
```

**Improvements**:
1. Uses modern constraint format (W3C WebRTC spec)
2. Clear separation: min/ideal/max for each dimension
3. Numbers are proper integers/floats, not strings
4. Audio constraints include quality improvements (echo cancellation, noise suppression)
5. Compatible with both web browsers and mobile platforms

## Constraint Details

### Audio Constraints
```dart
'audio': {
  'echoCancellation': true,      // Reduces echo during calls
  'noiseSuppression': true,      // Reduces background noise
  'autoGainControl': true,       // Automatically adjusts microphone level
}
```

### Video Constraints
```dart
'video': {
  'width': {
    'min': 640,      // Minimum acceptable width (mobile fallback)
    'ideal': 1280,   // Ideal width for quality
    'max': 1920,     // Maximum acceptable width (desktop capable)
  },
  'height': {
    'min': 480,      // Minimum acceptable height
    'ideal': 720,    // Ideal height for quality (common mobile standard)
    'max': 1080,     // Maximum acceptable height
  },
  'frameRate': {
    'min': 15,       // Minimum fps (mobile fallback)
    'ideal': 30,     // Ideal fps (good balance)
    'max': 60,       // Maximum fps (high quality)
  },
  'facingMode': 'user',  // Front-facing camera (self-view)
}
```

## Fallback Strategy

When `getUserMedia()` fails with full constraints:

### Stage 1: Full Constraints (Try First)
- Best quality with all features
- Most likely to succeed on modern devices

### Stage 2: Simple Video Fallback
```dart
{
  'audio': true,
  'video': {
    'width': {'ideal': 640},
    'height': {'ideal': 480},
  }
}
```
- Simpler constraints for older browsers/devices
- No specific frameRate requirement
- Min/max values removed

### Stage 3: Audio-Only Fallback
```dart
{
  'audio': true,
}
```
- Minimal fallback for devices without camera
- User can still make voice calls
- Graceful degradation

### Stage 4: Failure
- User sees error message
- Call is not initiated
- User can try again

## Why This Matters

### Web Browser Compatibility
- **Chrome 80+**: Requires modern constraints
- **Safari 13+**: Requires modern constraints  
- **Firefox 55+**: Requires modern constraints
- **IE 11**: No WebRTC support

### Mobile Device Support
- **Android 5.0+**: Uses standard WebRTC constraints
- **iOS 11+**: Uses standard WebRTC constraints
- **Older devices**: Fallback to simpler constraints

### Performance
- Ideal framerate (30fps) balances quality with battery life
- Min/max ranges allow negotiation with actual device capabilities
- Resolution fallback accommodates various phone models

## Testing the Fix

### Web (Chrome DevTools)
```javascript
// In console, check getUserMedia request:
navigator.mediaDevices.getUserMedia({
  audio: {echoCancellation: true, noiseSuppression: true, autoGainControl: true},
  video: {
    width: {min: 640, ideal: 1280, max: 1920},
    height: {min: 480, ideal: 720, max: 1080},
    frameRate: {min: 15, ideal: 30, max: 60},
    facingMode: 'user'
  }
})
```

### Android LogCat
```
D/FlutterWebRTCPlugin: getUserMedia() with constraints: {...}
I/flutter: Local stream obtained successfully
D/FlutterWebRTCPlugin: Adding track to peer connection
```

### Expected Behavior
1. Browser/device shows permission prompt
2. User grants camera and microphone access
3. Local video stream appears (mirror)
4. Remote stream receives when peer connects
5. Audio flows bidirectionally

## References

- [W3C WebRTC Specification](https://w3c.github.io/webrtc-pc/)
- [MDN getUserMedia](https://developer.mozilla.org/en-US/docs/Web/API/MediaDevices/getUserMedia)
- [WebRTC Constraints and Settings](https://w3c.github.io/mediacapture-main/#constraints)
- [Flutter WebRTC Plugin Docs](https://github.com/cloudwebrtc/flutter-webrtc)
