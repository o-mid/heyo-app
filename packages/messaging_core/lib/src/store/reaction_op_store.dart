import 'package:sembast/sembast.dart';

class ReactionOpStore {
  ReactionOpStore(this._db);

  final Database _db;
  final _store = stringMapStoreFactory.store('reaction_ops');

  String _key(String chatId, String messageId, String peerId) =>
      '$chatId|$messageId|$peerId';

  Future<int> lastSeq({
    required String chatId,
    required String messageId,
    required String peerId,
    DatabaseClient? client,
  }) async {
    final value = await _store.record(_key(chatId, messageId, peerId)).get(
          client ?? _db,
        );
    return value?['seq'] as int? ?? 0;
  }

  Future<void> setSeq({
    required String chatId,
    required String messageId,
    required String peerId,
    required int seq,
    DatabaseClient? client,
  }) async {
    Future<void> write(DatabaseClient c) async {
      await _store.record(_key(chatId, messageId, peerId)).put(c, {'seq': seq});
    }

    if (client != null) {
      await write(client);
      return;
    }
    await _db.transaction(write);
  }
}
