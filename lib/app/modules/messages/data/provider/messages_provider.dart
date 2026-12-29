import 'dart:async';

import 'package:heyo/app/modules/messages/data/models/messages/message_model.dart';
import 'package:heyo/app/modules/messages/data/provider/messages_abstract_provider.dart';
import 'package:heyo/app/modules/messages/utils/message_from_json.dart';
import 'package:heyo/app/modules/shared/data/providers/database/app_database.dart';
import 'package:messaging_core/messaging_core.dart' as core;

/// Thin adapter. Persistence lives in messaging_core.MessageStore.
class MessagesProvider implements MessagesAbstractProvider {
  MessagesProvider({required this.appDatabaseProvider});

  final AppDatabaseProvider appDatabaseProvider;

  Future<core.MessageStore> get _store async {
    final db = await appDatabaseProvider.database;
    return core.MessageStore(db);
  }

  MessageModel _toApp(core.MessageModel message) {
    return messageFromJson(Map<String, dynamic>.from(message.toJson()));
  }

  core.MessageModel _toCore(MessageModel message) {
    return core.messageFromJson(Map<String, dynamic>.from(message.toJson()));
  }

  @override
  Future<void> createMessage({
    required MessageModel message,
    required String chatId,
  }) async {
    await (await _store).createMessage(message: _toCore(message), chatId: chatId);
  }

  @override
  Future<List<MessageModel>> getMessages(String chatId) async {
    final messages = await (await _store).getMessages(chatId);
    return messages.map(_toApp).toList();
  }

  @override
  Future<MessageModel?> updateMessage({
    required MessageModel message,
    required String chatId,
  }) async {
    final updated = await (await _store).updateMessage(
      message: _toCore(message),
      chatId: chatId,
    );
    return updated == null ? null : _toApp(updated);
  }

  @override
  Future<MessageModel?> getMessageById({
    required String messageId,
    required String chatId,
  }) async {
    final message = await (await _store).getMessageById(
      messageId: messageId,
      chatId: chatId,
    );
    return message == null ? null : _toApp(message);
  }

  @override
  Future<MessageModel?> deleteMessage({
    required String messageId,
    required String chatId,
  }) async {
    final message = await (await _store).deleteMessage(
      messageId: messageId,
      chatId: chatId,
    );
    return message == null ? null : _toApp(message);
  }

  @override
  Future<void> deleteMessages({
    required List<String> messageIds,
    required String chatId,
  }) async {
    await (await _store).deleteMessages(messageIds: messageIds, chatId: chatId);
  }

  @override
  Future<int> getUnReadMessagesCount(String chatId) async {
    return (await _store).getUnReadMessagesCount(chatId);
  }

  @override
  Future<Stream<List<MessageModel>>> getMessagesStream(String chatId) async {
    final stream = await (await _store).getMessagesStream(chatId);
    return stream.map((messages) => messages.map(_toApp).toList());
  }

  @override
  Future<List<MessageModel?>> getUnReadMessages(String chatId) async {
    final messages = await (await _store).getUnReadMessages(chatId);
    return messages.map((m) => m == null ? null : _toApp(m)).toList();
  }

  @override
  Future<List<MessageModel?>> getUnsentMessages(String chatId) async {
    final messages = await (await _store).getUnsentMessages(chatId);
    return messages.map((m) => m == null ? null : _toApp(m)).toList();
  }

  @override
  Future<void> markMessagesAsRead({
    required String lastReadmessageId,
    required String chatId,
  }) async {
    await (await _store).markMessagesAsRead(
      lastReadmessageId: lastReadmessageId,
      chatId: chatId,
    );
  }

  @override
  Future<void> markAllMessagesAsRead({required String chatId}) async {
    await (await _store).markAllMessagesAsRead(chatId: chatId);
  }

  @override
  Future<void> deleteAllMessages(String chatId) async {
    await (await _store).deleteAllMessages(chatId);
  }

  @override
  Future<void> updateMessagesSenderName({
    required String chatId,
    required String coreId,
    required String newSenderName,
  }) async {
    await (await _store).updateMessagesSenderName(
      chatId: chatId,
      coreId: coreId,
      newSenderName: newSenderName,
    );
  }
}
