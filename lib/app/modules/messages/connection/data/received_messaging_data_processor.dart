// ignore_for_file: require_trailing_commas

import 'package:heyo/app/modules/messages/connection/connection_data_handler.dart';
import 'package:heyo/app/modules/messages/connection/data/app_data_sender.dart';
import 'package:heyo/app/modules/messages/connection/data/data_channel_messaging_connection.dart';
import 'package:heyo/app/modules/messages/connection/domain/messaging_connections_models.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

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
    final sender = AppDataSender(dataChannelMessagingConnection);
    final result = await dataHandler.handleIncoming(
      remoteCoreId: messagingConnectionReceivedData.remoteCoreId,
      receivedJson: messagingConnectionReceivedData.receivedJson,
      sender: sender,
    );
    if (result.dropped) {
      AppLog.write('drop', {'reason': result.dropReason ?? 'dropped'});
    }
  }
}
