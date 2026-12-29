// ignore_for_file: require_trailing_commas

import 'dart:typed_data';

import 'package:heyo/app/modules/messages/connection/connection_data_handler.dart';
import 'package:heyo/app/modules/messages/connection/data/app_data_sender.dart';
import 'package:heyo/app/modules/messages/connection/data/data_channel_messaging_connection.dart';
import 'package:heyo/app/modules/messages/connection/domain/messaging_connections_models.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';
import 'package:messaging_core/messaging_core.dart' as core;

class ReceivedMessageDataProcessor {
  ReceivedMessageDataProcessor({
    required this.dataChannelMessagingConnection,
    required this.dataHandler,
  }) {
    _init();
  }

  void _init() {
    dataChannelMessagingConnection.getMessageStream().listen((event) async {
      AppLog.write('receive', {'path': 'data-channel'});
      onDataReceived(event);
    });
  }

  final DataChannelMessagingConnection dataChannelMessagingConnection;
  final DataHandler dataHandler;

  Future<void> onDataReceived(
    MessagingConnectionReceivedData messagingConnectionReceivedData,
  ) async {
    final binary = messagingConnectionReceivedData.binary;
    if (binary != null) {
      await _onBinary(
        remoteCoreId: messagingConnectionReceivedData.remoteCoreId,
        bytes: binary,
      );
      return;
    }
    final receivedJson = messagingConnectionReceivedData.receivedJson;
    if (receivedJson == null) {
      AppLog.write('drop', {'reason': 'empty payload'});
      return;
    }
    final sender = AppDataSender(dataChannelMessagingConnection);
    final result = await dataHandler.handleIncoming(
      remoteCoreId: messagingConnectionReceivedData.remoteCoreId,
      receivedJson: receivedJson,
      sender: sender,
    );
    if (result.dropped) {
      AppLog.write('drop', {'reason': result.dropReason ?? 'dropped'});
    }
  }

  Future<void> _onBinary({
    required String remoteCoreId,
    required List<int> bytes,
  }) async {
    final frame = core.BinaryFrame.tryParse(bytes);
    if (frame == null) {
      AppLog.write('drop', {'reason': 'bad binary'});
      return;
    }
    if (frame.isAck) {
      dataChannelMessagingConnection.completeAck(
        remoteCoreId: remoteCoreId,
        chunkStart: frame.acknowledgeChunk,
      );
      return;
    }
    final ack = await dataHandler.handleIncomingBinary(
      remoteCoreId: remoteCoreId,
      bytes: bytes,
    );
    if (ack != null) {
      await dataChannelMessagingConnection.sendBinary(
        remoteCoreId: remoteCoreId,
        bytes: Uint8List.fromList(ack),
      );
    }
  }
}
