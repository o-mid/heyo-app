import 'package:sembast/sembast.dart';

enum OutboxKind { message, delete, reaction }

class OutboxRow {
  OutboxRow({
    required this.chatId,
    required this.messageId,
    required this.recipientId,
    required this.kind,
    required this.payload,
  });

  final String chatId;
  final String messageId;
  final String recipientId;
  final OutboxKind kind;
  final Map<String, dynamic> payload;

  String get key => '$chatId|$messageId|$recipientId|${kind.name}';

  Map<String, dynamic> toJson() => {
        'chatId': chatId,
        'messageId': messageId,
        'recipientId': recipientId,
        'kind': kind.name,
        'payload': payload,
      };

  factory OutboxRow.fromJson(Map<String, dynamic> json) => OutboxRow(
        chatId: json['chatId'] as String,
        messageId: json['messageId'] as String,
        recipientId: json['recipientId'] as String,
        kind: OutboxKind.values.byName(json['kind'] as String),
        payload: Map<String, dynamic>.from(json['payload'] as Map),
      );
}

class OutboxStore {
  OutboxStore(this._db);

  final Database _db;
  final _store = stringMapStoreFactory.store('outbox');

  Future<void> put(OutboxRow row) async {
    await _db.transaction((txn) async {
      await _store.record(row.key).put(txn, row.toJson());
    });
  }

  Future<List<OutboxRow>> pendingForChat(String chatId) async {
    final records = await _store.find(
      _db,
      finder: Finder(filter: Filter.equals('chatId', chatId)),
    );
    return records.map((r) => OutboxRow.fromJson(r.value)).toList();
  }

  Future<void> remove({
    required String chatId,
    required String messageId,
    required String recipientId,
    OutboxKind? kind,
  }) async {
    await _db.transaction((txn) async {
      final filters = <Filter>[
        Filter.equals('chatId', chatId),
        Filter.equals('messageId', messageId),
        Filter.equals('recipientId', recipientId),
      ];
      if (kind != null) {
        filters.add(Filter.equals('kind', kind.name));
      }
      await _store.delete(
        txn,
        finder: Finder(filter: Filter.and(filters)),
      );
    });
  }
}
