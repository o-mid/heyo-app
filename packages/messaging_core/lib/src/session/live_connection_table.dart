import 'live_session.dart';

class LiveSessionSlot {
  LiveSessionSlot({
    required this.connectionId,
    required this.remoteCoreId,
    required this.createdAtMs,
  });

  final String connectionId;
  final String remoteCoreId;
  final int createdAtMs;
  bool failed = false;
  bool offerStarted = false;
}

/// Session map used by MultipleConnectionHandler for glare and stale signals.
class LiveConnectionTable {
  final Map<String, LiveSessionSlot> connections = {};

  LiveSessionSlot open({
    required String connectionId,
    required String remoteCoreId,
    required int createdAtMs,
  }) {
    final slot = LiveSessionSlot(
      connectionId: connectionId,
      remoteCoreId: remoteCoreId,
      createdAtMs: createdAtMs,
    );
    connections[connectionId] = slot;
    return slot;
  }

  LiveSessionSlot? latestFor(String remoteCoreId) {
    final items = connections.values
        .where((slot) => slot.remoteCoreId == remoteCoreId)
        .toList()
      ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    if (items.isEmpty) {
      return null;
    }
    return items.last;
  }

  bool isLive(LiveSessionSlot? slot, int nowMs) {
    if (slot == null || slot.failed) {
      return false;
    }
    if (!slot.offerStarted && nowMs - slot.createdAtMs > 10000) {
      return false;
    }
    return true;
  }

  LiveSignalAction actionFor({
    required String type,
    required String selfCoreId,
    required String remoteCoreId,
    required String incomingConnectionId,
    required int nowMs,
  }) {
    final existing = latestFor(remoteCoreId);
    return LiveSessionRules.onIncoming(
      type: type,
      selfCoreId: selfCoreId,
      remoteCoreId: remoteCoreId,
      hasLiveSession: isLive(existing, nowMs),
      liveConnectionId: existing?.connectionId,
      incomingConnectionId: incomingConnectionId,
    );
  }

  LiveSessionSlot? remove(String connectionId) {
    return connections.remove(connectionId);
  }

  void markFailed(String connectionId) {
    connections[connectionId]?.failed = true;
  }

  bool canSend(String connectionId) {
    final slot = connections[connectionId];
    return slot != null && !slot.failed;
  }

  /// Drop other sessions for this peer and keep [connectionId].
  LiveSessionSlot adopt({
    required String connectionId,
    required String remoteCoreId,
    required int createdAtMs,
  }) {
    final stale = connections.values
        .where((slot) =>
            slot.remoteCoreId == remoteCoreId && slot.connectionId != connectionId)
        .toList();
    for (final slot in stale) {
      connections.remove(slot.connectionId);
    }
    return connections[connectionId] ??
        open(
          connectionId: connectionId,
          remoteCoreId: remoteCoreId,
          createdAtMs: createdAtMs,
        );
  }
}
