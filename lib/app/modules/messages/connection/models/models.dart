import 'dart:typed_data';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:heyo/app/modules/messages/utils/chat_Id_generator.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

class RemotePeer {
  String remoteCoreId;
  String? remotePeerId;

  RemotePeer({required this.remoteCoreId, required this.remotePeerId});
}

int _connectionIdSequence = 0;

ConnectionId generateConnectionId() {
  _connectionIdSequence += 1;
  // Old peers still int.parse this id, so it stays numeric.
  return '${DateTime.now().millisecondsSinceEpoch}$_connectionIdSequence';
}

ChatId generateChatId() {
  return ChatIdGenerator.generate();
}

typedef ConnectionId = String;
typedef ChatId = String;

extension RTCInfo on ConnectionId {
  int getTimeStamp() {
    return int.tryParse(this) ?? 0;
  }
}

enum RTCSessionStatus { none, connecting, failed, connected }

class RTCSession {
  RTCSession({
    required this.connectionId,
    required this.remotePeer,
    required this.onConnectionFailed,
  }) {
    // Stale checks use local creation time. The id is only a numeric token.
    timeStamp = DateTime.now().millisecondsSinceEpoch;
  }

  late int timeStamp;
  Function(ConnectionId, String) onConnectionFailed;

  ConnectionId connectionId;
  RemotePeer remotePeer;
  MediaStream? stream;
  RTCPeerConnection? _pc;
  bool isDataChannelConnectionAvailable = false;
  Function(RTCDataChannelMessage)? onDataChannelMessage;
  Function(RTCDataChannel)? onDataChannel;

  set pc(RTCPeerConnection? value) {
    _pc = value;
    init();
  }

  RTCPeerConnection? get pc => _pc;

  RTCDataChannel? dc;
  final bool isAudioCall = false;
  final List<RTCIceCandidate> remoteCandidates = [];
  RTCSessionStatus rtcSessionStatus = RTCSessionStatus.none;
  bool offerStarted = false;
  Function(RTCSessionStatus)? onNewRTCSessionStatus;
  Function(RTCSession)? onRTCSessionConnected;

  void send(String text) {
    if (rtcSessionStatus == RTCSessionStatus.failed) {
      throw StateError('session is closed');
    }
    final channel = dc;
    if (channel == null) {
      throw StateError('data channel is not open');
    }
    channel.send(RTCDataChannelMessage(text));
  }

  void sendBinary(Uint8List bytes) {
    if (rtcSessionStatus == RTCSessionStatus.failed) {
      throw StateError('session is closed');
    }
    final channel = dc;
    if (channel == null) {
      throw StateError('data channel is not open');
    }
    channel.send(RTCDataChannelMessage.fromBinary(bytes));
  }

  void init() {
    pc!.onIceConnectionState = (RTCIceConnectionState state) {
      AppLog.write('ice-connection-state', {'state': state.name});
      if (state == RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
        rtcSessionStatus = RTCSessionStatus.failed;
        onConnectionFailed.call(connectionId, remotePeer.remoteCoreId);
        onNewRTCSessionStatus?.call(rtcSessionStatus);
      }
    };
    pc!.onConnectionState = (state) {
      _applyConnectionStateChanged(state);
      AppLog.write('peer-connection-state', {'remoteCoreId': remotePeer.remoteCoreId, 'state': state.name});
    };
    pc!.onSignalingState = (RTCSignalingState state) {
      AppLog.write('signaling-state', {'remoteCoreId': remotePeer.remoteCoreId, 'state': state.name});
      if (isConnectionStable()) {
        _setPeerCandidates();
      }
    };

    pc!.onDataChannel = (channel) {
      AppLog.write('data-channel-added', {'remoteCoreId': remotePeer.remoteCoreId});
      _addDataChannel(channel);
    };
  }

  void _applyConnectionStateChanged(RTCPeerConnectionState state) {
    if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
      rtcSessionStatus = RTCSessionStatus.connected;
      onRTCSessionConnected?.call(this);
    } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnecting) {
      rtcSessionStatus = RTCSessionStatus.connecting;
    } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
      rtcSessionStatus = RTCSessionStatus.failed;
      onConnectionFailed.call(connectionId, remotePeer.remoteCoreId);
    } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
      rtcSessionStatus = RTCSessionStatus.failed;
      onConnectionFailed.call(connectionId, remotePeer.remoteCoreId);
    }

    AppLog.write('session-state', {'state': state.name, 'status': rtcSessionStatus.name, 'connectionId': connectionId});

    isDataChannelConnectionAvailable =
        (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected);

    onNewRTCSessionStatus?.call(rtcSessionStatus);
  }

  void _addDataChannel(RTCDataChannel channel) {
    channel.onDataChannelState = (state) {};
    channel.onDataChannelState = (e) {};
    channel.onMessage = (RTCDataChannelMessage data) {
      onDataChannelMessage?.call(data);
    };
    dc = channel;
    onDataChannel?.call(dc!);
  }

  Future<void> createDataChannel({label = 'fileTransfer'}) async {
    RTCDataChannelInit dataChannelDict = RTCDataChannelInit()..maxRetransmits = 30;
    RTCDataChannel channel = await pc!.createDataChannel(label as String, dataChannelDict);
    dc = channel;
    _addDataChannel(channel);
  }

  bool isConnectionStable() => (pc?.signalingState == RTCSignalingState.RTCSignalingStateStable);

  Future<void> _setPeerCandidates() async {
    if (remoteCandidates.isNotEmpty) {
      List<RTCIceCandidate> candidates = List.unmodifiable(remoteCandidates);
      for (var candidate in candidates) {
        await pc!.addCandidate(candidate);
      }
      remoteCandidates.clear();
    }
  }

  void dispose() {
    onNewRTCSessionStatus = null;
    dc = null;
    _pc?.dispose();
  }
}
