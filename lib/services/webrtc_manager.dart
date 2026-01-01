import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// WebRTC Manager handles peer connection setup and media streaming
class WebRTCManager {
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;

  final _remoteStreamController = StreamController<MediaStream>.broadcast();
  
  Stream<MediaStream> get remoteStream => _remoteStreamController.stream;
  MediaStream? get localStream => _localStream;

  /// RTC Configuration with Google STUN servers
  static const Map<String, dynamic> _rtcConfiguration = {
    'iceServers': [
      {
        'urls': [
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
          'stun:stun2.l.google.com:19302',
        ]
      }
    ],
    'sdpSemantics': 'unified-plan',
  };

  /// Media constraints for audio/video (using modern WebRTC format)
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

  /// Initialize peer connection
  Future<void> initialize() async {
    _peerConnection = await createPeerConnection(_rtcConfiguration);
    
    // Listen for remote stream
    _peerConnection!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams[0];
        _remoteStreamController.add(_remoteStream!);
      }
    };

    // Get local media stream with fallback constraints
    try {
      _localStream = await navigator.mediaDevices.getUserMedia(_mediaConstraints);
    } catch (e) {
      debugPrint('getUserMedia failed with full constraints: $e, trying fallback...');
      // Try with simpler constraints if the first attempt fails
      try {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': {
            'width': {'ideal': 640},
            'height': {'ideal': 480},
          }
        });
      } catch (fallbackError) {
        debugPrint('getUserMedia failed with fallback constraints: $fallbackError, trying audio only...');
        // Last resort: audio only
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
        });
      }
    }
    
    // Add local tracks to peer connection
    _localStream!.getTracks().forEach((track) {
      _peerConnection!.addTrack(track, _localStream!);
    });
  }

  /// Create an offer for outgoing call
  Future<RTCSessionDescription> createOffer() async {
    if (_peerConnection == null) {
      throw Exception('Peer connection not initialized');
    }

    final offer = await _peerConnection!.createOffer(_offerConstraints);
    await _peerConnection!.setLocalDescription(offer);
    return offer;
  }

  /// Create an answer for incoming call
  Future<RTCSessionDescription> createAnswer(RTCSessionDescription offer) async {
    if (_peerConnection == null) {
      throw Exception('Peer connection not initialized');
    }

    await _peerConnection!.setRemoteDescription(offer);
    final answer = await _peerConnection!.createAnswer(_offerConstraints);
    await _peerConnection!.setLocalDescription(answer);
    return answer;
  }

  /// Set remote description (answer)
  Future<void> setRemoteDescription(RTCSessionDescription answer) async {
    if (_peerConnection == null) {
      throw Exception('Peer connection not initialized');
    }

    await _peerConnection!.setRemoteDescription(answer);
  }

  /// Add ICE candidate
  Future<void> addIceCandidate(RTCIceCandidate candidate) async {
    if (_peerConnection == null) {
      throw Exception('Peer connection not initialized');
    }

    await _peerConnection!.addCandidate(candidate);
  }

  /// Listen for ICE candidates
  Stream<RTCIceCandidate> onIceCandidate() {
    final controller = StreamController<RTCIceCandidate>();
    
    _peerConnection?.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        controller.add(candidate);
      }
    };

    return controller.stream;
  }

  /// Get connection state stream
  Stream<RTCPeerConnectionState> onConnectionStateChange() {
    final controller = StreamController<RTCPeerConnectionState>.broadcast();
    
    _peerConnection?.onConnectionState = (state) {
      controller.add(state);
    };

    return controller.stream;
  }

  /// Mute/unmute local audio
  void toggleAudio(bool enabled) {
    _localStream?.getAudioTracks().forEach((track) {
      track.enabled = enabled;
    });
  }

  /// Enable/disable local video
  void toggleVideo(bool enabled) {
    _localStream?.getVideoTracks().forEach((track) {
      track.enabled = enabled;
    });
  }

  /// Switch camera (front/back)
  Future<void> switchCamera() async {
    if (_localStream != null) {
      final videoTrack = _localStream!.getVideoTracks().first;
      await Helper.switchCamera(videoTrack);
    }
  }

  /// Close connection and clean up resources
  Future<void> close() async {
    try {
      // Stop all tracks
      _localStream?.getTracks().forEach((track) => track.stop());
      _remoteStream?.getTracks().forEach((track) => track.stop());

      // Close peer connection
      await _peerConnection?.close();

      // Dispose streams
      await _localStream?.dispose();
      await _remoteStream?.dispose();

      // Clean up
      _localStream = null;
      _remoteStream = null;
      _peerConnection = null;

      await _remoteStreamController.close();
    } catch (e) {
      debugPrint('Error closing WebRTC: $e');
    }
  }

  void dispose() {
    close();
  }
}
