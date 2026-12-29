import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:heyo/app/modules/messages/connection/domain/messaging_connection.dart';
import 'package:heyo/app/modules/messages/connection/domain/messaging_connections_models.dart';

import '../multiple_connections.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

class DataChannelMessagingConnection extends MessagingConnection {
  DataChannelMessagingConnection({required this.multipleConnectionHandler}) {
    _init();
  }

  final MultipleConnectionHandler multipleConnectionHandler;
  final JsonDecoder _decoder = const JsonDecoder();
  final StreamController<MessagingConnectionReceivedData> _receivedDataStreamController =
      StreamController<MessagingConnectionReceivedData>.broadcast();

  final StreamController<MessagingConnectionStatus> _connectionStatusStream =
      StreamController<MessagingConnectionStatus>.broadcast();
  final Map<String, Completer<void>> _ackWaiters = {};

  String _ackKey(String remoteCoreId, int chunkStart) => '$remoteCoreId:$chunkStart';

  void completeAck({required String remoteCoreId, required int chunkStart}) {
    final waiter = _ackWaiters.remove(_ackKey(remoteCoreId, chunkStart));
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
  }

  Future<void> waitForAck({
    required String remoteCoreId,
    required int chunkStart,
    Duration timeout = const Duration(seconds: 8),
  }) {
    final key = _ackKey(remoteCoreId, chunkStart);
    final waiter = Completer<void>();
    _ackWaiters[key] = waiter;
    return waiter.future.timeout(timeout, onTimeout: () {
      _ackWaiters.remove(key);
      throw TimeoutException('binary ack timeout');
    });
  }

  void _init() {
    multipleConnectionHandler.onNewRTCSessionCreated = (rtcSession) async {
      rtcSession.onDataChannel = (dataChannel) {
        AppLog.write('data-channel-open', {'connectionId': rtcSession.connectionId});
        dataChannel.onMessage = (data) async {
          if (data.isBinary) {
            _receivedDataStreamController.add(
              MessagingConnectionReceivedData(
                remoteCoreId: rtcSession.remotePeer.remoteCoreId,
                binary: data.binary,
              ),
            );
            return;
          }
          try {
            final decoded = _decoder.convert(data.text);
            if (decoded is! Map) {
              AppLog.write('drop', {'reason': 'bad json'});
              return;
            }
            _receivedDataStreamController.add(
              MessagingConnectionReceivedData(
                remoteCoreId: rtcSession.remotePeer.remoteCoreId,
                receivedJson: Map<String, dynamic>.from(decoded),
              ),
            );
          } catch (_) {
            AppLog.write('drop', {'reason': 'bad json'});
          }
        };
      };
    };
  }

  @override
  Stream<MessagingConnectionReceivedData> getMessageStream() {
    return _receivedDataStreamController.stream.asBroadcastStream();
  }

  @override
  void init(MessagingConnectionInitialData initialData) {
    multipleConnectionHandler.getConnection(
      initialData.remoteId,
    );
  }

  @override
  Future<void> sendMessage(MessagingConnectionSendData sendData) async {
    final data = sendData as DataChannelConnectionSendData;
    (await multipleConnectionHandler.getConnection(
      data.remoteCoreId,
    ))
        .send(sendData.message);
  }

  Future<void> sendBinary({
    required String remoteCoreId,
    required Uint8List bytes,
  }) async {
    (await multipleConnectionHandler.getConnection(remoteCoreId)).sendBinary(bytes);
  }

  @override
  Stream<MessagingConnectionStatus> getConnectionStatus() {
    return _connectionStatusStream.stream.asBroadcastStream();
  }
}
