# Architecture & Design Decisions

## Overview

This Family Intercom app uses **Firebase Firestore for signaling** instead of traditional WebSocket servers. This architectural choice solves the critical problems you experienced with your previous Go/WebSocket implementation.

## Why Firebase Signaling?

### Problems with WebSocket Signaling

❌ **Single-Call Lock-ups**: 
- Manual state management led to "zombie" calls
- Server didn't know when calls truly ended
- Clients got stuck in "calling" state

❌ **Complex Routing Logic**:
- Manual message routing between peers
- Error-prone state synchronization
- Race conditions during call setup/teardown

❌ **Server Infrastructure**:
- Need to maintain a server
- Handle crashes and restarts
- Manage WebSocket connections

### Benefits of Firestore Signaling

✅ **Document = Source of Truth**:
- Call exists = document exists
- Call ends = document deleted
- No manual state cleanup needed

✅ **Automatic State Synchronization**:
- All peers watch the same document
- Changes propagate automatically
- No manual routing logic

✅ **Serverless**:
- No server to maintain
- Firebase handles scaling
- Built-in reliability

✅ **Real-time Listeners**:
- Native snapshot listeners
- Efficient change detection
- Low latency

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                         Firebase                             │
│  ┌──────────────────┐         ┌──────────────────┐         │
│  │ Firestore        │         │ Cloud Messaging  │         │
│  │ - /users/        │         │ (Future: FCM)    │         │
│  │ - /calls/        │         └──────────────────┘         │
│  │   - /ice_cands/  │                                       │
│  └──────────────────┘                                       │
└─────────────────────────────────────────────────────────────┘
                            ↕
                    (Signaling Only)
                            ↕
┌─────────────────────────────────────────────────────────────┐
│                      Tailscale Network                       │
│                    (100.x.x.x/10 subnet)                    │
│                                                              │
│  ┌──────────────┐                       ┌──────────────┐   │
│  │  Device A    │ ←─── WebRTC P2P ────→ │  Device B    │   │
│  │              │   (Audio/Video)        │              │   │
│  │ 100.64.0.1   │                       │ 100.64.0.2   │   │
│  └──────────────┘                       └──────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## Data Flow

### 1. User Presence

```dart
// User A comes online
/users/UserA {
  username: "UserA",
  tailscale_ip: "100.64.0.1",
  is_online: true,
  last_seen: "2026-01-02T10:30:00Z"
}

// User B watches online users
Stream<List<User>> where is_online == true
```

### 2. Call Initiation (Outgoing)

```dart
// 1. User A creates offer
WebRTC: createOffer() → SDP

// 2. Write to Firestore
/calls/{callId} {
  caller: "UserA",
  caller_ip: "100.64.0.1",
  receiver: "UserB",
  offer: { sdp: "...", type: "offer" },
  status: "pending",
  created_at: ServerTimestamp
}

// 3. Listen for answer
Stream<DocumentSnapshot> on /calls/{callId}
  → watch for 'answer' field
```

### 3. Call Reception (Incoming)

```dart
// 1. User B watches for calls
Stream<QuerySnapshot> where receiver == "UserB"
  → New document detected!

// 2. Extract offer
offer = document.data()['offer']

// 3. Create answer
WebRTC: createAnswer(offer) → SDP

// 4. Write answer
UPDATE /calls/{callId} {
  answer: { sdp: "...", type: "answer" },
  receiver_ip: "100.64.0.2",
  status: "answered"
}
```

### 4. ICE Candidate Exchange

```dart
// Both peers:
onIceCandidate (candidate) {
  WRITE /calls/{callId}/ice_candidates/{uuid} {
    candidate: { ... },
    from: username
  }
}

// Both peers:
Stream<QuerySnapshot> where from != username
  → addIceCandidate(candidate)
```

### 5. Call Termination

```dart
// Either peer:
endCall() {
  DELETE /calls/{callId}  ← Document deleted!
}

// Both peers:
Stream<DocumentSnapshot> on /calls/{callId}
  → snapshot.exists == false
  → connection.close()
  → state = idle
```

## State Machine

The `CallStateNotifier` implements a strict state machine that **mirrors Firestore state**:

```
┌─────────────────────────────────────────────────────────────┐
│                         State Machine                        │
└─────────────────────────────────────────────────────────────┘

   idle ─────────────────────┐
    ↑                         ↓
    │                    [User initiates]
    │                         ↓
    │                     outgoing
    │                         ↓
    │                    [Offer sent]
    │                         ↓
    │                      ringing ──────── [Rejected] ────┐
    │                         ↓                             ↓
    │                    [Answered]                      ended
    │                         ↓                             ↓
    └──────────────────────  inCall ───────────────────────┘
    ↑                                                       
    │                    incoming ──────── [Declined] ─────┘
    │                         ↑
    └─── [New doc detected] ──┘
```

### Critical Rules

1. **Only ONE state at a time** (enforced by StateNotifier)
2. **Firestore document = single source of truth**
3. **Document deletion → automatic reset to idle**
4. **No manual state cleanup needed**

## Preventing Lock-ups

### The Problem (Old WebSocket Approach)

```dart
// ❌ BAD: Manual state management
if (message.type == "end_call") {
  // What if this message is lost?
  // What if client crashes?
  // What if network drops?
  state = idle;
}
```

### The Solution (Firestore Approach)

```dart
// ✅ GOOD: Document-driven state
_signalingService
  .listenForAnswer(callId)
  .listen((data) {
    if (data == null) {
      // Document was deleted!
      _resetToIdle();
    }
  });
```

**Key Insight**: The document's existence IS the call's existence. When it's deleted (for ANY reason), both peers automatically reset.

## WebRTC Configuration

### STUN Servers

```dart
'iceServers': [
  {
    'urls': [
      'stun:stun.l.google.com:19302',
      'stun:stun1.l.google.com:19302',
      'stun:stun2.l.google.com:19302',
    ]
  }
]
```

**Why STUN?**
- Discovers public IP addresses
- Enables NAT traversal
- Required for P2P connection

**Why Not TURN?**
- Tailscale handles NAT traversal
- Direct P2P via Tailscale network
- TURN only needed if Tailscale fails (rare)

### Media Constraints

```dart
'audio': true,
'video': {
  'mandatory': {
    'minWidth': '640',
    'minHeight': '480',
    'minFrameRate': '30',
  },
  'facingMode': 'user',
}
```

## Tailscale Integration

### Why Tailscale?

1. **Mesh VPN**: All devices on same private network
2. **NAT Traversal**: Built-in, no TURN needed
3. **Encryption**: WireGuard-based, secure by default
4. **Simple**: No complex networking configuration

### Connection Path

```
Device A → Tailscale → Internet → Tailscale → Device B
         (encrypted)             (encrypted)

Actual WebRTC media:
Device A (100.64.0.1) ←─ Direct P2P ─→ Device B (100.64.0.2)
                      (via Tailscale)
```

## Riverpod State Management

### Provider Hierarchy

```dart
LocalStorageService (Singleton)
        ↓
   currentUserProvider (FutureProvider)
        ↓
   signalingServiceProvider (Provider)
        ↓           ↓
callStateProvider  onlineUsersProvider
   (StateNotifier)    (StreamProvider)
```

### Benefits

- **Automatic disposal**: Resources cleaned up automatically
- **Dependency injection**: Easy testing
- **Reactive**: UI updates automatically
- **Type-safe**: Compile-time guarantees

## Error Handling

### Connection Failures

```dart
_webrtcManager
  .onConnectionStateChange()
  .listen((state) {
    if (state == RTCPeerConnectionState.Failed) {
      _resetToIdle();  // Clean up
    }
  });
```

### Firestore Errors

```dart
try {
  await _firestore.collection('calls').add(...);
} catch (e) {
  throw Exception('Failed to create call: $e');
}
```

### State Recovery

```dart
// If app crashes mid-call:
// 1. Document remains in Firestore
// 2. On restart, user is idle
// 3. Old document will timeout (add TTL in production)
// 4. No manual cleanup needed!
```

## Security Considerations

### Current (Development)

```javascript
// ⚠️ Firestore rules: allow all
allow read, write: if true;
```

### Production Recommendations

1. **Add Firebase Authentication**:
```javascript
allow read, write: if request.auth != null;
```

2. **Restrict Call Access**:
```javascript
allow read, write: if request.auth.uid in 
  [resource.data.caller, resource.data.receiver];
```

3. **Enable Firebase App Check**:
- Prevents unauthorized access
- Protects against abuse

4. **Add Rate Limiting**:
- Limit calls per user
- Prevent DoS attacks

## Performance Optimizations

### Firestore

- **Indexing**: Firestore auto-indexes queries
- **Caching**: Offline persistence enabled
- **Pagination**: Not needed (few family members)

### WebRTC

- **Bandwidth**: Adaptive bitrate built-in
- **Quality**: Degrades gracefully on poor connections
- **Latency**: STUN servers geographically distributed

### Flutter

- **State**: Riverpod minimizes rebuilds
- **Disposal**: Automatic resource cleanup
- **Streams**: Broadcast streams for multiple listeners

## Testing Strategy

### Unit Tests

```dart
test('Call state transitions correctly', () {
  final notifier = CallStateNotifier(...);
  expect(notifier.state.status, CallStatus.idle);
  
  notifier.startCall('UserB');
  expect(notifier.state.status, CallStatus.outgoing);
});
```

### Integration Tests

```dart
testWidgets('Call flow end-to-end', (tester) async {
  // Mock Firebase, WebRTC
  // Simulate call creation, answer, end
  // Verify UI updates
});
```

### Manual Testing

1. Two devices on same Tailscale network
2. Call from A → B
3. Accept on B
4. Verify audio/video
5. End call from either side
6. Verify both reset to idle

## Future Enhancements

### 1. Push Notifications (FCM)

```dart
// When call created:
await sendFCM(
  token: receiverToken,
  data: {
    'call_id': callId,
    'caller': username,
  }
);
```

### 2. CallKit Integration (iOS)

```dart
// Native incoming call screen
FlutterCallkitIncoming.showCallkitIncoming(
  uuid: callId,
  nameCaller: caller,
  type: 0, // Audio + Video
);
```

### 3. Group Calls

```dart
/calls/{callId} {
  participants: ['UserA', 'UserB', 'UserC'],
  // Each peer connects to each other
}
```

### 4. Call History

```dart
/users/{username}/call_history/{callId} {
  remote_user: "UserB",
  timestamp: "...",
  duration: 120,
  type: "video"
}
```

## Lessons Learned

### ✅ Do's

- Use document deletion as call termination
- Let Firestore handle state synchronization
- Keep state machine simple and strict
- Use Tailscale for reliable connectivity
- Leverage Riverpod for reactive state

### ❌ Don'ts

- Don't manually route messages
- Don't maintain separate state on server
- Don't use WebSockets for signaling (unless needed)
- Don't skip STUN servers
- Don't forget to clean up resources

## Conclusion

This architecture solves the core problems of the original WebSocket approach:

1. **No lock-ups**: Document deletion = automatic cleanup
2. **No manual routing**: Firestore handles it
3. **No server**: Serverless with Firebase
4. **Smooth calls**: STUN + Tailscale
5. **Simple code**: State machine mirrors Firestore

The result is a **reliable, maintainable, and scalable** family intercom system.
