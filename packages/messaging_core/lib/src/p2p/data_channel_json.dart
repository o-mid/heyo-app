import 'dart:convert';

/// Decode one data-channel text payload. A bad packet returns null.
Map<String, dynamic>? decodeDataChannelJson(String text) {
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    return null;
  } catch (_) {
    return null;
  }
}
