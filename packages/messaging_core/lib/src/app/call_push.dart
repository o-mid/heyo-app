final _uuid = RegExp(
  r'^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$',
);

/// Live CallKit code force-unwraps UUID(uuidString:). A bad id crashes.
String? parseCallUuid(String raw) {
  if (_uuid.hasMatch(raw)) {
    return raw;
  }
  return null;
}

/// Live AppDelegate returns on a non-VoIP push without calling completion.
bool shouldCompletePush({required bool isVoip}) {
  return true;
}
