import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../models/call_state.dart';
import '../providers/providers.dart';

class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key});

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  
  bool _isAudioMuted = false;
  bool _isVideoEnabled = true;

  @override
  void initState() {
    super.initState();
    _initRenderers();
  }

  Future<void> _initRenderers() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
    
    // Set local stream
    final webrtcManager = ref.read(webrtcManagerProvider);
    if (webrtcManager.localStream != null) {
      _localRenderer.srcObject = webrtcManager.localStream;
    }

    // Listen for remote stream
    webrtcManager.remoteStream.listen((stream) {
      if (mounted) {
        setState(() {
          _remoteRenderer.srcObject = stream;
        });
      }
    });
  }

  @override
  void dispose() {
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final callState = ref.watch(callStateProvider);

    // Auto-dismiss when call ends
    ref.listen<CallState>(callStateProvider, (previous, next) {
      if (next.status == CallStatus.idle || next.status == CallStatus.ended) {
        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    });

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Remote Video (full screen)
            Positioned.fill(
              child: callState.isInCall
                  ? RTCVideoView(
                      _remoteRenderer,
                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    )
                  : Container(
                      color: Colors.black,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 60,
                              backgroundColor: Colors.blue,
                              child: Text(
                                callState.remoteUser?[0].toUpperCase() ?? '?',
                                style: const TextStyle(
                                  fontSize: 48,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              callState.remoteUser ?? 'Unknown',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _getStatusText(callState.status),
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.white70,
                              ),
                            ),
                            if (callState.status == CallStatus.ringing)
                              const Padding(
                                padding: EdgeInsets.only(top: 24),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),

            // Local Video (small preview)
            if (callState.isInCall && _isVideoEnabled)
              Positioned(
                top: 16,
                right: 16,
                width: 120,
                height: 160,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: RTCVideoView(
                    _localRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    mirror: true,
                  ),
                ),
              ),

            // Top bar
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.7),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _getConnectionIcon(callState.status),
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _getStatusText(callState.status),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom controls
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 32),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.7),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: _buildControls(callState),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls(CallState callState) {
    if (callState.status == CallStatus.incoming) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildControlButton(
            icon: Icons.call_end,
            label: 'Decline',
            color: Colors.red,
            onPressed: () => ref.read(callStateProvider.notifier).rejectCall(),
          ),
          _buildControlButton(
            icon: Icons.call,
            label: 'Accept',
            color: Colors.green,
            onPressed: () => ref.read(callStateProvider.notifier).acceptCall(),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildControlButton(
          icon: _isAudioMuted ? Icons.mic_off : Icons.mic,
          label: _isAudioMuted ? 'Unmute' : 'Mute',
          color: _isAudioMuted ? Colors.red : Colors.white,
          onPressed: _toggleAudio,
        ),
        _buildControlButton(
          icon: Icons.call_end,
          label: 'End',
          color: Colors.red,
          size: 64,
          onPressed: () => ref.read(callStateProvider.notifier).endCall(),
        ),
        _buildControlButton(
          icon: _isVideoEnabled ? Icons.videocam : Icons.videocam_off,
          label: _isVideoEnabled ? 'Video Off' : 'Video On',
          color: _isVideoEnabled ? Colors.white : Colors.red,
          onPressed: _toggleVideo,
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
    double size = 56,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color.withValues(alpha: 0.2),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              child: Icon(
                icon,
                color: color,
                size: size * 0.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  void _toggleAudio() {
    setState(() {
      _isAudioMuted = !_isAudioMuted;
    });
    ref.read(webrtcManagerProvider).toggleAudio(!_isAudioMuted);
  }

  void _toggleVideo() {
    setState(() {
      _isVideoEnabled = !_isVideoEnabled;
    });
    ref.read(webrtcManagerProvider).toggleVideo(_isVideoEnabled);
  }

  String _getStatusText(CallStatus status) {
    switch (status) {
      case CallStatus.idle:
        return 'Idle';
      case CallStatus.outgoing:
        return 'Calling...';
      case CallStatus.ringing:
        return 'Ringing...';
      case CallStatus.incoming:
        return 'Incoming Call';
      case CallStatus.inCall:
        return 'Connected';
      case CallStatus.ended:
        return 'Call Ended';
    }
  }

  IconData _getConnectionIcon(CallStatus status) {
    switch (status) {
      case CallStatus.inCall:
        return Icons.phone_in_talk;
      case CallStatus.ringing:
      case CallStatus.outgoing:
        return Icons.phone_forwarded;
      case CallStatus.incoming:
        return Icons.phone_callback;
      default:
        return Icons.phone;
    }
  }
}
