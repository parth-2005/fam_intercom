class UserModel {
  final String username;
  final String tailscaleIp;
  final bool isOnline;
  final DateTime? lastSeen;

  UserModel({
    required this.username,
    required this.tailscaleIp,
    required this.isOnline,
    this.lastSeen,
  });

  factory UserModel.fromFirestore(Map<String, dynamic> data) {
    return UserModel(
      username: data['username'] as String? ?? '',
      tailscaleIp: data['tailscale_ip'] as String? ?? '',
      isOnline: data['is_online'] as bool? ?? false,
      lastSeen: data['last_seen'] != null 
        ? DateTime.parse(data['last_seen'] as String)
        : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'username': username,
      'tailscale_ip': tailscaleIp,
      'is_online': isOnline,
      'last_seen': lastSeen?.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? username,
    String? tailscaleIp,
    bool? isOnline,
    DateTime? lastSeen,
  }) {
    return UserModel(
      username: username ?? this.username,
      tailscaleIp: tailscaleIp ?? this.tailscaleIp,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }
}
