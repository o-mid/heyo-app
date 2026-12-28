import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MessageStore store;
  late ChatDirectory chats;
  late IncomingMessageHandler handler;

  const selfId = 'self-core';
  const peerId = 'peer-core';
  const otherId = 'other-core';
  const chatId = 'chat-1';
  const foreignChat = 'someone-elses-chat';

  setUp(() async {
    final db =
        await openMemoryDb('p3-member-${DateTime.now().microsecondsSinceEpoch}');
    store = MessageStore(db);
    chats = ChatDirectory();
    handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({peerId: FakeDataChannel(), otherId: FakeDataChannel()}),
    );
    await chats.addChat(
      ChatRecord(
        id: chatId,
        name: 'Peer',
        participants: [
          ChatParticipant(coreId: selfId, chatId: chatId),
          ChatParticipant(coreId: peerId, chatId: chatId),
        ],
      ),
    );
    await chats.addChat(
      ChatRecord(
        id: foreignChat,
        name: 'Foreign',
        participants: [
          ChatParticipant(coreId: selfId, chatId: foreignChat),
          ChatParticipant(coreId: otherId, chatId: foreignChat),
        ],
      ),
    );
  });

  test('peer cannot delete a message it did not send', () async {
    await store.createMessage(
      message: textMessage(
        id: 'mine',
        chatId: chatId,
        isFromMe: true,
        senderAvatar: '',
      ),
      chatId: chatId,
    );

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.delete,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: DeleteMessageModel(messageIds: ['mine']).toJson(),
      ),
    );

    expect(
      await store.getMessageById(messageId: 'mine', chatId: chatId),
      isNotNull,
    );
  });

  test('peer can delete only its own message', () async {
    await store.createMessage(
      message: textMessage(
        id: 'theirs',
        chatId: chatId,
        isFromMe: false,
        senderAvatar: peerId,
      ),
      chatId: chatId,
    );

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.delete,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: DeleteMessageModel(messageIds: ['theirs']).toJson(),
      ),
    );

    expect(
      await store.getMessageById(messageId: 'theirs', chatId: chatId),
      isNull,
    );
  });

  test('peer cannot delete or write into a chatId it does not belong to',
      () async {
    await store.createMessage(
      message: textMessage(id: 'secret', chatId: foreignChat, isFromMe: true),
      chatId: foreignChat,
    );

    final result = await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.delete,
        chatId: foreignChat,
        remoteCoreIds: [selfId, otherId],
        message: DeleteMessageModel(messageIds: ['secret']).toJson(),
      ),
    );

    expect(result.dropped, isTrue);
    expect(
      await store.getMessageById(messageId: 'secret', chatId: foreignChat),
      isNotNull,
    );
  });
}
