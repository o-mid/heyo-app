import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MessageStore store;
  late ChatDirectory chats;
  late IncomingMessageHandler handler;
  late FakeDataChannel channel;

  const selfId = 'self-core';
  const peerId = 'peer-core';
  const chatId = 'chat-1';

  setUp(() async {
    final db =
        await openMemoryDb('p3-outbox-${DateTime.now().microsecondsSinceEpoch}');
    store = MessageStore(db);
    chats = ChatDirectory();
    channel = FakeDataChannel();
    handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({peerId: channel}),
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

  test('delete for everyone stays in the outbox until the peer confirms',
      () async {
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
    expect(pending.first.kind, OutboxKind.delete);
    expect(pending.first.recipientId, peerId);
    expect(pending.first.messageId, 'd1');

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: ConfirmMessageModel(
          messageId: 'd1',
          status: ConfirmMessageStatus.delivered,
          kind: 'delete',
          operationId: 'd1',
        ).toJson(),
      ),
    );

    expect(await handler.pendingOutbox(chatId), isEmpty);
  });

  test('reaction update stays in the outbox until the peer confirms', () async {
    final message = textMessage(
      id: 'r1',
      chatId: chatId,
      isFromMe: true,
      status: MessageStatus.delivered,
    );
    await store.createMessage(message: message, chatId: chatId);

    await handler.toggleReaction(
      message: message,
      emoji: '👍',
      chatId: chatId,
      remoteCoreIds: [selfId, peerId],
      chatName: 'Peer',
    );

    final pending = await handler.pendingOutbox(chatId);
    expect(pending, isNotEmpty);
    expect(pending.first.kind, OutboxKind.reaction);
    expect(pending.first.messageId, 'r1');

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: ConfirmMessageModel(
          messageId: 'r1',
          status: ConfirmMessageStatus.delivered,
          kind: 'reaction',
          operationId: pending.first.operationId,
        ).toJson(),
      ),
    );

    expect(await handler.pendingOutbox(chatId), isEmpty);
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

  test('bad payload is dropped and stored messages stay put', () async {
    await store.createMessage(
      message: textMessage(id: 'keep', chatId: chatId),
      chatId: chatId,
    );

    final result = await handler.handleRaw(
      remoteCoreId: peerId,
      raw: '{not json',
    );

    expect(result.dropped, isTrue);
    expect(
      await store.getMessageById(messageId: 'keep', chatId: chatId),
      isNotNull,
    );
  });
}
