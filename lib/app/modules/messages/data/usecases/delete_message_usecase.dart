import 'dart:convert';

import 'package:heyo/app/modules/messages/data/models/messages/delete_message_model.dart';
import 'package:heyo/app/modules/messages/connection/connection_repo.dart';
import 'package:heyo/app/modules/messages/connection/models/data_channel_message_model.dart';
import 'package:heyo/app/modules/shared/data/providers/database/app_database.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:messaging_core/messaging_core.dart' as core;

import '../message_processor.dart';
import '../models/messages/message_model.dart';
import '../repo/messages_abstract_repo.dart';

class DeleteMessageUseCase {
  final MessagesAbstractRepo messagesRepo;
  final ConnectionRepository connectionRepository;
  final MessageProcessor processor;
  final AppDatabaseProvider appDatabaseProvider;
  final AccountRepository accountInfo;

  DeleteMessageUseCase({
    required this.messagesRepo,
    required this.connectionRepository,
    required this.processor,
    required this.appDatabaseProvider,
    required this.accountInfo,
  });

  Future<void> execute({
    required MessageConnectionType messageConnectionType,
    required DeleteMessageType deleteMessageType,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    switch (deleteMessageType.runtimeType) {
      case DeleteLocalMessages:
        final localMessages = (deleteMessageType as DeleteLocalMessages).selectedMessages;
        await deleteLocalMessages(localMessages: localMessages, chatId: deleteMessageType.chatId);
        break;

      case DeleteRemoteMessages:
        final remoteMessages = (deleteMessageType as DeleteRemoteMessages).selectedMessages;

        await deleteRemoteMessages(
          messageConnectionType: messageConnectionType,
          remoteMessages: remoteMessages,
          chatId: deleteMessageType.chatId,
          remoteCoreIds: remoteCoreIds,
          chatName: chatName,
        );
        break;
    }
  }

  Future<void> deleteLocalMessages({
    required List<MessageModel> localMessages,
    required String chatId,
  }) async {
    final messageIds = localMessages.map((e) => e.messageId).toList();
    await messagesRepo.deleteMessages(messageIds: messageIds, chatId: chatId);
  }

  Future<void> deleteRemoteMessages({
    required MessageConnectionType messageConnectionType,
    required List<MessageModel> remoteMessages,
    required String chatId,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    final messageIds = remoteMessages.map((e) => e.messageId).toList();

    final deleteMessagesJson = DeleteMessageModel(messageIds: messageIds).toJson();

    final processedMessage = await processor.getMessageDetails(
      channelMessageType: ChannelMessageType.delete(
        message: deleteMessagesJson,
        remoteCoreIds: remoteCoreIds,
        chatId: chatId,
        chatName: chatName,
      ),
    );

    final db = await appDatabaseProvider.database;
    final store = core.MessageStore(db);
    final outbox = core.OutboxStore(db);
    await store.transaction((txn) async {
      await store.deleteMessages(
        messageIds: messageIds,
        chatId: chatId,
        client: txn,
      );
      final selfId = await accountInfo.getUserAddress() ?? '';
      for (final remoteId in remoteCoreIds) {
        if (remoteId.isEmpty || remoteId == selfId) {
          continue;
        }
        for (final messageId in messageIds) {
          await outbox.put(
            core.OutboxRow(
              chatId: chatId,
              messageId: messageId,
              recipientId: remoteId,
              kind: core.OutboxKind.delete,
              payload: Map<String, dynamic>.from(processedMessage.messageJson),
              operationId: messageId,
            ),
            client: txn,
          );
        }
      }
    });

    await connectionRepository.sendTextMessage(
      messageConnectionType: messageConnectionType,
      text: jsonEncode(processedMessage.messageJson),
      remoteCoreIds: remoteCoreIds,
    );
  }
}

class DeleteMessageType {
  DeleteMessageType({required this.chatId});

  factory DeleteMessageType.forMe({
    required List<MessageModel> selectedMessages,
    required String chatId,
  }) = DeleteLocalMessages;

  factory DeleteMessageType.forEveryone({
    required List<MessageModel> selectedMessages,
    required String chatId,
  }) = DeleteRemoteMessages;
  final String chatId;
}

class DeleteLocalMessages extends DeleteMessageType {
  DeleteLocalMessages({
    required super.chatId,
    required this.selectedMessages,
  });
  final List<MessageModel> selectedMessages;
}

class DeleteRemoteMessages extends DeleteMessageType {
  DeleteRemoteMessages({
    required super.chatId,
    required this.selectedMessages,
  });
  final List<MessageModel> selectedMessages;
}
