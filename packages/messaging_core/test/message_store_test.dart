import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MessageStore store;

  setUp(() async {
    final db = await openMemoryDb('store-${DateTime.now().microsecondsSinceEpoch}');
    store = MessageStore(db);
  });

  test('stores a message and reads it back with the same JSON keys', () async {
    final message = textMessage(id: 'm1', chatId: 'c1', text: 'hi');
    await store.createMessage(message: message, chatId: 'c1');

    final loaded = await store.getMessages('c1');
    expect(loaded, hasLength(1));
    expect(loaded.first.messageId, 'm1');
    expect((loaded.first as TextMessageModel).text, 'hi');

    final raw = await store.rawRecord('c1');
    final json = raw.first as Map;
    expect(json['messageId'], 'm1');
    expect(json['chatId'], 'c1');
    expect(json['text'], 'hi');
    expect(json['status'], 'sending');
    expect(json['type'], 'text');
    expect(json['isFromMe'], true);
    expect(json.containsKey('timestamp'), isTrue);
    expect(json.containsKey('reactions'), isTrue);
  });

  test('getMessages sorts by timestamp', () async {
    await store.createMessage(
      message: textMessage(
        id: 'late',
        chatId: 'c1',
        timestamp: DateTime.utc(2024, 1, 2),
      ),
      chatId: 'c1',
    );
    await store.createMessage(
      message: textMessage(
        id: 'early',
        chatId: 'c1',
        timestamp: DateTime.utc(2024, 1, 1),
      ),
      chatId: 'c1',
    );

    final loaded = await store.getMessages('c1');
    expect(loaded.map((m) => m.messageId), ['early', 'late']);
  });

  test('delete removes the named message and leaves the rest', () async {
    await store.createMessage(
      message: textMessage(id: 'keep', chatId: 'c1'),
      chatId: 'c1',
    );
    await store.createMessage(
      message: textMessage(id: 'gone', chatId: 'c1'),
      chatId: 'c1',
    );

    await store.deleteMessages(messageIds: ['gone'], chatId: 'c1');
    final loaded = await store.getMessages('c1');
    expect(loaded.map((m) => m.messageId), ['keep']);
  });

  test('getUnsentMessages selects only own sending or failed messages', () async {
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
        id: 'theirs-failed',
        chatId: 'c1',
        isFromMe: false,
        status: MessageStatus.failed,
      ),
      chatId: 'c1',
    );
    await store.createMessage(
      message: textMessage(
        id: 'mine-delivered',
        chatId: 'c1',
        isFromMe: true,
        status: MessageStatus.delivered,
      ),
      chatId: 'c1',
    );

    final unsent = await store.getUnsentMessages('c1');
    expect(
      unsent.map((m) => m!.messageId),
      contains('mine-sending'),
    );
    expect(unsent.map((m) => m!.messageId), isNot(contains('theirs-failed')));
    expect(unsent.map((m) => m!.messageId), isNot(contains('mine-delivered')));
  });
}
