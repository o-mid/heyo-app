import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const chatId = 'chat-1';
  const selfId = 'self-core';
  const peerId = 'peer-core';

  test('logout clears messages and outbox so the next account cannot see them',
      () async {
    final db = await openMemoryDb(
      'logout-${DateTime.now().microsecondsSinceEpoch}',
    );
    final store = MessageStore(db);
    final chats = ChatDirectory();
    final outbox = OutboxStore(db);
    final session = AccountMessageSession(
      messages: store,
      chats: chats,
      outbox: outbox,
    );
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({peerId: FakeDataChannel()}),
      outbox: outbox,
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
    await handler.sendLocalMessage(
      message: textMessage(id: 'm1', chatId: chatId, text: 'secret'),
      chatId: chatId,
      remoteCoreIds: [selfId, peerId],
      chatName: 'Peer',
    );

    expect(await store.getMessages(chatId), isNotEmpty);
    expect(await outbox.pendingForChat(chatId), isNotEmpty);
    expect(await chats.getChat(chatId), isNotNull);

    await session.logout();

    expect(session.loggedIn, isFalse);
    expect(await store.getMessages(chatId), isEmpty);
    expect(await outbox.pendingForChat(chatId), isEmpty);
    expect(await chats.getChat(chatId), isNull);
    expect(await chats.getAllChats(), isEmpty);

    final nextStore = MessageStore(db);
    final nextOutbox = OutboxStore(db);
    expect(await nextStore.getMessages(chatId), isEmpty);
    expect(await nextOutbox.pendingForChat(chatId), isEmpty);
  });
}
