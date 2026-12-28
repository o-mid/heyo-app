import '../clock.dart';
import 'session_choice.dart';

typedef SessionSend = Future<void> Function(
  String remoteCoreId,
  Map<String, dynamic> payload,
);

/// Two peers open a chat. The smaller core id asks the larger id to offer.
/// If both offer, the smaller id drops its offer and answers.
class SessionHandshake {
  SessionHandshake({
    required this.selfCoreId,
    required this.clock,
    required this.send,
  }) : choice = SessionChoice(clock: clock, selfCoreId: selfCoreId);

  final String selfCoreId;
  final Clock clock;
  final SessionSend send;
  final SessionChoice choice;

  bool startedOffer = false;
  final Set<String> _connected = {};
  final Map<String, String> _connectionIds = {};

  bool connectedTo(String remoteCoreId) => _connected.contains(remoteCoreId);

  Future<void> open(String remoteCoreId) async {
    final session = choice.initiateSession(remoteCoreId);
    _connectionIds[remoteCoreId] = session.connectionId;
    if (choice.shouldStartOffer(
      selfCoreId: selfCoreId,
      remoteCoreId: remoteCoreId,
    )) {
      startedOffer = true;
      session.startedOffer = true;
      await send(remoteCoreId, {
        'type': 'offer',
        'connection_id': session.connectionId,
      });
    } else {
      await send(remoteCoreId, {
        'type': 'initiate',
        'connection_id': session.connectionId,
      });
    }
  }

  Future<void> onSignal({
    required String remoteCoreId,
    required Map<String, dynamic> payload,
  }) async {
    final type = payload['type'] as String?;
    final connectionId = payload['connection_id'] as String? ?? '';
    if (connectionId.isNotEmpty && !isNumericConnectionId(connectionId)) {
      return;
    }

    switch (type) {
      case 'initiate':
        if (choice.shouldStartOffer(
          selfCoreId: selfCoreId,
          remoteCoreId: remoteCoreId,
        )) {
          final session = choice.latestFor(remoteCoreId) ??
              choice.initiateSession(remoteCoreId);
          _connectionIds[remoteCoreId] = session.connectionId;
          if (!startedOffer) {
            startedOffer = true;
            session.startedOffer = true;
            await send(remoteCoreId, {
              'type': 'offer',
              'connection_id': session.connectionId,
            });
          }
        }
        break;
      case 'offer':
        final iAmSmaller = selfCoreId.compareTo(remoteCoreId) < 0;
        if (startedOffer && iAmSmaller) {
          startedOffer = false;
        }
        if (startedOffer && !iAmSmaller) {
          return;
        }
        _connectionIds[remoteCoreId] = connectionId;
        await send(remoteCoreId, {
          'type': 'answer',
          'connection_id': connectionId,
        });
        _connected.add(remoteCoreId);
        break;
      case 'answer':
        _connected.add(remoteCoreId);
        break;
    }
  }
}
