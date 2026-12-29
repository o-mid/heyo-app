import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MessageStore store;
  late ChatDirectory chats;
  late FakeClock clock;
  late FakeDataChannel channel;
  late IncomingMessageHandler handler;

  const selfId = 'self-core';
  const peerId = 'peer-core';
  const otherId = 'other-core';
  const chatId = 'chat-1';

  setUp(() async {
    final db =
        await openMemoryDb('handler-${DateTime.now().microsecondsSinceEpoch}');
    store = MessageStore(db);
    chats = ChatDirectory();
    clock = FakeClock(DateTime.utc(2024, 6, 1));
    channel = FakeDataChannel();
    handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: clock,
      sender: ChannelSender({peerId: channel, otherId: FakeDataChannel()}),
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
  });

  test('saving a received message stores it as not from me and confirms',
      () async {
    final incoming = textMessage(
      id: 'in-1',
      chatId: chatId,
      isFromMe: true,
      senderAvatar: 'ignored',
      text: 'from peer',
    );

    final result = await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.message,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: incoming.toJson(),
      ),
    );

    final stored = await store.getMessageById(messageId: 'in-1', chatId: chatId);
    expect(stored, isNotNull);
    expect(stored!.isFromMe, isFalse);
    expect(stored.status, MessageStatus.delivered);
    expect(stored.senderAvatar, peerId);
    expect(result.confirmJson, isNotNull);
    expect(channel.sent, hasLength(1));
  });

  test('duplicate receive does not overwrite a stored message', () async {
    await store.createMessage(
      message: textMessage(
        id: 'dup',
        chatId: chatId,
        isFromMe: true,
        text: 'original local',
        status: MessageStatus.sending,
      ),
      chatId: chatId,
    );

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.message,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: textMessage(
          id: 'dup',
          chatId: chatId,
          isFromMe: false,
          text: 'peer copy',
        ).toJson(),
      ),
    );

    final stored = await store.getMessageById(messageId: 'dup', chatId: chatId);
    expect((stored as TextMessageModel).text, 'original local');
    expect(stored.isFromMe, isTrue);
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

  test('connected peer cannot write into a chatId it does not belong to',
      () async {
    const foreignChat = 'someone-elses-chat';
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

  test('first group delivered confirm leaves the message sending', () async {
    const groupId = 'group-1';
    await chats.addChat(
      ChatRecord(
        id: groupId,
        name: 'Group',
        isGroupChat: true,
        participants: [
          ChatParticipant(coreId: selfId, chatId: groupId),
          ChatParticipant(coreId: peerId, chatId: groupId),
          ChatParticipant(coreId: otherId, chatId: groupId),
        ],
      ),
    );
    await store.createMessage(
      message: textMessage(
        id: 'g1',
        chatId: groupId,
        isFromMe: true,
        status: MessageStatus.sending,
      ),
      chatId: groupId,
    );

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: groupId,
        remoteCoreIds: [selfId, peerId, otherId],
        message: ConfirmMessageModel(
          messageId: 'g1',
          status: ConfirmMessageStatus.delivered,
        ).toJson(),
      ),
    );

    final stored =
        await store.getMessageById(messageId: 'g1', chatId: groupId);
    expect(stored!.status, MessageStatus.sending);
  });

  test('incoming reactions merge with reactions already on the message',
      () async {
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
  });

  test('deletes stay in the outbox for resend', () async {
    await store.createMessage(
      message: textMessage(
        id: 'd1',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );

    await handler.deleteForEveryone(
      chatId: chatId,
      messageIds: ['d1'],
      remoteCoreIds: [selfId, peerId],
      chatName: 'Peer',
    );

    expect(await store.getMessages(chatId), isEmpty);
    final pending = await handler.pendingOutbox(chatId);
    expect(pending, isNotEmpty);
    expect(channel.sent, hasLength(1));
  });

  test('a read confirm marks earlier delivered messages from me as read',
      () async {
    await store.createMessage(
      message: textMessage(
        id: 'a',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
        timestamp: DateTime.utc(2024, 1, 1),
      ),
      chatId: chatId,
    );
    await store.createMessage(
      message: textMessage(
        id: 'b',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
        timestamp: DateTime.utc(2024, 1, 2),
      ),
      chatId: chatId,
    );

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: ConfirmMessageModel(
          messageId: 'b',
          status: ConfirmMessageStatus.read,
        ).toJson(),
      ),
    );

    final messages = await store.getMessages(chatId);
    expect(messages.map((m) => m.status), [
      MessageStatus.read,
      MessageStatus.read,
    ]);
  });
}
