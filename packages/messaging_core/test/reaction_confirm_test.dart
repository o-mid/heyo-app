import 'dart:async';

import 'package:messaging_core/messaging_core.dart';
import 'package:sembast/sembast.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const selfId = 'aaa-core';
  const peerId = 'zzz-core';
  const chatId = 'chat-ab';

  Future<IncomingMessageHandler> openHandler({OutboxStore? outbox}) async {
    final db =
        await openMemoryDb('rx-confirm-${DateTime.now().microsecondsSinceEpoch}');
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
        id: 'rx-miss',
        chatId: chatId,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    return IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      outbox: outbox ?? OutboxStore(db),
    );
  }

  test('a reaction confirm without an operation id does not clear a pending reaction',
      () async {
    final handler = await openHandler();
    final stored = await handler.messages.getMessageById(
      messageId: 'rx-miss',
      chatId: chatId,
    );
    await handler.toggleReaction(
      message: stored!,
      emoji: '👍',
      chatId: chatId,
      remoteCoreIds: [selfId, peerId],
      chatName: 'AB',
    );
    final pending = (await handler.pendingOutbox(chatId))
        .firstWhere((row) => row.kind == OutboxKind.reaction);
    expect(pending.operationId, isNotNull);

    await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: ConfirmMessageModel(
          messageId: 'rx-miss',
          status: ConfirmMessageStatus.delivered,
          kind: 'reaction',
        ).toJson(),
      ),
    );

    final stillPending = (await handler.pendingOutbox(chatId))
        .where((row) => row.kind == OutboxKind.reaction)
        .toList();
    expect(stillPending, isNotEmpty);
    expect(stillPending.first.operationId, pending.operationId);
  });

  test('confirm compare and delete stay together if a newer reaction lands',
      () async {
    final db =
        await openMemoryDb('rx-atomic-${DateTime.now().microsecondsSinceEpoch}');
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
        id: 'rx-race',
        chatId: chatId,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    final racing = _SwapOnFindOutbox(db);
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: selfId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      outbox: racing,
    );
    final stored = await store.getMessageById(
      messageId: 'rx-race',
      chatId: chatId,
    );
    await handler.toggleReaction(
      message: stored!,
      emoji: '👍',
      chatId: chatId,
      remoteCoreIds: [selfId, peerId],
      chatName: 'AB',
    );
    final first = (await handler.pendingOutbox(chatId))
        .firstWhere((row) => row.kind == OutboxKind.reaction);

    final newer = OutboxRow(
      chatId: chatId,
      messageId: 'rx-race',
      recipientId: peerId,
      kind: OutboxKind.reaction,
      payload: {'operationId': 'newer-op'},
      createdAtMs: 2,
      operationId: 'newer-op',
    );
    racing.holdReads = Completer<void>();
    final confirm = handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: wrap(
        type: MessageType.confirm,
        chatId: chatId,
        remoteCoreIds: [selfId, peerId],
        message: ConfirmMessageModel(
          messageId: 'rx-race',
          status: ConfirmMessageStatus.delivered,
          kind: 'reaction',
          operationId: first.operationId,
        ).toJson(),
      ),
    );
    await racing.sawRead.future;
    final putNewer = racing.put(newer);
    racing.holdReads!.complete();
    await Future.wait([confirm, putNewer]);

    final pending = (await handler.pendingOutbox(chatId))
        .where((row) => row.kind == OutboxKind.reaction)
        .toList();
    expect(pending, isNotEmpty);
    expect(pending.first.operationId, 'newer-op');
  });
}

class _SwapOnFindOutbox extends OutboxStore {
  _SwapOnFindOutbox(super.db);

  Completer<void>? holdReads;
  final sawRead = Completer<void>();

  @override
  Future<OutboxRow?> find({
    required String chatId,
    required String messageId,
    required String recipientId,
    required OutboxKind kind,
    DatabaseClient? client,
  }) async {
    final current = await super.find(
      chatId: chatId,
      messageId: messageId,
      recipientId: recipientId,
      kind: kind,
      client: client,
    );
    if (!sawRead.isCompleted) {
      sawRead.complete();
    }
    final hold = holdReads;
    if (hold != null) {
      await hold.future;
    }
    return current;
  }
}
