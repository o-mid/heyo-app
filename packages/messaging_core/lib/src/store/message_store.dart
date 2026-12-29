import 'dart:async';

import 'package:sembast/sembast.dart';
import 'package:sembast/utils/value_utils.dart';

import '../models/message.dart';

class MessageStore {
  MessageStore(this._db);

  final Database _db;
  Database get db => _db;
  static const String messagesStoreName = 'messages';
  final _store = StoreRef<String, List<Object?>>(messagesStoreName);

  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) {
    return _db.transaction(action);
  }

  Future<void> createMessage({
    required MessageModel message,
    required String chatId,
    DatabaseClient? client,
  }) async {
    Future<void> write(DatabaseClient c) async {
      var messages = await _store.record(chatId).get(c) ?? [];
      messages = cloneList(messages);
      // store the messages in db with local timestamp (not utc) to avoid issues with timezones
      messages
          .add(message.copyWith(timestamp: message.timestamp.toLocal()).toJson());
      await _store.record(chatId).put(c, messages);
    }

    if (client != null) {
      await write(client);
      return;
    }
    await _db.transaction(write);
  }

  Future<List<MessageModel>> getMessages(String chatId) async {
    return _readMessages(_db, chatId);
  }

  Future<List<MessageModel>> _readMessages(
    DatabaseClient client,
    String chatId,
  ) async {
    var messages = await _store.record(chatId).get(client) ?? [];
    messages = cloneList(messages);
    messages.removeWhere((element) => element == null);
    final nullableMessages =
        messages.map((m) => messageFromJson(m as Map<String, dynamic>)).toList();
    return nullableMessages.whereType<MessageModel>().toList()
      ..sort((a, b) =>
          a.timestamp.millisecondsSinceEpoch - b.timestamp.millisecondsSinceEpoch);
  }

  Future<void> _writeMessages(
    DatabaseClient client,
    String chatId,
    List<MessageModel> messages,
  ) async {
    await _store
        .record(chatId)
        .put(client, messages.map((m) => m.toJson()).toList());
  }

  Future<MessageModel?> updateMessage({
    required MessageModel message,
    required String chatId,
    DatabaseClient? client,
  }) async {
    Future<MessageModel?> write(DatabaseClient c) async {
      final messages = await _readMessages(c, chatId);
      final index = messages.indexWhere((m) => m.messageId == message.messageId);
      if (index < 0) {
        return null;
      }
      messages[index] = message;
      await _writeMessages(c, chatId, messages);
      return message;
    }

    if (client != null) {
      return write(client);
    }
    return _db.transaction(write);
  }

  Future<MessageModel?> getMessageById({
    required String messageId,
    required String chatId,
  }) async {
    final messages = await getMessages(chatId);
    final index = messages.indexWhere((m) => m.messageId == messageId);
    if (index < 0) {
      return null;
    }
    return messages[index];
  }

  Future<MessageModel?> deleteMessage({
    required String messageId,
    required String chatId,
  }) async {
    return _db.transaction((txn) async {
      final messages = await _readMessages(txn, chatId);
      final index = messages.indexWhere((m) => m.messageId == messageId);
      if (index < 0) {
        return null;
      }
      final message = messages.removeAt(index);
      await _writeMessages(txn, chatId, messages);
      return message;
    });
  }

  Future<void> deleteMessages({
    required List<String> messageIds,
    required String chatId,
    DatabaseClient? client,
  }) async {
    Future<void> write(DatabaseClient c) async {
      final messages = await _readMessages(c, chatId);
      messages.removeWhere((m) => messageIds.contains(m.messageId));
      await _writeMessages(c, chatId, messages);
    }

    if (client != null) {
      await write(client);
      return;
    }
    await _db.transaction(write);
  }

  Future<MessageModel?> getMessageByIdOn({
    required DatabaseClient client,
    required String messageId,
    required String chatId,
  }) async {
    final messages = await _readMessages(client, chatId);
    final index = messages.indexWhere((m) => m.messageId == messageId);
    if (index < 0) {
      return null;
    }
    return messages[index];
  }

  Future<int> getUnReadMessagesCount(String chatId) async {
    final messages = await getMessages(chatId);
    return messages
        .where((element) =>
            element.isFromMe == false && element.status == MessageStatus.delivered)
        .toList()
        .length;
  }

  Future<Stream<List<MessageModel>>> getMessagesStream(String chatId) async {
    return _store.record(chatId).onSnapshot(_db).transform(
      StreamTransformer.fromHandlers(
        handleData: (data, sink) {
          var messages = data?.value ?? [];
          messages = cloneList(messages);
          messages.removeWhere((element) => element == null);
          final nullableMessages =
              messages.map((m) => messageFromJson(m as Map<String, dynamic>)).toList();
          sink.add(nullableMessages.whereType<MessageModel>().toList());
        },
      ),
    );
  }

  Future<List<MessageModel?>> getUnReadMessages(String chatId) async {
    final messages = await getMessages(chatId);
    return messages
        .where((element) =>
            element.isFromMe == false && element.status == MessageStatus.delivered)
        .toList();
  }

  Future<List<MessageModel?>> getUnsentMessages(String chatId) async {
    final messages = await getMessages(chatId);
    return messages
        .where((element) =>
            element.isFromMe &&
            (element.status == MessageStatus.sending ||
                element.status == MessageStatus.failed))
        .toList();
  }

  Future<int> _getMessageIndexById({
    required String messageId,
    required String chatId,
  }) async {
    final messages = await getMessages(chatId);
    return messages.indexWhere((m) => m.messageId == messageId);
  }

  Future<void> markMessagesAsRead({
    required String lastReadmessageId,
    required String chatId,
  }) async {
    int lastReadmessageIdIndex = await _getMessageIndexById(
      messageId: lastReadmessageId,
      chatId: chatId,
    );
    List<MessageModel?> unReadMessages = await getUnReadMessages(chatId);
    if (unReadMessages.isNotEmpty) {
      for (var element in unReadMessages) {
        if (await _getMessageIndexById(
                messageId: element!.messageId, chatId: chatId) <=
            lastReadmessageIdIndex) {
          await updateMessage(
            message: element.copyWith(status: element.status.readStatus()),
            chatId: chatId,
          );
        }
      }
    }
  }

  Future<void> markAllMessagesAsRead({required String chatId}) async {
    List<MessageModel?> unReadMessages = await getUnReadMessages(chatId);
    if (unReadMessages.isNotEmpty) {
      for (var item in unReadMessages) {
        if (item != null) {
          await updateMessage(
            message: item.copyWith(status: item.status.readStatus()),
            chatId: chatId,
          );
        }
      }
    }
  }

  Future<void> deleteAllMessages(String chatId) async {
    await _store.record(chatId).delete(_db);
  }

  Future<void> updateMessagesSenderName({
    required String chatId,
    required String coreId,
    required String newSenderName,
  }) async {
    await _db.transaction((txn) async {
      var updated = false;
      var messages = await _readMessages(txn, chatId);
      for (var i = 0; i < messages.length; i++) {
        if (messages[i].senderAvatar == coreId) {
          messages[i] = messages[i].copyWith(senderName: newSenderName);
          updated = true;
        }
      }
      if (updated) {
        await _writeMessages(txn, chatId, messages);
      }
    });
  }

  Future<List<Object?>> rawRecord(String chatId) async {
    return await _store.record(chatId).get(_db) ?? [];
  }
}
