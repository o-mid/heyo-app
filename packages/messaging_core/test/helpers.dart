import 'package:messaging_core/messaging_core.dart';
import 'package:sembast/sembast_memory.dart';

import 'fake_data_channel.dart';

export 'fake_clock.dart';
export 'fake_data_channel.dart';
export 'memory_sender.dart';

class ChannelSender implements DataSender {
  ChannelSender(this.channels);

  final Map<String, FakeDataChannel> channels;

  @override
  Future<void> send({
    required String remoteCoreId,
    required String payload,
  }) async {
    channels[remoteCoreId]?.send(payload);
  }
}

Future<Database> openMemoryDb(String name) {
  return databaseFactoryMemory.openDatabase(name);
}

TextMessageModel textMessage({
  required String id,
  required String chatId,
  String text = 'hello',
  bool isFromMe = true,
  MessageStatus status = MessageStatus.sending,
  DateTime? timestamp,
  String senderAvatar = 'self',
  Map<String, ReactionModel> reactions = const {},
}) {
  return TextMessageModel(
    text: text,
    messageId: id,
    chatId: chatId,
    timestamp: timestamp ?? DateTime.utc(2024, 1, 1, 12),
    senderName: isFromMe ? 'me' : 'peer',
    senderAvatar: senderAvatar,
    isFromMe: isFromMe,
    status: status,
    reactions: reactions,
  );
}

Map<String, dynamic> wrap({
  required MessageType type,
  required String chatId,
  required List<String> remoteCoreIds,
  required Map<String, dynamic> message,
  String chatName = 'chat',
}) {
  return WrappedMessageModel(
    dataChannelMessagetype: type,
    chatName: chatName,
    remoteCoreIds: List<String>.from(remoteCoreIds),
    chatId: chatId,
    message: message,
  ).toJson();
}
