import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:heyo/app/modules/connection/domain/connection_contractor.dart';
import 'package:heyo/app/modules/connection/domain/connection_models.dart';
import 'package:heyo/app/modules/messages/connection/models/models.dart';
import 'package:heyo/app/modules/messages/connection/multiple_connections.dart';
import 'package:heyo/app/modules/messages/connection/single_webrtc_connection.dart';
import 'package:heyo/app/modules/messages/connection/web_rtc_connection_manager.dart';
import 'package:heyo/app/modules/shared/data/models/account_types.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';

void main() {
  const smallId = 'aaa-core';
  const largeId = 'zzz-core';

  Future<_Peer> openPeer(String selfId) async {
    final contractor = _FakeContractor();
    final webrtc = _FakeWebRtc(contractor);
    final handler = MultipleConnectionHandler(
      singleWebRTCConnection: webrtc,
      connectionContractor: contractor,
      accountInfoRepo: _FakeAccount(selfId),
    );
    handler.selfCoreId = selfId;
    return _Peer(handler: handler, webrtc: webrtc, contractor: contractor);
  }

  test('both sides opening at once keep the larger id session', () async {
    final small = await openPeer(smallId);
    final large = await openPeer(largeId);

    final smallSession = await small.handler.getConnection(largeId);
    final largeSession = await large.handler.getConnection(smallId);
    await Future<void>.delayed(Duration.zero);

    await large.handler.onRequestReceived(
      {
        'type': 'initiate',
        'connection_id': smallSession.connectionId,
        'data': <String, dynamic>{},
      },
      smallId,
      'peer-small',
    );
    await small.handler.onRequestReceived(
      {
        'type': 'offer',
        'connection_id': largeSession.connectionId,
        'data': {
          'description': {'sdp': 'offer', 'type': 'offer'},
        },
      },
      largeId,
      'peer-large',
    );

    expect(large.handler.connections.keys, [largeSession.connectionId]);
    expect(small.handler.getLatestRemoteConnections(largeId)!.connectionId,
        largeSession.connectionId);
    expect(large.webrtc.offers, isNotEmpty);
    expect(small.webrtc.answers, isNotEmpty);
  });

  test('a delayed stale answer does not replace the live session', () async {
    final small = await openPeer(smallId);
    final live = await small.handler.getConnection(largeId);
    await small.handler.onRequestReceived(
      {
        'type': 'offer',
        'connection_id': '9001',
        'data': {
          'description': {'sdp': 'offer', 'type': 'offer'},
        },
      },
      largeId,
      'peer-large',
    );
    final current = small.handler.getLatestRemoteConnections(largeId)!;
    expect(current.connectionId, '9001');

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await small.handler.onRequestReceived(
      {
        'type': 'answer',
        'connection_id': live.connectionId,
        'data': {
          'description': {'sdp': 'answer', 'type': 'answer'},
        },
      },
      largeId,
      'peer-large',
    );

    expect(
      small.handler.getLatestRemoteConnections(largeId)!.connectionId,
      '9001',
    );
    expect(small.webrtc.appliedAnswers, isEmpty);
  });

  test('a reordered candidate does not replace the live session', () async {
    final large = await openPeer(largeId);
    final live = await large.handler.getConnection(smallId);
    await large.handler.onRequestReceived(
      {
        'type': 'candidate',
        'connection_id': '8002',
        'data': {
          'candidate': {
            'candidate': 'cand',
            'sdpMid': '0',
            'sdpMLineIndex': 0,
          },
        },
      },
      smallId,
      'peer-small',
    );

    expect(
      large.handler.getLatestRemoteConnections(smallId)!.connectionId,
      live.connectionId,
    );
    expect(large.webrtc.appliedCandidates, isEmpty);
  });

  test('a failed session is removed and a later send opens a new one', () async {
    final peer = await openPeer(smallId);
    final first = await peer.handler.getConnection(largeId);
    first.rtcSessionStatus = RTCSessionStatus.failed;
    peer.handler.dropSession(first.connectionId);

    expect(peer.handler.connections.containsKey(first.connectionId), isFalse);
    expect(peer.handler.liveSessions.canSend(first.connectionId), isFalse);

    final next = await peer.handler.getConnection(largeId);
    expect(next.connectionId, isNot(first.connectionId));
    expect(peer.handler.connections.containsKey(first.connectionId), isFalse);
    expect(
      peer.handler.getLatestRemoteConnections(largeId)!.connectionId,
      next.connectionId,
    );
  });
}

class _Peer {
  _Peer({
    required this.handler,
    required this.webrtc,
    required this.contractor,
  });

  final MultipleConnectionHandler handler;
  final _FakeWebRtc webrtc;
  final _FakeContractor contractor;
}

class _FakeContractor extends ConnectionContractor {
  final _controller =
      StreamController<ConnectionRequestReceived>.broadcast();

  @override
  Stream<ConnectionRequestReceived> getMessageStream() => _controller.stream;

  @override
  Future<void> init() async {}

  @override
  Future<bool> sendMessage(String data, remote) async => true;

  @override
  void start() {}
}

class _FakeAccount extends AccountRepository {
  _FakeAccount(this.selfId);

  final String selfId;

  @override
  Future<AccountTypes?> accountType() async => AccountTypes.libP2P;

  @override
  Future<String?> getUserAddress() async => selfId;

  @override
  Future<bool> hasAccount() async => true;

  @override
  Stream<bool> onAccountStateChanged() => const Stream.empty();

  @override
  Future<void> logout() async {}

  @override
  Future<bool> saveAccountType(AccountTypes type) async => true;
}

class _FakeWebRtc extends SingleWebRTCConnection {
  _FakeWebRtc(ConnectionContractor contractor)
      : super(
          connectionContractor: contractor,
          webRTCConnectionManager: WebRTCConnectionManager(),
        );

  final offers = <String>[];
  final answers = <String>[];
  final appliedAnswers = <String>[];
  final appliedCandidates = <String>[];

  @override
  Future<RTCSession> createSession(
    ConnectionId connectionId,
    String remoteCoreId,
    String? remotePeer,
  ) async {
    return RTCSession(
      connectionId: connectionId,
      remotePeer: RemotePeer(remoteCoreId: remoteCoreId, remotePeerId: remotePeer),
      onConnectionFailed: (_, __) {},
    );
  }

  @override
  Future<bool> startSession(RTCSession rtcSession) async {
    rtcSession.offerStarted = true;
    offers.add(rtcSession.connectionId);
    return true;
  }

  @override
  Future<bool> initiateSession(RTCSession rtcSession) async => true;

  @override
  Future<void> onOfferReceived(
    RTCSession rtcSession,
    Map<String, dynamic> description,
  ) async {
    answers.add(rtcSession.connectionId);
  }

  @override
  Future<void> onAnswerReceived(
    RTCSession rtcSession,
    Map<String, dynamic> description,
  ) async {
    appliedAnswers.add(rtcSession.connectionId);
  }

  @override
  Future<void> onCandidateReceived(
    RTCSession rtcSession,
    Map<String, dynamic> candidateMap,
  ) async {
    appliedCandidates.add(rtcSession.connectionId);
  }
}
