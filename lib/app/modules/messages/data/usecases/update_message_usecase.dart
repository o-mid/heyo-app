import 'dart:convert';
import 'package:heyo/app/modules/messages/data/models/messages/update_message_model.dart';
import 'package:heyo/app/modules/messages/connection/connection_repo.dart';
import 'package:heyo/app/modules/messages/connection/models/data_channel_message_model.dart';
import 'package:heyo/app/modules/shared/data/providers/database/app_database.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:messaging_core/messaging_core.dart' as core;
import '../message_processor.dart';
import '../models/messages/message_model.dart';
import '../models/reaction_model.dart';
import '../repo/messages_abstract_repo.dart';

class UpdateMessageUseCase {
  UpdateMessageUseCase(
      {required this.messagesRepo,
      required this.connectionRepository,
      required this.processor,
      required this.accountInfo,
      required this.appDatabaseProvider});

  final MessagesAbstractRepo messagesRepo;
  final ConnectionRepository connectionRepository;
  final MessageProcessor processor;
  final AccountRepository accountInfo;
  final AppDatabaseProvider appDatabaseProvider;

  Future<void> execute({
    required MessageConnectionType messageConnectionType,
    required UpdateMessageType updateMessageType,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    switch (updateMessageType.runtimeType) {
      case UpdateReactions:
        final message = (updateMessageType as UpdateReactions).selectedMessage;

        final emoji = (updateMessageType).emoji;

        await updateReactions(
          messageConnectionType: messageConnectionType,
          message: message,
          chatId: updateMessageType.chatId,
          emoji: emoji,
          remoteCoreIds: remoteCoreIds,
          chatName: chatName,
        );

        break;
    }
  }

  Future<void> updateReactions({
    required MessageConnectionType messageConnectionType,
    required MessageModel message,
    required String emoji,
    required String chatId,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    final localCoreID = await accountInfo.getUserAddress() ?? "";
    var reaction = message.reactions[emoji] as ReactionModel? ?? ReactionModel();

    bool hasReacted = reaction.users.contains(localCoreID);
    List<String> updatedUsers = List<String>.from(reaction.users);

    if (hasReacted) {
      // If already reacted, remove the reaction
      updatedUsers.remove(localCoreID);
    } else {
      // If not reacted, add the reaction
      updatedUsers.add(localCoreID);
    }

    reaction = reaction.copyWith(
      users: updatedUsers,
      isReactedByMe: !hasReacted,
    );

    var updatedMessage = message.copyWith(
      reactions: {
        ...message.reactions,
        emoji: reaction,
      },
    );

    // Local reaction and outbox rows are written together after the payload exists.

    var updatedMessageJson =
        UpdateMessageModel(message: updatedMessage.copyWith(reactions: updatedMessage.reactions))
            .toJson();

    // await SendDataChannelMessage(messagingConnection: messagingConnection).execute(
    //   remoteCoreId: remoteCoreId,
    //   channelMessageType: ChannelMessageType.update(message: updatedMessageJson),
    // );

    final processedMessage = await processor.getMessageDetails(
      channelMessageType: ChannelMessageType.update(
        message: updatedMessageJson,
        remoteCoreIds: remoteCoreIds,
        chatId: chatId,
        chatName: chatName,
      ),
    );
    final operationSeq = DateTime.now().microsecondsSinceEpoch;
    final operationId = '${message.messageId}-$operationSeq';
    processedMessage.messageJson['operationId'] = operationId;
    processedMessage.messageJson['operationSeq'] = operationSeq;

    final db = await appDatabaseProvider.database;
    final store = core.MessageStore(db);
    final outbox = core.OutboxStore(db);
    final coreUpdated = core.messageFromJson(
      Map<String, dynamic>.from(updatedMessage.toJson()),
    );
    await store.transaction((txn) async {
      await store.updateMessage(
        message: coreUpdated,
        chatId: chatId,
        client: txn,
      );
      for (final remoteId in remoteCoreIds) {
        if (remoteId.isEmpty || remoteId == localCoreID) {
          continue;
        }
        await outbox.put(
          core.OutboxRow(
            chatId: chatId,
            messageId: message.messageId,
            recipientId: remoteId,
            kind: core.OutboxKind.reaction,
            payload: processedMessage.messageJson,
            operationId: operationId,
          ),
          client: txn,
        );
      }
    });

    await connectionRepository.sendTextMessage(
      messageConnectionType: messageConnectionType,
      text: jsonEncode(processedMessage.messageJson),
      remoteCoreIds: remoteCoreIds,
    );
  }
}

class UpdateMessageType {
  final String chatId;

  UpdateMessageType({required this.chatId});

  factory UpdateMessageType.updateReactions({
    required MessageModel selectedMessage,
    required String emoji,
    required String chatId,
  }) = UpdateReactions;
}

class UpdateReactions extends UpdateMessageType {
  final MessageModel selectedMessage;
  final String emoji;

  UpdateReactions({
    required this.selectedMessage,
    required this.emoji,
    required super.chatId,
  });
}
