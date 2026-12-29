import 'dart:typed_data';
import 'package:heyo/app/modules/messages/connection/connection_data_handler.dart';
import 'package:messaging_core/messaging_core.dart' as core;
import 'package:heyo/app/modules/messages/connection/connection_repo.dart';
import 'package:heyo/app/modules/messages/connection/data/data_channel_messaging_connection.dart';
import 'package:heyo/app/modules/messages/connection/domain/messaging_connections_models.dart';
import 'package:heyo/app/modules/messages/connection/models/models.dart';
import 'models/data_channel_message_model.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

class RTCMessagingConnectionRepository extends ConnectionRepository {
  RTCMessagingConnectionRepository({
    required this.dataHandler,
    required this.dataChannelMessagingConnection,
  });

  String currentRemoteId = "";
  final DataHandler dataHandler;
  final DataChannelMessagingConnection dataChannelMessagingConnection;

  @override
  Future<void> sendTextMessage({
    required String text,
    required List<String> remoteCoreIds,
    required MessageConnectionType messageConnectionType,
  }) async {
    final selfCoreId = await dataHandler.getSelfCoreId();
    final recipients = core.recipientsForSend(remoteCoreIds, selfCoreId);

    for (final remoteId in recipients) {
      await _sendTextMessage(
        text,
        remoteId,
      );
    }
  }

  Future<void> _sendTextMessage(
    String text,
    String remoteCoreId,
  ) async {
    try {
      await dataChannelMessagingConnection.sendMessage(
        DataChannelConnectionSendData(
          remoteCoreId: remoteCoreId,
          message: text,
        ),
      );
    } catch (e) {
      AppLog.write('rtc-send-failed', {'remoteCoreId': remoteCoreId, 'errorType': e.runtimeType.toString()});
    }
  }

  @override
  Future<void> sendBinaryMessage({
    required Uint8List binary,
    required List<String> remoteCoreIds,
  }) async {
    final selfCoreId = await dataHandler.getSelfCoreId();
    final recipients = core.recipientsForSend(remoteCoreIds, selfCoreId);
    final frame = core.BinaryFrame.tryParse(binary);
    for (final remoteId in recipients) {
      await _sendBinaryWithRetry(
        remoteCoreId: remoteId,
        bytes: binary,
        chunkStart: frame?.chunkStart ?? 0,
      );
    }
  }

  Future<void> sendBinaryFile({
    required List<int> bytes,
    required String filename,
    required Map<String, dynamic> meta,
    required List<String> remoteCoreIds,
  }) async {
    final frames = core.splitBinaryFile(
      bytes: bytes,
      filename: filename,
      meta: meta,
    );
    for (final frame in frames) {
      await sendBinaryMessage(
        binary: frame.encode(),
        remoteCoreIds: remoteCoreIds,
      );
    }
  }

  Future<void> _sendBinaryWithRetry({
    required String remoteCoreId,
    required Uint8List bytes,
    required int chunkStart,
  }) async {
    Object? lastError;
    final sent = await core.sendBinaryChunkWithRetry(
      send: () => dataChannelMessagingConnection.sendBinary(
        remoteCoreId: remoteCoreId,
        bytes: bytes,
      ),
      waitForAck: () => dataChannelMessagingConnection.waitForAck(
        remoteCoreId: remoteCoreId,
        chunkStart: chunkStart,
      ),
      onRetry: (attempt, error) {
        lastError = error;
        AppLog.write('rtc-binary-retry', {
          'remoteCoreId': remoteCoreId,
          'attempt': attempt,
          'errorType': error.runtimeType.toString(),
        });
      },
    );
    if (!sent) {
      AppLog.write('rtc-binary-failed', {
        'remoteCoreId': remoteCoreId,
        'errorType': lastError?.runtimeType.toString() ?? 'unknown',
      });
    }
  }

  Future<void> _observeMessagingStatus(RTCSession rtcSession) async {
    await _applyConnectionStatus(rtcSession.rtcSessionStatus, rtcSession.remotePeer.remoteCoreId);

    AppLog.write('rtc-observe-status', {'status': rtcSession.rtcSessionStatus.name, 'connectionId': rtcSession.connectionId});
    rtcSession.onNewRTCSessionStatus = (status) async {
      await _applyConnectionStatus(status, rtcSession.remotePeer.remoteCoreId);
    };
  }

  Future<void> _applyConnectionStatus(RTCSessionStatus status, String remoteCoreId) async {
    if (currentRemoteId != remoteCoreId) {
      return;
    }
    switch (status) {
      case RTCSessionStatus.connected:
        {
          connectivityStatus.value = ConnectivityStatus.justConnected;
          AppLog.write('rtc-just-connected');
          //await setConnectivityOnline();
          break;
        }
      case RTCSessionStatus.none:
        {
          connectivityStatus.value = ConnectivityStatus.connecting;
          break;
        }
      case RTCSessionStatus.connecting:
        {
          connectivityStatus.value = ConnectivityStatus.connecting;
          break;
        }
      case RTCSessionStatus.failed:
        {
          connectivityStatus.value = ConnectivityStatus.connectionLost;
          break;
        }
    }
  }

  @override
  Future<void> initConnection(
    MessageConnectionType messageConnectionType,
    List<String> remoteCoreIds,
  ) async {
    final isGroupChat = remoteCoreIds.length > 1;
    final selfCoreId = await dataHandler.getSelfCoreId();
    final targets = List<String>.from(remoteCoreIds);
    if (!targets.contains(selfCoreId)) {
      targets.add(selfCoreId);
    }

    for (final remoteId in targets) {
      if (remoteId != selfCoreId) {
        await _initMessagingConnection(
          remoteId,
        );
      }
    }
  }

  Future<void> _initMessagingConnection(
    String remoteId,
  ) async {
    try {
      AppLog.write('rtc-init-connection', {'remoteId': remoteId});
      dataChannelMessagingConnection.init(
        WebRTCConnectionInitData(
          remoteId: remoteId,
        ),
      );
    } catch (e) {
      AppLog.write('rtc-init-failed', {'remoteId': remoteId, 'errorType': e.runtimeType.toString()});
    }
  }
}
