import 'dart:convert';
import 'dart:io';

import 'package:messaging_core/messaging_core.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const smallId = 'aaa-core';
  const largeId = 'zzz-core';
  const chatId = 'chat-ab';

  Future<Database> openDb(String name) =>
      databaseFactoryMemory.openDatabase(name);

  Future<void> seedChat(ChatDirectory chats, String a, String b) {
    return chats.addChat(
      ChatRecord(
        id: chatId,
        name: 'AB',
        participants: [
          ChatParticipant(coreId: a, chatId: chatId),
          ChatParticipant(coreId: b, chatId: chatId),
        ],
      ),
    );
  }

  test('smaller core id opening alone makes the larger id start the offer',
      () async {
    final net = SessionNet();
    final small = net.peer(smallId);
    final large = net.peer(largeId);

    await small.open(largeId);
    await net.flush();

    expect(small.startedOffer, isFalse);
    expect(large.startedOffer, isTrue);
    expect(small.connectedTo(largeId), isTrue);
    expect(large.connectedTo(smallId), isTrue);
  });

  test('larger core id opening alone starts the offer and connects', () async {
    final net = SessionNet();
    final small = net.peer(smallId);
    final large = net.peer(largeId);

    await large.open(smallId);
    await net.flush();

    expect(large.startedOffer, isTrue);
    expect(small.startedOffer, isFalse);
    expect(small.connectedTo(largeId), isTrue);
    expect(large.connectedTo(smallId), isTrue);
  });

  test('both sides opening at once still connect', () async {
    final net = SessionNet();
    final small = net.peer(smallId);
    final large = net.peer(largeId);

    await Future.wait([
      small.open(largeId),
      large.open(smallId),
    ]);
    await net.flush();

    expect(small.connectedTo(largeId), isTrue);
    expect(large.connectedTo(smallId), isTrue);
    expect(small.startedOffer || large.startedOffer, isTrue);
  });

  test('reconnect after restart resends pending message, delete, and reaction',
      () async {
    final dbName = 'part1-outbox-${DateTime.now().microsecondsSinceEpoch}';
    var db = await openDb(dbName);
    var storeA = MessageStore(db);
    var chatsA = ChatDirectory();
    await seedChat(chatsA, smallId, largeId);
    final senderA = MemorySender();
    var handlerA = IncomingMessageHandler(
      messages: storeA,
      chats: chatsA,
      selfCoreId: smallId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: senderA,
    );

    await handlerA.sendLocalMessage(
      message: textMessage(id: 'm-pending', chatId: chatId, text: 'queued'),
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    await storeA.createMessage(
      message: textMessage(
        id: 'm-del',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    await handlerA.deleteForEveryone(
      chatId: chatId,
      messageIds: ['m-del'],
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    final reactMsg = textMessage(
      id: 'm-react',
      chatId: chatId,
      isFromMe: true,
      status: MessageStatus.delivered,
    );
    await storeA.createMessage(message: reactMsg, chatId: chatId);
    await handlerA.toggleReaction(
      message: reactMsg,
      emoji: '👍',
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );

    expect(await handlerA.pendingOutbox(chatId), isNotEmpty);
    await db.close();

    db = await openDb(dbName);
    storeA = MessageStore(db);
    chatsA = ChatDirectory();
    await seedChat(chatsA, smallId, largeId);
    final storeB = MessageStore(
      await openDb('part1-outbox-b-${DateTime.now().microsecondsSinceEpoch}'),
    );
    final chatsB = ChatDirectory();
    await seedChat(chatsB, smallId, largeId);
    await storeB.createMessage(
      message: textMessage(
        id: 'm-del',
        chatId: chatId,
        isFromMe: false,
        senderAvatar: smallId,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    await storeB.createMessage(
      message: textMessage(
        id: 'm-react',
        chatId: chatId,
        isFromMe: false,
        senderAvatar: smallId,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );

    final pair = HandlerPair(
      aId: smallId,
      bId: largeId,
      handlerA: IncomingMessageHandler(
        messages: storeA,
        chats: chatsA,
        selfCoreId: smallId,
        clock: FakeClock(DateTime.utc(2024, 6, 1)),
      ),
      storeB: storeB,
      chatsB: chatsB,
    );
    pair.wire();

    await pair.handlerA.resendPendingForRecipient(largeId);
    await pair.flush();

    expect(
      await storeB.getMessageById(messageId: 'm-pending', chatId: chatId),
      isNotNull,
    );
    expect(
      await storeB.getMessageById(messageId: 'm-del', chatId: chatId),
      isNull,
    );
    final reacted =
        await storeB.getMessageById(messageId: 'm-react', chatId: chatId);
    expect(reacted!.reactions['👍']!.users, contains(smallId));
  });

  test('receiver confirms delete and reaction with kind and operation id',
      () async {
    final pair = await HandlerPair.open(smallId, largeId, chatId);
    await pair.storeA.createMessage(
      message: textMessage(
        id: 'del-1',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    await pair.storeB.createMessage(
      message: textMessage(
        id: 'del-1',
        chatId: chatId,
        isFromMe: false,
        senderAvatar: smallId,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );

    await pair.handlerA.deleteForEveryone(
      chatId: chatId,
      messageIds: ['del-1'],
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    await pair.flush();

    expect(await pair.handlerA.pendingOutbox(chatId), isEmpty);
    expect(
      await pair.storeB.getMessageById(messageId: 'del-1', chatId: chatId),
      isNull,
    );

    final confirms = pair.bToA
        .map((raw) => jsonDecode(raw) as Map<String, dynamic>)
        .where((json) => json['dataChannelMessagetype'] == 'confirm')
        .toList();
    expect(confirms, isNotEmpty);
    final deleteConfirm = confirms.last['message'] as Map<String, dynamic>;
    expect(deleteConfirm['kind'], 'delete');
    expect(deleteConfirm['operationId'], isNotEmpty);

    await pair.handlerB.handleRaw(
      remoteCoreId: smallId,
      raw: pair.aToB.lastWhere((raw) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        return json['dataChannelMessagetype'] == 'delete';
      }),
    );
    await pair.flush();
    expect(
      pair.bToA.where((raw) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        return json['dataChannelMessagetype'] == 'confirm' &&
            (json['message'] as Map)['kind'] == 'delete';
      }).length,
      greaterThanOrEqualTo(2),
    );

    final react = textMessage(
      id: 'react-1',
      chatId: chatId,
      isFromMe: true,
      status: MessageStatus.delivered,
    );
    await pair.storeA.createMessage(message: react, chatId: chatId);
    await pair.storeB.createMessage(
      message: textMessage(
        id: 'react-1',
        chatId: chatId,
        isFromMe: false,
        senderAvatar: smallId,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    await pair.handlerA.toggleReaction(
      message: react,
      emoji: '🔥',
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    await pair.flush();

    expect(
      (await pair.handlerA.pendingOutbox(chatId))
          .where((row) => row.kind == OutboxKind.reaction),
      isEmpty,
    );
    final reactionConfirms = pair.bToA
        .map((raw) => jsonDecode(raw) as Map<String, dynamic>)
        .where((json) =>
            json['dataChannelMessagetype'] == 'confirm' &&
            (json['message'] as Map)['kind'] == 'reaction')
        .toList();
    expect(reactionConfirms, isNotEmpty);
    expect(
      (reactionConfirms.last['message'] as Map)['operationId'],
      isNotEmpty,
    );
  });

  test('confirm removes only the confirmed outbox row kind', () async {
    final pair = await HandlerPair.open(smallId, largeId, chatId);
    await pair.handlerA.sendLocalMessage(
      message: textMessage(id: 'same-1', chatId: chatId, text: 'hi'),
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    await pair.flush();
    final stored = await pair.storeA.getMessageById(
      messageId: 'same-1',
      chatId: chatId,
    );
    pair.holdBtoA = true;
    await pair.handlerA.toggleReaction(
      message: stored!,
      emoji: '👍',
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    await pair.flush();

    final pending = await pair.handlerA.pendingOutbox(chatId);
    expect(
      pending.where(
        (row) => row.messageId == 'same-1' && row.kind == OutboxKind.message,
      ),
      isEmpty,
    );
    expect(
      pending.where(
        (row) => row.messageId == 'same-1' && row.kind == OutboxKind.reaction,
      ),
      isNotEmpty,
    );
  });

  test('incoming payload cannot add or remove chat members', () async {
    final pair = await HandlerPair.open(smallId, largeId, chatId);
    await pair.handlerB.handleJson(
      remoteCoreId: smallId,
      receivedJson: wrap(
        type: MessageType.message,
        chatId: chatId,
        remoteCoreIds: [smallId, largeId, 'intruder'],
        message: textMessage(
          id: 'mem-1',
          chatId: chatId,
          isFromMe: true,
          text: 'hi',
        ).toJson(),
      ),
    );

    final chat = await pair.chatsB.getChat(chatId);
    expect(chat!.coreIds.toSet(), {smallId, largeId});
  });

  test('peer may only change its own reaction', () async {
    final pair = await HandlerPair.open(smallId, largeId, chatId);
    await pair.storeB.createMessage(
      message: textMessage(
        id: 'rx-1',
        chatId: chatId,
        isFromMe: true,
        reactions: {
          '👍': ReactionModel(users: [largeId], isReactedByMe: true),
        },
      ),
      chatId: chatId,
    );

    await pair.handlerB.handleJson(
      remoteCoreId: smallId,
      receivedJson: wrap(
        type: MessageType.update,
        chatId: chatId,
        remoteCoreIds: [smallId, largeId],
        message: UpdateMessageModel(
          message: textMessage(
            id: 'rx-1',
            chatId: chatId,
            isFromMe: false,
            reactions: {
              '👍': ReactionModel(users: [smallId, largeId, 'intruder']),
            },
          ),
        ).toJson(),
      ),
    );

    final stored =
        await pair.storeB.getMessageById(messageId: 'rx-1', chatId: chatId);
    expect(stored!.reactions['👍']!.users.toSet(), {smallId, largeId});
    expect(stored.reactions['👍']!.users, isNot(contains('intruder')));
  });

  test('bad inner payload is dropped with a reason', () async {
    final pair = await HandlerPair.open(smallId, largeId, chatId);
    final result = await pair.handlerB.handleJson(
      remoteCoreId: smallId,
      receivedJson: wrap(
        type: MessageType.message,
        chatId: chatId,
        remoteCoreIds: [smallId, largeId],
        message: {'type': 'not-a-real-type'},
      ),
    );
    expect(result.dropped, isTrue);
    expect(result.dropReason, isNotEmpty);
    expect(await pair.storeB.getMessages(chatId), isEmpty);
  });

  test('receive-and-save, reaction merge, and local outbox writes are atomic',
      () async {
    final pair = await HandlerPair.open(smallId, largeId, chatId);
    await pair.handlerA.sendLocalMessage(
      message: textMessage(id: 'atom-1', chatId: chatId, text: 'one'),
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    expect(
      (await pair.handlerA.pendingOutbox(chatId))
          .any((row) => row.messageId == 'atom-1'),
      isTrue,
    );
    expect(
      await pair.storeA.getMessageById(messageId: 'atom-1', chatId: chatId),
      isNotNull,
    );

    await pair.flush();
    expect(
      await pair.storeB.getMessageById(messageId: 'atom-1', chatId: chatId),
      isNotNull,
    );

    final local = await pair.storeA.getMessageById(
      messageId: 'atom-1',
      chatId: chatId,
    );
    await pair.handlerA.toggleReaction(
      message: local!,
      emoji: '👍',
      chatId: chatId,
      remoteCoreIds: [smallId, largeId],
      chatName: 'AB',
    );
    final after =
        await pair.storeA.getMessageById(messageId: 'atom-1', chatId: chatId);
    expect(after!.reactions['👍']!.users, contains(smallId));
    expect(
      (await pair.handlerA.pendingOutbox(chatId))
          .any((row) => row.kind == OutboxKind.reaction),
      isTrue,
    );
  });

  test('a failed outbox write rolls back the matching local message write',
      () async {
    final db = await openDb(
      'part1-atomic-${DateTime.now().microsecondsSinceEpoch}',
    );
    final store = MessageStore(db);
    final chats = ChatDirectory();
    await seedChat(chats, smallId, largeId);
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: smallId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      outbox: _FailingOutboxStore(db),
    );

    await expectLater(
      handler.sendLocalMessage(
        message: textMessage(id: 'atom-fail', chatId: chatId, text: 'one'),
        chatId: chatId,
        remoteCoreIds: [smallId, largeId],
        chatName: 'AB',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      await store.getMessageById(messageId: 'atom-fail', chatId: chatId),
      isNull,
    );
    expect(await handler.pendingOutbox(chatId), isEmpty);

    await store.createMessage(
      message: textMessage(
        id: 'atom-del',
        chatId: chatId,
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: chatId,
    );
    await expectLater(
      handler.deleteForEveryone(
        chatId: chatId,
        messageIds: ['atom-del'],
        remoteCoreIds: [smallId, largeId],
        chatName: 'AB',
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      await store.getMessageById(messageId: 'atom-del', chatId: chatId),
      isNotNull,
    );

    final react = textMessage(
      id: 'atom-react',
      chatId: chatId,
      isFromMe: true,
      status: MessageStatus.delivered,
    );
    await store.createMessage(message: react, chatId: chatId);
    await expectLater(
      handler.toggleReaction(
        message: react,
        emoji: '👍',
        chatId: chatId,
        remoteCoreIds: [smallId, largeId],
        chatName: 'AB',
      ),
      throwsA(isA<StateError>()),
    );
    final stored =
        await store.getMessageById(messageId: 'atom-react', chatId: chatId);
    expect(stored!.reactions['👍']?.users ?? const <String>[], isEmpty);
  });

  test('messaging_core lib does not import or export fakes', () {
    final lib = Directory('lib');
    final dartFiles = lib
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in dartFiles) {
      final text = file.readAsStringSync();
      expect(text.contains('fakes/'), isFalse, reason: file.path);
      expect(text.contains('FakeDataChannel'), isFalse, reason: file.path);
      expect(text.contains('FakeClock'), isFalse, reason: file.path);
      expect(text.contains('FakeP2p'), isFalse, reason: file.path);
      expect(text.contains('FakeAccountSession'), isFalse, reason: file.path);
    }
  });
}

class SessionNet {
  final Map<String, SessionPeer> peers = {};
  final List<Future<void> Function()> _queue = [];

  SessionPeer peer(String id) {
    return peers.putIfAbsent(id, () {
      final peer = SessionPeer(selfCoreId: id, net: this);
      return peer;
    });
  }

  void enqueue(Future<void> Function() job) => _queue.add(job);

  Future<void> flush() async {
    while (_queue.isNotEmpty) {
      final job = _queue.removeAt(0);
      await job();
    }
  }
}

class SessionPeer {
  SessionPeer({required this.selfCoreId, required this.net})
      : handshake = SessionHandshake(
          selfCoreId: selfCoreId,
          clock: FakeClock(DateTime.utc(2024, 6, 1)),
          send: (remote, payload) async {
            net.enqueue(() async {
              await net.peer(remote).handshake.onSignal(
                    remoteCoreId: selfCoreId,
                    payload: payload,
                  );
            });
          },
        );

  final String selfCoreId;
  final SessionNet net;
  final SessionHandshake handshake;

  bool get startedOffer => handshake.startedOffer;
  bool connectedTo(String remote) => handshake.connectedTo(remote);

  Future<void> open(String remote) => handshake.open(remote);
}

class HandlerPair {
  HandlerPair({
    required this.aId,
    required this.bId,
    required this.handlerA,
    required this.storeB,
    required this.chatsB,
    MessageStore? storeA,
    ChatDirectory? chatsA,
  })  : storeA = storeA ?? handlerA.messages,
        chatsA = chatsA ?? handlerA.chats;

  final String aId;
  final String bId;
  late IncomingMessageHandler handlerA;
  late IncomingMessageHandler handlerB;
  final MessageStore storeA;
  final MessageStore storeB;
  final ChatDirectory chatsA;
  final ChatDirectory chatsB;
  final aToB = <String>[];
  final bToA = <String>[];
  final _queue = <Future<void> Function()>[];
  bool holdBtoA = false;

  static Future<HandlerPair> open(String aId, String bId, String chatId) async {
    final dbA = await databaseFactoryMemory
        .openDatabase('pair-a-${DateTime.now().microsecondsSinceEpoch}');
    final dbB = await databaseFactoryMemory
        .openDatabase('pair-b-${DateTime.now().microsecondsSinceEpoch}');
    final chatsA = ChatDirectory();
    final chatsB = ChatDirectory();
    await chatsA.addChat(
      ChatRecord(
        id: chatId,
        name: 'AB',
        participants: [
          ChatParticipant(coreId: aId, chatId: chatId),
          ChatParticipant(coreId: bId, chatId: chatId),
        ],
      ),
    );
    await chatsB.addChat(
      ChatRecord(
        id: chatId,
        name: 'AB',
        participants: [
          ChatParticipant(coreId: aId, chatId: chatId),
          ChatParticipant(coreId: bId, chatId: chatId),
        ],
      ),
    );
    final pair = HandlerPair(
      aId: aId,
      bId: bId,
      handlerA: IncomingMessageHandler(
        messages: MessageStore(dbA),
        chats: chatsA,
        selfCoreId: aId,
        clock: FakeClock(DateTime.utc(2024, 6, 1)),
      ),
      storeB: MessageStore(dbB),
      chatsB: chatsB,
    );
    pair.wire();
    return pair;
  }

  void wire() {
    handlerA = IncomingMessageHandler(
      messages: storeA,
      chats: chatsA,
      selfCoreId: aId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: _QueueSender((remote, payload) {
        aToB.add(payload);
        _queue.add(() => handlerB.handleRaw(remoteCoreId: aId, raw: payload));
      }),
    );
    handlerB = IncomingMessageHandler(
      messages: storeB,
      chats: chatsB,
      selfCoreId: bId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: _QueueSender((remote, payload) {
        bToA.add(payload);
        if (!holdBtoA) {
          _queue.add(() => handlerA.handleRaw(remoteCoreId: bId, raw: payload));
        }
      }),
    );
  }

  Future<void> flush() async {
    while (_queue.isNotEmpty) {
      final job = _queue.removeAt(0);
      await job();
    }
  }
}

class _QueueSender implements DataSender {
  _QueueSender(this._send);
  final void Function(String remote, String payload) _send;

  @override
  Future<void> send({
    required String remoteCoreId,
    required String payload,
  }) async {
    _send(remoteCoreId, payload);
  }
}

class _FailingOutboxStore extends OutboxStore {
  _FailingOutboxStore(super.db);

  @override
  Future<void> put(OutboxRow row, {DatabaseClient? client}) async {
    throw StateError('forced outbox failure');
  }
}
