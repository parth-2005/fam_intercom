import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/call_state.dart';
import '../models/user_model.dart';
import '../services/firebase_signaling_service.dart';
import '../services/local_storage_service.dart';
import '../services/webrtc_manager.dart';
import 'call_state_notifier.dart';

// Local Storage Provider
final localStorageProvider = FutureProvider<LocalStorageService>((ref) async {
  return await LocalStorageService.init();
});

// Current User Provider
final currentUserProvider = FutureProvider<Map<String, String?>>((ref) async {
  final storage = await ref.watch(localStorageProvider.future);
  return {
    'username': storage.getUsername(),
    'tailscale_ip': storage.getTailscaleIp(),
  };
});

// Firebase Signaling Service Provider
final signalingServiceProvider = Provider<FirebaseSignalingService?>((ref) {
  final currentUser = ref.watch(currentUserProvider);
  
  return currentUser.when(
    data: (userData) {
      final username = userData['username'];
      final tailscaleIp = userData['tailscale_ip'];
      
      if (username == null || tailscaleIp == null) {
        return null;
      }
      
      return FirebaseSignalingService(
        username: username,
        tailscaleIp: tailscaleIp,
      );
    },
    loading: () => null,
    error: (error, stackTrace) => null,
  );
});

// WebRTC Manager Provider
final webrtcManagerProvider = Provider<WebRTCManager>((ref) {
  final manager = WebRTCManager();
  ref.onDispose(() => manager.dispose());
  return manager;
});

// Call State Provider
final callStateProvider = StateNotifierProvider<CallStateNotifier, CallState>((ref) {
  final signalingService = ref.watch(signalingServiceProvider);
  final webrtcManager = ref.watch(webrtcManagerProvider);
  
  if (signalingService == null) {
    throw Exception('Signaling service not initialized');
  }
  
  return CallStateNotifier(
    signalingService: signalingService,
    webrtcManager: webrtcManager,
  );
});

// Online Users Provider
final onlineUsersProvider = StreamProvider<List<UserModel>>((ref) {
  final signalingService = ref.watch(signalingServiceProvider);
  
  if (signalingService == null) {
    return Stream.value([]);
  }
  
  return signalingService.getOnlineUsers();
});

// User Presence Provider - manages online/offline status
final userPresenceProvider = Provider<UserPresenceNotifier>((ref) {
  final signalingService = ref.watch(signalingServiceProvider);
  return UserPresenceNotifier(signalingService);
});

class UserPresenceNotifier {
  final FirebaseSignalingService? _signalingService;
  
  UserPresenceNotifier(this._signalingService);
  
  Future<void> setOnline() async {
    await _signalingService?.updatePresence(isOnline: true);
  }
  
  Future<void> setOffline() async {
    await _signalingService?.updatePresence(isOnline: false);
  }
}
