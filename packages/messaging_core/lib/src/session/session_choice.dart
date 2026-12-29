import '../clock.dart';

class RemotePeer {
  RemotePeer({required this.remoteCoreId, this.remotePeerId});

  String remoteCoreId;
  String? remotePeerId;
}

enum SessionStatus { none, connecting, failed, connected }

class SessionRecord {
  SessionRecord({
    required this.connectionId,
    required this.remotePeer,
    required this.createdAt,
  });

  final String connectionId;
  final RemotePeer remotePeer;
  final DateTime createdAt;
  SessionStatus status = SessionStatus.none;
  bool startedOffer = false;
}

/// Old peers still `int.parse` the connection id, so new ids stay numeric.
/// A counter keeps two ids apart when the clock does not move.
String generateConnectionId(Clock clock, int sequence) {
  return '${clock.now().millisecondsSinceEpoch}$sequence';
}

bool isNumericConnectionId(String connectionId) {
  return int.tryParse(connectionId) != null;
}

/// Copy of MultipleConnectionHandler session choice, with the offerer rule restored.
class SessionChoice {
  SessionChoice({required this.clock, required this.selfCoreId});

  final Clock clock;
  final String selfCoreId;
  final Map<String, SessionRecord> connections = {};
  int _sequence = 0;

  /// The commented rule in multiple_connections.dart: the larger core id
  /// starts the offer. Equal ids still start, so a session is not stuck.
  bool shouldStartOffer({
    required String selfCoreId,
    required String remoteCoreId,
  }) {
    return selfCoreId.compareTo(remoteCoreId) >= 0;
  }

  SessionRecord initiateSession(String remoteCoreId) {
    _sequence += 1;
    final connectionId = generateConnectionId(clock, _sequence);
    final session = SessionRecord(
      connectionId: connectionId,
      remotePeer: RemotePeer(remoteCoreId: remoteCoreId),
      createdAt: clock.now(),
    );
    connections[connectionId] = session;
    if (shouldStartOffer(selfCoreId: selfCoreId, remoteCoreId: remoteCoreId)) {
      session.startedOffer = true;
    }
    return session;
  }

  /// Drop a peer id the old parser would throw on. Do not keep the session.
  SessionRecord? acceptIncoming({
    required String connectionId,
    required String remoteCoreId,
    String? remotePeerId,
  }) {
    if (!isNumericConnectionId(connectionId)) {
      return null;
    }
    final existing = connections[connectionId];
    if (existing != null) {
      return existing;
    }
    final session = SessionRecord(
      connectionId: connectionId,
      remotePeer: RemotePeer(
        remoteCoreId: remoteCoreId,
        remotePeerId: remotePeerId,
      ),
      createdAt: clock.now(),
    );
    connections[connectionId] = session;
    return session;
  }

  SessionRecord? latestFor(String remoteCoreId) {
    final items = connections.values
        .where((element) => element.remotePeer.remoteCoreId == remoteCoreId)
        .toList();
    items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (items.isEmpty) {
      return null;
    }
    return items.last;
  }

  /// Same 10 second window as getConnection, measured from local createdAt.
  bool isStale(SessionRecord session, DateTime now) {
    if (session.status == SessionStatus.failed) {
      return true;
    }
    return session.status == SessionStatus.none &&
        now.difference(session.createdAt) > const Duration(seconds: 10);
  }
}
