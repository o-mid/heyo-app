import 'package:sembast/sembast.dart';

enum OutboxKind { message, delete, reaction }

class OutboxRow {
  OutboxRow({
    required this.chatId,
    required this.messageId,
    required this.recipientId,
    required this.kind,
    required this.payload,
    this.createdAtMs = 0,
    this.operationId,
  });

  final String chatId;
  final String messageId;
  final String recipientId;
  final OutboxKind kind;
  final Map<String, dynamic> payload;
  final int createdAtMs;
  final String? operationId;

  String get key => '$chatId|$messageId|$recipientId|${kind.name}';

  Map<String, dynamic> toJson() => {
        'chatId': chatId,
        'messageId': messageId,
        'recipientId': recipientId,
        'kind': kind.name,
        'payload': payload,
        'createdAtMs': createdAtMs,
        if (operationId != null) 'operationId': operationId,
      };

  factory OutboxRow.fromJson(Map<String, dynamic> json) => OutboxRow(
        chatId: json['chatId'] as String,
        messageId: json['messageId'] as String,
        recipientId: json['recipientId'] as String,
        kind: OutboxKind.values.byName(json['kind'] as String),
        payload: Map<String, dynamic>.from(json['payload'] as Map),
        createdAtMs: json['createdAtMs'] as int? ?? 0,
        operationId: json['operationId'] as String?,
      );
}

int outboxKindOrder(OutboxKind kind) {
  switch (kind) {
    case OutboxKind.message:
      return 0;
    case OutboxKind.reaction:
      return 1;
    case OutboxKind.delete:
      return 2;
  }
}

void sortOutboxRows(List<OutboxRow> rows) {
  rows.sort((a, b) {
    final byTime = a.createdAtMs.compareTo(b.createdAtMs);
    if (byTime != 0) {
      return byTime;
    }
    final byKind = outboxKindOrder(a.kind).compareTo(outboxKindOrder(b.kind));
    if (byKind != 0) {
      return byKind;
    }
    return a.messageId.compareTo(b.messageId);
  });
}

class OutboxStore {
  OutboxStore(this._db);

  final Database _db;
  final _store = stringMapStoreFactory.store('outbox');

  Future<void> put(OutboxRow row, {DatabaseClient? client}) async {
    Future<void> write(DatabaseClient c) async {
      final stored = row.createdAtMs == 0
          ? OutboxRow(
              chatId: row.chatId,
              messageId: row.messageId,
              recipientId: row.recipientId,
              kind: row.kind,
              payload: row.payload,
              createdAtMs: DateTime.now().millisecondsSinceEpoch,
              operationId: row.operationId,
            )
          : row;
      await _store.record(stored.key).put(c, stored.toJson());
    }

    if (client != null) {
      await write(client);
      return;
    }
    await _db.transaction(write);
  }

  Future<List<OutboxRow>> pendingForChat(String chatId) async {
    final records = await _store.find(
      _db,
      finder: Finder(filter: Filter.equals('chatId', chatId)),
    );
    final rows = records.map((r) => OutboxRow.fromJson(r.value)).toList();
    sortOutboxRows(rows);
    return rows;
  }

  Future<List<OutboxRow>> pendingForRecipient(String recipientId) async {
    final records = await _store.find(
      _db,
      finder: Finder(filter: Filter.equals('recipientId', recipientId)),
    );
    final rows = records.map((r) => OutboxRow.fromJson(r.value)).toList();
    sortOutboxRows(rows);
    return rows;
  }

  Future<OutboxRow?> find({
    required String chatId,
    required String messageId,
    required String recipientId,
    required OutboxKind kind,
    DatabaseClient? client,
  }) async {
    final value = await _store
        .record('$chatId|$messageId|$recipientId|${kind.name}')
        .get(client ?? _db);
    if (value == null) {
      return null;
    }
    return OutboxRow.fromJson(value);
  }

  /// Compare the pending operation id and delete in one transaction.
  /// A reaction row with an operation id is kept when the confirm has none.
  Future<bool> removeIfOperationMatches({
    required String chatId,
    required String messageId,
    required String recipientId,
    required OutboxKind kind,
    required String? operationId,
  }) {
    return _db.transaction((txn) async {
      final pending = await find(
        chatId: chatId,
        messageId: messageId,
        recipientId: recipientId,
        kind: kind,
        client: txn,
      );
      if (pending == null) {
        return true;
      }
      if (pending.operationId != null &&
          (operationId == null || pending.operationId != operationId)) {
        return false;
      }
      await remove(
        chatId: chatId,
        messageId: messageId,
        recipientId: recipientId,
        kind: kind,
        client: txn,
      );
      return true;
    });
  }

  Future<void> remove({
    required String chatId,
    required String messageId,
    required String recipientId,
    OutboxKind? kind,
    DatabaseClient? client,
  }) async {
    Future<void> write(DatabaseClient c) async {
      final filters = <Filter>[
        Filter.equals('chatId', chatId),
        Filter.equals('messageId', messageId),
        Filter.equals('recipientId', recipientId),
      ];
      if (kind != null) {
        filters.add(Filter.equals('kind', kind.name));
      }
      await _store.delete(
        c,
        finder: Finder(filter: Filter.and(filters)),
      );
    }

    if (client != null) {
      await write(client);
      return;
    }
    await _db.transaction(write);
  }

  Future<void> removeRecipient(String recipientId) async {
    await _store.delete(
      _db,
      finder: Finder(filter: Filter.equals('recipientId', recipientId)),
    );
  }
}
