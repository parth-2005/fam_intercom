import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String _usernameKey = 'username';
  static const String _tailscaleIpKey = 'tailscale_ip';

  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  static Future<LocalStorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStorageService(prefs);
  }

  // Username
  String? getUsername() => _prefs.getString(_usernameKey);
  
  Future<bool> setUsername(String username) => 
      _prefs.setString(_usernameKey, username);
  
  Future<bool> clearUsername() => _prefs.remove(_usernameKey);

  // Tailscale IP
  String? getTailscaleIp() => _prefs.getString(_tailscaleIpKey);
  
  Future<bool> setTailscaleIp(String ip) => 
      _prefs.setString(_tailscaleIpKey, ip);
  
  Future<bool> clearTailscaleIp() => _prefs.remove(_tailscaleIpKey);

  // Check if user profile is complete
  bool isProfileComplete() {
    final username = getUsername();
    final ip = getTailscaleIp();
    return username != null && 
           username.isNotEmpty && 
           ip != null && 
           ip.isNotEmpty;
  }

  // Clear all data
  Future<bool> clearAll() => _prefs.clear();
}
