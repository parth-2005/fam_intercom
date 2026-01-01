import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../models/call_state.dart';
import '../services/firebase_signaling_service.dart';
import '../services/webrtc_manager.dart';

/// CallStateNotifier manages the entire call lifecycle
/// Prevents single-call lock-ups by monitoring Firestore document deletions
class CallStateNotifier extends StateNotifier<CallState> {
  final FirebaseSignalingService _signalingService;
  final WebRTCManager _webrtcManager;

  StreamSubscription? _incomingCallsSubscription;
  StreamSubscription? _answerSubscription;
  StreamSubscription? _iceCandidatesSubscription;
  StreamSubscription? _connectionStateSubscription;
  
  Map<String, dynamic>? _pendingOffer; // Store offer for incoming calls
  bool _isDisposed = false; // Track disposal state

  CallStateNotifier({
    required FirebaseSignalingService signalingService,
    required WebRTCManager webrtcManager,
  })  : _signalingService = signalingService,
        _webrtcManager = webrtcManager,
        super(const CallState.idle()) {
    _listenForIncomingCalls();
  }

  /// Start listening for incoming calls
  void _listenForIncomingCalls() {
    _incomingCallsSubscription = _signalingService
        .listenForIncomingCalls()
        .listen(_handleIncomingCall, onError: _handleError);
  }

  /// Handle incoming call notification
  void _handleIncomingCall(Map<String, dynamic> callData) {
    if (_isDisposed) return;
    
    if (state.status != CallStatus.idle) {
      // Already in a call, auto-reject
      try {
        _signalingService.rejectCall(callData['call_id']);
      } catch (e) {
        debugPrint('Error rejecting call: $e');
      }
      return;
    }

    try {
      // Store the offer data for later use
      _updateState(CallState(
        status: CallStatus.incoming,
        callId: callData['call_id'],
        remoteUser: callData['caller'],
        remoteIp: callData['caller_ip'],
      ));
      
      // Store offer in a temporary variable for accept call
      _pendingOffer = callData['offer'];
    } catch (e) {
      debugPrint('Error handling incoming call: $e');
    }
  }

  /// Initiate an outgoing call
  Future<void> startCall(String targetUser) async {
    if (_isDisposed) return;
    if (state.status != CallStatus.idle) {
      throw Exception('Cannot start call while another call is active');
    }

    try {
      _updateState(CallState(
        status: CallStatus.outgoing,
        remoteUser: targetUser,
      ));

      // Initialize WebRTC
      await _webrtcManager.initialize();
      
      if (_isDisposed) return;

      // Create offer
      final offer = await _webrtcManager.createOffer();
      
      if (_isDisposed) return;

      // Send offer to Firestore
      final callId = await _signalingService.createCall(
        targetUser: targetUser,
        offer: offer.toMap(),
      );
      
      if (_isDisposed) return;

      _updateState(state.copyWith(
        callId: callId,
        status: CallStatus.ringing,
      ));

      // Listen for answer
      _answerSubscription = _signalingService
          .listenForAnswer(callId)
          .listen(_handleAnswer, onError: _handleError);

      // Listen for ICE candidates
      _listenForIceCandidates(callId);

      // Monitor connection state
      _monitorConnectionState();

    } catch (e) {
      _handleError(e);
    }
  }

  /// Accept an incoming call
  Future<void> acceptCall() async {
    if (_isDisposed) return;
    if (state.status != CallStatus.incoming || state.callId == null || _pendingOffer == null) {
      throw Exception('No incoming call to accept');
    }

    try {
      // Initialize WebRTC
      await _webrtcManager.initialize();
      
      if (_isDisposed) return;

      // Create answer using the stored offer
      final offer = RTCSessionDescription(
        _pendingOffer!['sdp'],
        _pendingOffer!['type'],
      );
      
      final answer = await _webrtcManager.createAnswer(offer);
      
      if (_isDisposed) return;

      // Send answer to Firestore
      await _signalingService.acceptCall(
        callId: state.callId!,
        answer: answer.toMap(),
      );
      
      if (_isDisposed) return;

      _updateState(state.copyWith(status: CallStatus.inCall));

      // Listen for ICE candidates
      _listenForIceCandidates(state.callId!);

      // Monitor connection state
      _monitorConnectionState();
      
      // Clear pending offer
      _pendingOffer = null;

    } catch (e) {
      _handleError(e);
    }
  }

  /// Reject an incoming call
  Future<void> rejectCall() async {
    if (_isDisposed) return;
    if (state.callId == null) return;

    try {
      await _signalingService.rejectCall(state.callId!);
      _resetToIdle();
    } catch (e) {
      debugPrint('Error rejecting call: $e');
    }
  }

  /// End the current call
  Future<void> endCall() async {
    if (_isDisposed) return;
    if (state.callId == null) return;

    try {
      await _signalingService.endCall(state.callId!);
      await _webrtcManager.close();
      _resetToIdle();
    } catch (e) {
      debugPrint('Error ending call: $e');
      _resetToIdle();
    }
  }

  /// Handle answer from remote peer
  void _handleAnswer(Map<String, dynamic>? answerData) async {
    if (_isDisposed) return;
    if (answerData == null) return;

    try {
      // Call was rejected
      if (answerData['rejected'] == true) {
        _updateState(state.copyWith(
          status: CallStatus.ended,
          errorMessage: 'Call was rejected',
        ));
        await Future.delayed(const Duration(seconds: 2));
        _resetToIdle();
        return;
      }

      // Answer received
      if (answerData['answer'] != null) {
        final answer = RTCSessionDescription(
          answerData['answer']['sdp'],
          answerData['answer']['type'],
        );

        await _webrtcManager.setRemoteDescription(answer);
        
        if (_isDisposed) return;

        _updateState(state.copyWith(
          status: CallStatus.inCall,
          remoteIp: answerData['receiver_ip'],
        ));
      }
    } catch (e) {
      _handleError(e);
    }
  }

  /// Listen for ICE candidates from remote peer
  void _listenForIceCandidates(String callId) {
    _iceCandidatesSubscription = _signalingService
        .listenForIceCandidates(callId)
        .listen((candidateData) async {
      try {
        final candidate = RTCIceCandidate(
          candidateData['candidate'],
          candidateData['sdpMid'],
          candidateData['sdpMLineIndex'],
        );
        await _webrtcManager.addIceCandidate(candidate);
      } catch (e) {
        debugPrint('Error adding ICE candidate: $e');
      }
    });

    // Send local ICE candidates to Firestore
    _webrtcManager.onIceCandidate().listen((candidate) async {
      try {
        await _signalingService.addIceCandidate(
          callId: callId,
          candidate: candidate.toMap(),
          isLocal: true,
        );
      } catch (e) {
        debugPrint('Error sending ICE candidate: $e');
      }
    });
  }

  /// Monitor WebRTC connection state
  void _monitorConnectionState() {
    _connectionStateSubscription = _webrtcManager
        .onConnectionStateChange()
        .listen((connectionState) {
      if (connectionState == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          connectionState == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          connectionState == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _resetToIdle();
      }
    });
  }

  /// Handle errors
  void _handleError(dynamic error) {
    if (_isDisposed) return;
    debugPrint('CallStateNotifier error: $error');
    
    try {
      _updateState(state.copyWith(
        errorMessage: error.toString(),
      ));
    } catch (e) {
      debugPrint('Error updating error state: $e');
    }
    
    _resetToIdle();
  }

  /// Reset to idle state and clean up resources
  void _resetToIdle() {
    if (_isDisposed) return;
    
    _answerSubscription?.cancel();
    _iceCandidatesSubscription?.cancel();
    _connectionStateSubscription?.cancel();
    
    _answerSubscription = null;
    _iceCandidatesSubscription = null;
    _connectionStateSubscription = null;
    _pendingOffer = null;

    try {
      _updateState(const CallState.idle());
    } catch (e) {
      debugPrint('Error resetting to idle: $e');
    }
  }
  
  /// Safely update state, handling potential lifecycle issues
  void _updateState(CallState newState) {
    if (!_isDisposed) {
      state = newState;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _incomingCallsSubscription?.cancel();
    _answerSubscription?.cancel();
    _iceCandidatesSubscription?.cancel();
    _connectionStateSubscription?.cancel();
    _webrtcManager.dispose();
    super.dispose();
  }
}
