/// ICE servers come from --dart-define. Old TURN values remain in git history
/// and must be changed on the server.
class IceServers {
  static const String turnUrl = String.fromEnvironment('TURN_URL');
  static const String turnUsername = String.fromEnvironment('TURN_USERNAME');
  static const String turnPassword = String.fromEnvironment('TURN_PASSWORD');

  static Map<String, dynamic> config() {
    final servers = <Map<String, String>>[
      {'url': 'stun:stun.l.google.com:19302'},
    ];
    if (turnUrl.isNotEmpty) {
      servers.add({
        'url': turnUrl,
        if (turnUsername.isNotEmpty) 'username': turnUsername,
        if (turnPassword.isNotEmpty) 'credential': turnPassword,
      });
    }
    return {'iceServers': servers};
  }
}
