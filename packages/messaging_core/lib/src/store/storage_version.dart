import 'package:sembast/sembast.dart';

/// Version 1 is the app's current message list with no receipts or outbox.
/// Version 2 adds delivery_receipts. Version 3 adds outbox.
const int messagingCoreStorageVersion = 3;

final _meta = StoreRef<String, Object?>('messaging_core_meta');

Future<int> readStorageVersion(DatabaseClient client) async {
  final value = await _meta.record('storageVersion').get(client);
  if (value is int) {
    return value;
  }
  return 1;
}

Future<void> migrateMessagingCoreStorage(Database db) async {
  await db.transaction((txn) async {
    final current = await readStorageVersion(txn);
    if (current >= messagingCoreStorageVersion) {
      return;
    }
    // New stores are created on first write. Message list JSON is left as-is.
    await _meta.record('storageVersion').put(txn, messagingCoreStorageVersion);
  });
}
