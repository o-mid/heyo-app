import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const selfId = 'aaa-core';
  const peerId = 'zzz-core';
  const chatId = 'chat-ab';

  test('an unknown confirm kind does not clear a pending message', () async {
    final db =
        await openMemoryDb('kind-${DateTime.now().microsecondsSinceEpoch}');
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
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
    );
    await handler.sendLocalMessage(
      message: textMessage(id: 'kind-1', chatId: chatId),
      chatId: chatId,
      remoteCoreIds: [selfId, peerId],
      chatName: 'AB',
    );
    expect(
      (await handler.pendingOutbox(chatId))
          .where((row) => row.kind == OutboxKind.message),
      isNotEmpty,
    );

    final result = await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: ConfirmMessageModel(
          messageId: 'kind-1',
          status: ConfirmMessageStatus.delivered,
          kind: 'not-a-kind',
        ).toJson(),
      ),
    );

    expect(result.dropped, isTrue);
    expect(
      (await handler.pendingOutbox(chatId))
          .where((row) => row.kind == OutboxKind.message),
      isNotEmpty,
    );
    final stored =
        await store.getMessageById(messageId: 'kind-1', chatId: chatId);
    expect(stored!.status, MessageStatus.sending);
  });
}
