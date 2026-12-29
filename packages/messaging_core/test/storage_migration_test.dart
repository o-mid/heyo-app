import 'package:messaging_core/messaging_core.dart';
import 'package:sembast/sembast.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('migration keeps old message JSON readable and records version 3',
      () async {
    final db = await openMemoryDb(
        'migrate-${DateTime.now().microsecondsSinceEpoch}');
    final store = MessageStore(db);
    await store.createMessage(
      message: textMessage(id: 'old', chatId: 'c1', text: 'kept'),
      chatId: 'c1',
    );

    expect(await readStorageVersion(db), 1);
    await migrateMessagingCoreStorage(db);
    expect(await readStorageVersion(db), 3);

    final loaded = await store.getMessages('c1');
    expect(loaded, hasLength(1));
    expect((loaded.first as TextMessageModel).text, 'kept');

    final raw = await store.rawRecord('c1');
    final json = raw.first as Map;
    expect(json['messageId'], 'old');
    expect(json['text'], 'kept');
    expect(json.containsKey('outbox'), isFalse);

    final receipts = stringMapStoreFactory.store('delivery_receipts');
    expect(await receipts.count(db), 0);
  });
}
