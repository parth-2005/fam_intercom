enum CallStatus {
  idle,
  outgoing,
  ringing,
  incoming,
  inCall,
  ended,
}

class CallState {
  final CallStatus status;
  final String? callId;
  final String? remoteUser;
  final String? remoteIp;
  final String? errorMessage;

  const CallState({
    required this.status,
    this.callId,
    this.remoteUser,
    this.remoteIp,
    this.errorMessage,
  });

  const CallState.idle()
      : status = CallStatus.idle,
        callId = null,
        remoteUser = null,
        remoteIp = null,
        errorMessage = null;

  CallState copyWith({
    CallStatus? status,
    String? callId,
    String? remoteUser,
    String? remoteIp,
    String? errorMessage,
  }) {
    return CallState(
      status: status ?? this.status,
      callId: callId ?? this.callId,
      remoteUser: remoteUser ?? this.remoteUser,
      remoteIp: remoteIp ?? this.remoteIp,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  bool get isInCall => status == CallStatus.inCall;
  bool get isIdle => status == CallStatus.idle;
}
