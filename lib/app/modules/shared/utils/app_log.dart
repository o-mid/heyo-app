/// One logger for the app. Callers pass an event name and safe fields only.
/// Do not put tokens, keys, seeds, SDP, or message bodies in [fields].
class AppLog {
  static void write(String event, [Map<String, Object?> fields = const {}]) {
    final safe = <String, Object?>{};
    for (final entry in fields.entries) {
      final key = entry.key.toLowerCase();
      if (key.contains('token') ||
          key.contains('password') ||
          key.contains('secret') ||
          key.contains('seed') ||
          key.contains('private') ||
          key.contains('credential') ||
          key.contains('signature') ||
          key.contains('sdp') ||
          key.contains('payload') ||
          key.contains('body') ||
          key.contains('message') ||
          key.contains('content') ||
          key.contains('pin')) {
        continue;
      }
      safe[entry.key] = entry.value;
    }
    // ignore: avoid_print
    print('$event $safe');
  }
}
