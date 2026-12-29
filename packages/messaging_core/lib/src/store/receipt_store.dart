import 'package:sembast/sembast.dart';

/// Per-recipient delivery receipts. Message JSON keys stay unchanged.
class ReceiptStore {
  ReceiptStore(this._db);

  final Database _db;
  final _store = stringMapStoreFactory.store('delivery_receipts');

  String _key(String chatId, String messageId, String recipientId) =>
      '$chatId|$messageId|$recipientId';

  Future<void> markDelivered({
    required String chatId,
    required String messageId,
    required String recipientId,
    DatabaseClient? client,
  }) async {
    await _store.record(_key(chatId, messageId, recipientId)).put(client ?? _db, {
      'chatId': chatId,
      'messageId': messageId,
      'recipientId': recipientId,
      'status': 'delivered',
    });
  }

  Future<Set<String>> deliveredRecipients({
    required String chatId,
    required String messageId,
  }) async {
    final records = await _store.find(
      _db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('chatId', chatId),
          Filter.equals('messageId', messageId),
        ]),
      ),
    );
    return records.map((r) => r.value['recipientId'] as String).toSet();
  }
}
