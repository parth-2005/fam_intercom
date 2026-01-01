import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/user_model.dart';

/// Firebase Firestore-based signaling service for WebRTC
/// Replaces traditional WebSocket signaling with Firestore documents
class FirebaseSignalingService {
  final FirebaseFirestore _firestore;
  final String username;
  final String tailscaleIp;
  
  StreamSubscription<QuerySnapshot>? _callsSubscription;
  StreamSubscription<DocumentSnapshot>? _activeCallSubscription;
  
  static const String _usersCollection = 'users';
  static const String _callsCollection = 'calls';
  static const String _iceCandidatesCollection = 'ice_candidates';

  FirebaseSignalingService({
    required this.username,
    required this.tailscaleIp,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Update user's online presence and Tailscale IP
  Future<void> updatePresence({required bool isOnline}) async {
    try {
      await _firestore.collection(_usersCollection).doc(username).set({
        'username': username,
        'tailscale_ip': tailscaleIp,
        'is_online': isOnline,
        'last_seen': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Failed to update presence: $e');
    }
  }

  /// Create a new call to a target user
  /// Returns the call ID
  Future<String> createCall({
    required String targetUser,
    required Map<String, dynamic> offer,
  }) async {
    try {
      final callId = const Uuid().v4();
      
      await _firestore.collection(_callsCollection).doc(callId).set({
        'call_id': callId,
        'caller': username,
        'caller_ip': tailscaleIp,
        'receiver': targetUser,
        'receiver_ip': null,
        'offer': offer,
        'answer': null,
        'status': 'pending',
        'rejected': false,
        'created_at': FieldValue.serverTimestamp(),
      });

      return callId;
    } catch (e) {
      throw Exception('Failed to create call: $e');
    }
  }

  /// Listen for incoming calls where the receiver matches current user
  Stream<Map<String, dynamic>> listenForIncomingCalls() {
    final controller = StreamController<Map<String, dynamic>>();

    _callsSubscription = _firestore
        .collection(_callsCollection)
        .where('receiver', isEqualTo: username)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen(
      (snapshot) {
        for (var change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.added) {
            final data = change.doc.data();
            if (data != null && data['rejected'] != true) {
              controller.add({
                'call_id': data['call_id'],
                'caller': data['caller'],
                'caller_ip': data['caller_ip'],
                'offer': data['offer'],
              });
            }
          }
        }
      },
      onError: (error) => controller.addError(error),
    );

    return controller.stream;
  }

  /// Listen for answer from the receiver
  Stream<Map<String, dynamic>?> listenForAnswer(String callId) {
    return _firestore
        .collection(_callsCollection)
        .doc(callId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return null;
      
      final data = snapshot.data();
      if (data == null) return null;

      // Call was rejected
      if (data['rejected'] == true) {
        return {'rejected': true};
      }

      // Answer received
      if (data['answer'] != null) {
        return {
          'answer': data['answer'],
          'receiver_ip': data['receiver_ip'],
        };
      }

      return null;
    });
  }

  /// Accept an incoming call by providing an answer
  Future<void> acceptCall({
    required String callId,
    required Map<String, dynamic> answer,
  }) async {
    try {
      await _firestore.collection(_callsCollection).doc(callId).update({
        'answer': answer,
        'receiver_ip': tailscaleIp,
        'status': 'answered',
      });
    } catch (e) {
      throw Exception('Failed to accept call: $e');
    }
  }

  /// Reject an incoming call
  Future<void> rejectCall(String callId) async {
    try {
      await _firestore.collection(_callsCollection).doc(callId).update({
        'rejected': true,
        'status': 'rejected',
      });
    } catch (e) {
      throw Exception('Failed to reject call: $e');
    }
  }

  /// End an active call (delete the call document)
  Future<void> endCall(String callId) async {
    try {
      await _firestore.collection(_callsCollection).doc(callId).delete();
    } catch (e) {
      throw Exception('Failed to end call: $e');
    }
  }

  /// Add ICE candidate to Firestore
  Future<void> addIceCandidate({
    required String callId,
    required Map<String, dynamic> candidate,
    required bool isLocal,
  }) async {
    try {
      final candidateId = const Uuid().v4();
      
      await _firestore
          .collection(_callsCollection)
          .doc(callId)
          .collection(_iceCandidatesCollection)
          .doc(candidateId)
          .set({
        'candidate': candidate,
        'from': isLocal ? username : null,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to add ICE candidate: $e');
    }
  }

  /// Listen for ICE candidates from the remote peer
  Stream<Map<String, dynamic>> listenForIceCandidates(String callId) {
    return _firestore
        .collection(_callsCollection)
        .doc(callId)
        .collection(_iceCandidatesCollection)
        .where('from', isNotEqualTo: username)
        .snapshots()
        .expand((snapshot) => snapshot.docChanges)
        .where((change) => change.type == DocumentChangeType.added)
        .map((change) => change.doc.data()!['candidate'] as Map<String, dynamic>);
  }

  /// Get all online users
  Stream<List<UserModel>> getOnlineUsers() {
    return _firestore
        .collection(_usersCollection)
        .where('is_online', isEqualTo: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromFirestore(doc.data()))
            .where((user) => user.username != username)
            .toList());
  }

  /// Clean up subscriptions
  void dispose() {
    _callsSubscription?.cancel();
    _activeCallSubscription?.cancel();
  }
}
