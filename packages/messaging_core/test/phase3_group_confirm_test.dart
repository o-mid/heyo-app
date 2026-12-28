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
  const groupId = 'group-1';
  const chatId = 'chat-1';

  setUp(() async {
    final db =
        await openMemoryDb('p3-confirm-${DateTime.now().microsecondsSinceEpoch}');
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

  test('first group delivered confirm does not mark the message delivered',
      () async {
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

  test('group message is delivered only after every other member confirms',
      () async {
    await store.createMessage(
      message: textMessage(
        id: 'g2',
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
          messageId: 'g2',
          status: ConfirmMessageStatus.delivered,
        ).toJson(),
      ),
    );
    await handler.handleJson(
      remoteCoreId: otherId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: groupId,
        remoteCoreIds: [selfId, peerId, otherId],
        message: ConfirmMessageModel(
          messageId: 'g2',
          status: ConfirmMessageStatus.delivered,
        ).toJson(),
      ),
    );

    final stored =
        await store.getMessageById(messageId: 'g2', chatId: groupId);
    expect(stored!.status, MessageStatus.delivered);
  });

  test('one-to-one delivered confirm still marks the message delivered',
      () async {
    await store.createMessage(
      message: textMessage(
        id: 'p1',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.sending,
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
          messageId: 'p1',
          status: ConfirmMessageStatus.delivered,
        ).toJson(),
      ),
    );

    final stored = await store.getMessageById(messageId: 'p1', chatId: chatId);
    expect(stored!.status, MessageStatus.delivered);
  });
}
