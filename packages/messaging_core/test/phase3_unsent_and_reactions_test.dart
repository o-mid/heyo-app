import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('getUnsentMessages selects only own sending or failed messages',
      () async {
    final db =
        await openMemoryDb('p3-unsent-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);

    await store.createMessage(
      message: textMessage(
        id: 'mine-sending',
        chatId: 'c1',
        isFromMe: true,
        status: MessageStatus.sending,
      ),
      chatId: 'c1',
    );
    await store.createMessage(
      message: textMessage(
        id: 'mine-failed',
        chatId: 'c1',
        isFromMe: true,
        status: MessageStatus.failed,
      ),
      chatId: 'c1',
    );
    await store.createMessage(
      message: textMessage(
        id: 'theirs-failed',
        chatId: 'c1',
        isFromMe: false,
        status: MessageStatus.failed,
      ),
      chatId: 'c1',
    );

    final unsent = await store.getUnsentMessages('c1');
    expect(
      unsent.map((m) => m!.messageId).toSet(),
      {'mine-sending', 'mine-failed'},
    );
  });

  test('incoming reactions merge with reactions already on the message',
      () async {
    final db = await openMemoryDb(
        'p3-react-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);
    final chats = ChatDirectory();
    const selfId = 'self-core';
    const peerId = 'peer-core';
    const chatId = 'chat-1';
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({peerId: FakeDataChannel()}),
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
    await store.createMessage(
      message: textMessage(
        id: 'r1',
        chatId: chatId,
        isFromMe: true,
        reactions: {
          '👍': ReactionModel(users: [selfId], isReactedByMe: true),
        },
      ),
      chatId: chatId,
    );

    final incoming = textMessage(
      id: 'r1',
      chatId: chatId,
      isFromMe: false,
      reactions: {
        '🔥': ReactionModel(users: [peerId], isReactedByMe: false),
      },
    );

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.update,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: UpdateMessageModel(message: incoming).toJson(),
      ),
    );

    final stored = await store.getMessageById(messageId: 'r1', chatId: chatId);
    expect(stored!.reactions.containsKey('👍'), isTrue);
    expect(stored.reactions.containsKey('🔥'), isTrue);
    expect(stored.reactions['👍']!.users, [selfId]);
    expect(stored.reactions['🔥']!.users, [peerId]);
  });
}
