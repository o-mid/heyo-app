import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('overlapping creates keep every message', () async {
    final db =
        await openMemoryDb('p3-txn-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);

    const count = 40;
    await Future.wait([
      for (var i = 0; i < count; i++)
        store.createMessage(
          message: textMessage(id: 'm$i', chatId: 'c1', text: 't$i'),
          chatId: 'c1',
        ),
    ]);

    final loaded = await store.getMessages('c1');
    expect(loaded, hasLength(count));
    expect(loaded.map((m) => m.messageId).toSet(), {
      for (var i = 0; i < count; i++) 'm$i',
    });
  });

  test('overlapping create and delete do not restore a deleted message',
      () async {
    final db = await openMemoryDb(
        'p3-txn-del-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);
    await store.createMessage(
      message: textMessage(id: 'keep', chatId: 'c1'),
      chatId: 'c1',
    );
    await store.createMessage(
      message: textMessage(id: 'gone', chatId: 'c1'),
      chatId: 'c1',
    );

    await Future.wait([
      store.deleteMessages(messageIds: ['gone'], chatId: 'c1'),
      store.createMessage(
        message: textMessage(id: 'new', chatId: 'c1'),
        chatId: 'c1',
      ),
    ]);

    final ids = (await store.getMessages('c1')).map((m) => m.messageId).toSet();
    expect(ids.contains('gone'), isFalse);
    expect(ids.contains('keep'), isTrue);
    expect(ids.contains('new'), isTrue);
  });
}
