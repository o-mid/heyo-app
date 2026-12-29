import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const selfId = 'aaa-core';
  const peerId = 'zzz-core';
  const chatId = 'chat-ab';

  test('an older reaction update does not undo a newer one', () async {
    final db =
        await openMemoryDb('rx-order-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);
    final chats = ChatDirectory();
    await chats.addChat(
      ChatRecord(
        id: chatId,
        name: 'AB',
        participants: [
          ChatParticipant(coreId: selfId, chatId: chatId),
          ChatParticipant(coreId: peerId, chatId: chatId),
        ],
      ),
    );
    await store.createMessage(
      message: textMessage(
        id: 'ord-1',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
    );

    final newer = textMessage(
      id: 'ord-1',
      chatId: chatId,
      isFromMe: false,
      senderAvatar: peerId,
      reactions: {
        '👍': ReactionModel(users: [peerId]),
        '🔥': ReactionModel(users: [peerId]),
      },
    );
    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: {
        ...wrap(
          type: MessageType.update,
          chatId: chatId,
          remoteCoreIds: [selfId, peerId],
          message: UpdateMessageModel(message: newer).toJson(),
        ),
        'operationId': 'ord-1-2',
        'operationSeq': 2,
      },
    );

    final older = textMessage(
      id: 'ord-1',
      chatId: chatId,
      isFromMe: false,
      senderAvatar: peerId,
      reactions: {
        '👍': ReactionModel(users: [peerId]),
      },
    );
    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: {
        ...wrap(
          type: MessageType.update,
          chatId: chatId,
          remoteCoreIds: [selfId, peerId],
          message: UpdateMessageModel(message: older).toJson(),
        ),
        'operationId': 'ord-1-1',
        'operationSeq': 1,
      },
    );

    final stored =
        await store.getMessageById(messageId: 'ord-1', chatId: chatId);
    expect(stored!.reactions['🔥']!.users, contains(peerId));
    expect(stored.reactions['👍']!.users, contains(peerId));
  });

  test('overlapping older and newer reactions keep the newer set', () async {
    final db =
        await openMemoryDb('rx-overlap-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);
    final chats = ChatDirectory();
    await chats.addChat(
      ChatRecord(
        id: chatId,
        name: 'AB',
        participants: [
          ChatParticipant(coreId: selfId, chatId: chatId),
          ChatParticipant(coreId: peerId, chatId: chatId),
        ],
      ),
    );
    await store.createMessage(
      message: textMessage(
        id: 'ord-2',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
    );

    final newer = textMessage(
      id: 'ord-2',
      chatId: chatId,
      isFromMe: false,
      senderAvatar: peerId,
      reactions: {
        '👍': ReactionModel(users: [peerId]),
        '🔥': ReactionModel(users: [peerId]),
      },
    );
    final older = textMessage(
      id: 'ord-2',
      chatId: chatId,
      isFromMe: false,
      senderAvatar: peerId,
      reactions: {
        '👍': ReactionModel(users: [peerId]),
      },
    );

    await Future.wait([
      handler.handleJson(
        remoteCoreId: peerId,
        receivedJson: {
          ...wrap(
            type: MessageType.update,
            chatId: chatId,
            remoteCoreIds: [selfId, peerId],
            message: UpdateMessageModel(message: newer).toJson(),
          ),
          'operationId': 'ord-2-2',
          'operationSeq': 2,
        },
      ),
      handler.handleJson(
        remoteCoreId: peerId,
        receivedJson: {
          ...wrap(
            type: MessageType.update,
            chatId: chatId,
            remoteCoreIds: [selfId, peerId],
            message: UpdateMessageModel(message: older).toJson(),
          ),
          'operationId': 'ord-2-1',
          'operationSeq': 1,
        },
      ),
    ]);

    final stored =
        await store.getMessageById(messageId: 'ord-2', chatId: chatId);
    expect(stored, isNotNull);
    expect(stored!.reactions['🔥'], isNotNull);
    expect(stored.reactions['🔥']!.users, contains(peerId));
    expect(stored.reactions['👍']!.users, contains(peerId));
    expect(
      await ReactionOpStore(db).lastSeq(
        chatId: chatId,
        messageId: 'ord-2',
        peerId: peerId,
      ),
      2,
    );
  });
}
