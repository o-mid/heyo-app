import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MessageStore store;
  late ChatDirectory chats;
  late IncomingMessageHandler handler;

  const selfId = 'self-core';
  const peerId = 'peer-core';
  const chatId = 'chat-1';

  setUp(() async {
    store = MessageStore(
      await openMemoryDb('malformed-${DateTime.now().microsecondsSinceEpoch}'),
    );
    chats = ChatDirectory();
    handler = IncomingMessageHandler(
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
      message: textMessage(id: 'keep', chatId: chatId, text: 'stay'),
      chatId: chatId,
    );
  });

  test('data-channel json drop rejects arrays, junk, and empty text', () {
    expect(decodeDataChannelJson('[]'), isNull);
    expect(decodeDataChannelJson('{'), isNull);
    expect(decodeDataChannelJson(''), isNull);
    expect(decodeDataChannelJson('"text"'), isNull);
    expect(decodeDataChannelJson('{"chatId":"chat-1"}'), isNotNull);
  });

  test('malformed packets on the incoming path are dropped', () async {
    final cases = <String>[
      '{not json',
      '[]',
      '{"dataChannelMessagetype":"message"}',
      '{"dataChannelMessagetype":"nope","chatName":"x","remoteCoreIds":[],"chatId":"chat-1","message":{}}',
    ];
    for (final raw in cases) {
      final result = await handler.handleRaw(
        remoteCoreId: peerId,
        raw: raw,
      );
      expect(result.dropped, isTrue, reason: raw);
    }

    final kept = await store.getMessageById(messageId: 'keep', chatId: chatId);
    expect(kept, isNotNull);
    expect((kept as TextMessageModel).text, 'stay');
  });

  test('a json object that is not a wrapped message is dropped', () async {
    final decoded = decodeDataChannelJson('{"hello":"world"}');
    expect(decoded, isNotNull);
    final result = await handler.handleJson(
      remoteCoreId: peerId,
      receivedJson: decoded!,
    );
    expect(result.dropped, isTrue);
    expect(
      await store.getMessageById(messageId: 'keep', chatId: chatId),
      isNotNull,
    );
  });
}
