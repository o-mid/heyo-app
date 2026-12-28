import 'package:heyo/app/modules/connection/domain/connection_models.dart';
import 'package:heyo/app/modules/messages/connection/models/models.dart';
import 'package:heyo/app/modules/connection/domain/connection_contractor.dart';
import 'package:heyo/app/modules/messages/connection/single_webrtc_connection.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:messaging_core/messaging_core.dart' as core;
import 'package:heyo/app/modules/shared/utils/app_log.dart';

class MultipleConnectionHandler {
  Map<ConnectionId, RTCSession> connections = {};
  final SingleWebRTCConnection singleWebRTCConnection;
  Function(RTCSession)? onNewRTCSessionCreated;
  Function(RTCSession)? onRTCSessionConnected;
  final ConnectionContractor connectionContractor;
  final AccountRepository accountInfoRepo;
  String? selfCoreId;
  final core.LiveConnectionTable liveSessions = core.LiveConnectionTable();

  MultipleConnectionHandler({
    required this.singleWebRTCConnection,
    required this.connectionContractor,
    required this.accountInfoRepo,
  }) {
    connectionContractor.getMessageStream().listen((event) {
      if (event is ChatMultipleConnectionDataReceived) {
        onRequestReceived(
          event.mapData,
          event.remoteCoreId,
          event.remotePeerId,
        );
      }
    });
  }

  Future<RTCSession> getConnection(
    String remoteCoreId,
  ) async {
    AppLog.write('get-connection', {'remoteCoreId': remoteCoreId});
    //TODO debug remove in production
    connections.forEach((key, _) {
      AppLog.write('get-connection-existing', {'remoteCoreId': connections[key]?.remotePeer.remoteCoreId, 'connectionId': key, 'status': connections[key]?.rtcSessionStatus.name});
    });

    RTCSession? rtcSession = getLatestRemoteConnections(remoteCoreId);
    if (rtcSession != null) {
      _removePrevConnections(remoteCoreId, rtcSession.connectionId);
      int currentTime = DateTime.now().millisecondsSinceEpoch;
      AppLog.write('get-connection-age', {'ageMs': currentTime - rtcSession.timeStamp, 'stale': (currentTime - rtcSession.timeStamp) > 10000});
      if (rtcSession.rtcSessionStatus == RTCSessionStatus.failed ||
          (rtcSession.rtcSessionStatus == RTCSessionStatus.none &&
              ((currentTime - rtcSession.timeStamp) > 10000))) {
        connections[rtcSession.connectionId]?.dispose();
        connections.remove(rtcSession.connectionId);
        liveSessions.connections.remove(rtcSession.connectionId);
        rtcSession = await _initiateSession(
          remoteCoreId,
        );
      }
    } else {
      rtcSession = await _initiateSession(remoteCoreId);
    }

    return rtcSession;
  }

  initiateConnections(
    String remoteCoreId,
    String selfCoreId,
  ) {
    _initiateSession(
      remoteCoreId,
    );
  }

  reset() {
    connections.forEach((key, value) {
      connections[key]?.dispose();
    });
    connections.clear();
    liveSessions.connections.clear();
  }

  _removePeerConnections(String remoteCoreId) {
    var items = connections.values
        .where((element) => (element.remotePeer.remoteCoreId == remoteCoreId))
        .toList();
    for (final element in items) {
      connections[element.connectionId]?.dispose();
      connections.remove(element.connectionId);
      liveSessions.connections.remove(element.connectionId);
    }
  }

  _removePrevConnections(String remoteCoreId, ConnectionId connectionId) {
    var items = connections.values
        .where((element) =>
            element.remotePeer.remoteCoreId == remoteCoreId && element.connectionId != connectionId)
        .toList();
    for (var element in items) {
      connections[element.connectionId]?.dispose();

      connections.remove(element.connectionId);
      liveSessions.connections.remove(element.connectionId);
    }
  }

  RTCSession? getLatestRemoteConnections(String remoteCoreId) {
    AppLog.write('get-latest-remote');
    final items = connections.values
        .where((element) => element.remotePeer.remoteCoreId == remoteCoreId)
        .toList();
    items.sort((a, b) => a.timeStamp.compareTo(b.timeStamp));

    //TODO debug remove in production
    for (var value in items) {
      AppLog.write('get-latest-remote-item', {'timeStamp': value.timeStamp});
    }

    if (items.isEmpty) {
      return null;
    }

    return items.last;
  }

  Future<RTCSession> _getConnection(
    ConnectionId connectionId,
    String remoteCoreId,
    String? remotePeerId,
  ) async {
    AppLog.write('get-connection-inner');
    if (connections[connectionId] == null) {
      _removePeerConnections(remoteCoreId);
      final rtcSession = await _createSession(
        connectionId,
        remoteCoreId,
        remotePeerId,
      );
      AppLog.write('get-connection-created');

      return rtcSession;
    } else {
      RTCSession rtcSession = getLatestRemoteConnections(remoteCoreId)!;
      if (rtcSession.connectionId == connectionId) {
        _removePrevConnections(remoteCoreId, connectionId);
        AppLog.write('get-connection-latest');

        return connections[connectionId] as RTCSession;
      } else {
        AppLog.write('get-connection-deprecated');

        _removePeerConnections(remoteCoreId);
        RTCSession rtcSession = await _createSession(
          connectionId,
          remoteCoreId,
          remotePeerId,
        );
        return rtcSession;
      }
    }
  }

  void _setRemotePeerId(ConnectionId connectionId, String? remotePeerId) {
    ((connections[connectionId] as RTCSession)!.remotePeer.remotePeerId == null &&
            remotePeerId != null)
        ? (connections[connectionId] as RTCSession)!.remotePeer.remotePeerId = remotePeerId
        : {};
  }

  Future<RTCSession> _createSession(
    ConnectionId connectionId,
    String remoteCoreId,
    String? remotePeerId,
  ) async {
    RTCSession rtcSession = await singleWebRTCConnection.createSession(
      connectionId,
      remoteCoreId,
      remotePeerId,
    );
    connections[connectionId] = rtcSession;

    rtcSession.onRTCSessionConnected = (rtc) {
      onRTCSessionConnected?.call(rtc);
    };
    connections[connectionId] = rtcSession;
    liveSessions.adopt(
      connectionId: connectionId,
      remoteCoreId: remoteCoreId,
      createdAtMs: rtcSession.timeStamp,
    );
    onNewRTCSessionCreated?.call(rtcSession);
    _setRemotePeerId(connectionId, remotePeerId);
    return rtcSession;
  }

  // for preventing exception, always who has bigger coreId initiates the offer or starts the session
  Future<RTCSession> _initiateSession(
    String remoteCoreId /*, String selfCoreId*/,
  ) async {
    RTCSession rtcSession = await _getConnection(
      generateConnectionId(),
      remoteCoreId,
      null,
    );

    selfCoreId ??= await accountInfoRepo.getUserAddress();
    final self = selfCoreId;
    final choice = core.SessionChoice(
      clock: const core.SystemClock(),
      selfCoreId: self ?? '',
    );
    if (self == null ||
        choice.shouldStartOffer(selfCoreId: self, remoteCoreId: remoteCoreId)) {
      singleWebRTCConnection.startSession(rtcSession);
    } else {
      // Smaller id asks the larger id to start the offer.
      await singleWebRTCConnection.initiateSession(rtcSession);
    }

    return rtcSession;
  }

  Future<void> onRequestReceived(
      Map<String, dynamic> mapData, String remoteCoreId, String remotePeerId) async {
    Map<String, dynamic> data = mapData[DATA] as Map<String, dynamic>;
    AppLog.write('rtc-request', {'type': mapData['type']});

    switch (mapData['type']) {
      case initiate:
        {
          final connectionId = mapData[CONNECTION_ID] as String;
          if (!core.isNumericConnectionId(connectionId)) {
            return;
          }
          selfCoreId ??= await accountInfoRepo.getUserAddress();
          final action = _actionFor(
            type: 'initiate',
            remoteCoreId: remoteCoreId,
            incomingConnectionId: connectionId,
          );
          if (action == core.LiveSignalAction.ignore) {
            return;
          }
          if (action == core.LiveSignalAction.keepAndOffer) {
            final existing = getLatestRemoteConnections(remoteCoreId);
            if (existing != null) {
              await singleWebRTCConnection.startSession(existing);
            }
            return;
          }
          RTCSession rtcSession = await _getConnection(
            connectionId,
            remoteCoreId,
            remotePeerId,
          );
          await singleWebRTCConnection.startSession(rtcSession);
        }
        break;
      case offer:
        {
          final connectionId = mapData[CONNECTION_ID] as String;
          if (!core.isNumericConnectionId(connectionId)) {
            return;
          }

          selfCoreId ??= await accountInfoRepo.getUserAddress();
          final action = _actionFor(
            type: 'offer',
            remoteCoreId: remoteCoreId,
            incomingConnectionId: connectionId,
          );
          if (action == core.LiveSignalAction.ignore) {
            return;
          }

          RTCSession rtcSession = await _getConnection(
            connectionId,
            remoteCoreId,
            remotePeerId,
          );
          Map<String, dynamic> description = data[DATA_DESCRIPTION] as Map<String, dynamic>;

          await singleWebRTCConnection.onOfferReceived(rtcSession, description);
        }
        break;
      case answer:
        {
          final String connectionId = mapData[CONNECTION_ID] as String;
          if (!core.isNumericConnectionId(connectionId)) {
            return;
          }
          selfCoreId ??= await accountInfoRepo.getUserAddress();
          final action = _actionFor(
            type: 'answer',
            remoteCoreId: remoteCoreId,
            incomingConnectionId: connectionId,
          );
          if (action == core.LiveSignalAction.ignore) {
            return;
          }

          RTCSession rtcSession = await _getConnection(
            connectionId,
            remoteCoreId,
            remotePeerId,
          );
          var description = data[DATA_DESCRIPTION];
          await singleWebRTCConnection.onAnswerReceived(
              rtcSession, description as Map<String, dynamic>);
        }
        break;
      case candidate:
        {
          final String connectionId = mapData[CONNECTION_ID] as String;
          if (!core.isNumericConnectionId(connectionId)) {
            return;
          }
          selfCoreId ??= await accountInfoRepo.getUserAddress();
          final action = _actionFor(
            type: 'candidate',
            remoteCoreId: remoteCoreId,
            incomingConnectionId: connectionId,
          );
          if (action == core.LiveSignalAction.ignore) {
            return;
          }

          RTCSession rtcSession = await _getConnection(
            connectionId,
            remoteCoreId,
            remotePeerId,
          );
          var candidateMap = data[candidate];
          await singleWebRTCConnection.onCandidateReceived(
              rtcSession, candidateMap as Map<String, dynamic>);
        }
        break;
    }
  }

  core.LiveSignalAction _actionFor({
    required String type,
    required String remoteCoreId,
    required String incomingConnectionId,
  }) {
    final self = selfCoreId;
    if (self == null) {
      return core.LiveSignalAction.adoptAndApply;
    }
    final existing = getLatestRemoteConnections(remoteCoreId);
    final slot = liveSessions.latestFor(remoteCoreId);
    if (slot != null && existing != null) {
      slot.failed = existing.rtcSessionStatus == RTCSessionStatus.failed;
      slot.offerStarted = existing.offerStarted ||
          existing.rtcSessionStatus != RTCSessionStatus.none;
    }
    return liveSessions.actionFor(
      type: type,
      selfCoreId: self,
      remoteCoreId: remoteCoreId,
      incomingConnectionId: incomingConnectionId,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}
