import 'package:heyo/app/modules/messages/connection/data/data_channel_messaging_connection.dart';
import 'package:heyo/app/modules/messages/connection/domain/messaging_connections_models.dart';
import 'package:messaging_core/messaging_core.dart';

class AppDataSender implements DataSender {
  AppDataSender(this._connection);

  final DataChannelMessagingConnection _connection;

  @override
  Future<void> send({
    required String remoteCoreId,
    required String payload,
  }) {
    return _connection.sendMessage(
      DataChannelConnectionSendData(
        remoteCoreId: remoteCoreId,
        message: payload,
      ),
    );
  }
}
