import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:heyo/app/modules/messages/connection/data/app_chat_directory.dart';
import 'package:heyo/app/modules/messages/connection/models/models.dart';
import 'package:heyo/app/modules/shared/data/providers/database/app_database.dart';
import 'package:messaging_core/messaging_core.dart' as core;
import 'package:heyo/app/modules/messages/data/models/messages/image_message_model.dart';
import 'package:heyo/app/modules/messages/utils/extensions/messageModel.extension.dart';
import 'package:heyo/app/modules/notifications/data/models/notifications_payload_model.dart';
import 'package:heyo/app/modules/shared/data/models/messaging_participant_model.dart';
import 'package:heyo/app/modules/shared/utils/constants/notifications_constant.dart';
import 'package:heyo/modules/features/chats/presentation/models/chat_model/chat_history_model.dart';
import 'package:heyo/modules/features/contact/usecase/get_contact_by_id_use_case.dart';
import 'package:tuple/tuple.dart';

import '../../../../modules/features/chats/domain/chat_history_repo.dart';
import '../../shared/data/repository/account/account_repository.dart';
import '../data/models/messages/confirm_message_model.dart';
import '../data/models/messages/message_model.dart';
import '../data/repo/messages_repo.dart';
import '../utils/message_from_json.dart';
import '../../notifications/controllers/notifications_controller.dart';
import 'models/data_channel_message_model.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

class DataHandler {
  final MessagesRepo messagesRepo;
  final ChatHistoryRepo chatHistoryRepo;
  final NotificationsController notificationsController;
  final GetContactByIdUseCase getContactByIdUseCase;
  final AccountRepository accountInfoRepo;
  final AppDatabaseProvider appDatabaseProvider;

  DataHandler({
    required this.messagesRepo,
    required this.chatHistoryRepo,
    required this.notificationsController,
    required this.getContactByIdUseCase,
    required this.accountInfoRepo,
    required this.appDatabaseProvider,
  });

  Future<core.IncomingMessageHandler> _incomingHandler({
    core.DataSender? sender,
  }) async {
    final db = await appDatabaseProvider.database;
    final selfId = await accountInfoRepo.getUserAddress() ?? '';
    return core.IncomingMessageHandler(
      messages: core.MessageStore(db),
      chats: AppChatDirectory(chatHistoryRepo),
      selfCoreId: selfId,
      clock: const core.SystemClock(),
      sender: sender,
    );
  }

  Future<core.IncomingResult> handleIncoming({
    required String remoteCoreId,
    required Map<String, dynamic> receivedJson,
    core.DataSender? sender,
  }) async {
    String? chatId;
    String? messageId;
    var existed = false;
    try {
      final wrapped = WrappedMessageModel.fromJson(receivedJson);
      chatId = wrapped.chatId;
      if (wrapped.dataChannelMessagetype == MessageType.message) {
        messageId = wrapped.message['messageId'] as String?;
        if (messageId != null) {
          existed = await messagesRepo.getMessageById(
                messageId: messageId,
                chatId: wrapped.chatId,
              ) !=
              null;
        }
      }
    } catch (_) {
      // handleJson drops a bad wrapper with a reason.
    }

    final handler = await _incomingHandler(sender: sender);
    final result = await handler.handleJson(
      remoteCoreId: remoteCoreId,
      receivedJson: receivedJson,
    );
    if (result.dropped || chatId == null || messageId == null || existed) {
      return result;
    }

    final stored = await messagesRepo.getMessageById(
      messageId: messageId,
      chatId: chatId,
    );
    if (stored == null) {
      return result;
    }
    final contact = await getContactByIdUseCase.execute(remoteCoreId);
    if (contact?.name != null) {
      await messagesRepo.updateMessage(
        message: stored.copyWith(senderName: contact!.name),
        chatId: chatId,
      );
    }
    final chat = await chatHistoryRepo.getChat(chatId);
    await notifyReceivedMessage(
      receivedMessage: stored,
      chatId: chatId,
      senderName: contact?.name ?? chat?.name ?? remoteCoreId,
    );
    return result;
  }

  Future<void> resendPendingForRecipient({
    required String recipientId,
    required core.DataSender sender,
  }) async {
    final handler = await _incomingHandler(sender: sender);
    await handler.resendPendingForRecipient(recipientId);
  }

  Future<bool> peerMayAct({
    required String remoteCoreId,
    required Map<String, dynamic> receivedJson,
  }) async {
    final handler = await _incomingHandler();
    return handler.peerMayAct(
      remoteCoreId: remoteCoreId,
      receivedJson: receivedJson,
    );
  }

  createUserChatModel({required String sessioncid}) async {
    final contact = await getContactByIdUseCase.execute(sessioncid);

    final userChatModel = ChatHistoryModel(
      id: sessioncid,
      name: (contact == null)
          ? "${sessioncid.characters.take(4).string}...${sessioncid.characters.takeLast(4).string}"
          : contact.name,
      lastMessage: "",
      lastReadMessageId: "",
      timestamp: DateTime.now(),
      participants: [
        MessagingParticipantModel(
          coreId: sessioncid,
          chatId: sessioncid,
        ),
      ],
    );
    final currentChatModel = await chatHistoryRepo.getChat(userChatModel.id);

    if (currentChatModel == null) {
      await chatHistoryRepo.addChatToHistory(userChatModel);
    } else {
      /*   await chatHistoryRepo.updateChat(userChatModel.copyWith(
        lastMessage: currentChatModel.lastMessage,
        lastReadMessageId: currentChatModel.lastReadMessageId,
        notificationCount: currentChatModel.notificationCount,
        isOnline: true,
      ));*/
    }
  }

  Future<void> createChatModel({
    required String chatId,
    required String chatName,
    required List<String> remoteCoreIds,
  }) async {
    final currentChatModel = await chatHistoryRepo.getChat(chatId);

    var isGroupChat = false;

    final selfCoreId = await accountInfoRepo.getUserAddress();

    remoteCoreIds = List<String>.from(remoteCoreIds);
    if (remoteCoreIds.contains(selfCoreId)) {
      remoteCoreIds.remove(selfCoreId);
    }

    if (remoteCoreIds.length > 1) {
      isGroupChat = true;
      if (chatName == "" && currentChatModel != null) {
        chatName = currentChatModel.name;
      }
    } else {
      final contact = await getContactByIdUseCase.execute(remoteCoreIds.first);
      chatName = (contact == null)
          ? '${remoteCoreIds.first.characters.take(4).string}...${remoteCoreIds.first.characters.takeLast(4).string}'
          : contact.name;
    }

    remoteCoreIds.add(selfCoreId!);
    final chatModel = ChatHistoryModel(
      id: chatId,
      name: chatName,
      lastMessage: "",
      lastReadMessageId: "",
      timestamp: DateTime.now(),
      isGroupChat: isGroupChat,
      participants: remoteCoreIds
          .map((e) => MessagingParticipantModel(coreId: e, chatId: chatId))
          .toList(),
    );

    if (currentChatModel == null) {
      await chatHistoryRepo.addChatToHistory(chatModel);
    } else {
      /*   await chatHistoryRepo.updateChat(userChatModel.copyWith(
        lastMessage: currentChatModel.lastMessage,
        lastReadMessageId: currentChatModel.lastReadMessageId,
        notificationCount: currentChatModel.notificationCount,
        isOnline: true,
      ));*/
    }
  }

  /* Future<void> handleReceivedBinaryData({
    required String remoteCoreId,
    required BinaryFileReceivingState currentBinaryState,
  }) async {
    await HandleReceivedBinaryData(messagesRepo: messagesRepo, chatId: remoteCoreId)
        .execute(state: currentBinaryState, remoteCoreId: remoteCoreId);
  }*/

  Future<Tuple3<String, ConfirmMessageStatus, String>> saveReceivedMessage({
    required Map<String, dynamic> receivedMessageJson,
    required String chatId,
    required String coreId,
    required bool isGroupChat,
    required String chatName,
    required List<String> remoteCoreIds,
  }) async {
    MessageModel receivedMessage = messageFromJson(receivedMessageJson);
    MessageModel? currentMsg = await messagesRepo.getMessageById(
        messageId: receivedMessage.messageId, chatId: chatId);

    bool isNewMessage = (currentMsg == null);
    final contact = await getContactByIdUseCase.execute(coreId);
    final handler = await _incomingHandler();

    await handler.saveReceivedMessage(
      receivedMessageJson: receivedMessageJson,
      chatId: chatId,
      coreId: coreId,
      isGroupChat: isGroupChat,
      remoteCoreIds: List<String>.from(remoteCoreIds),
      chatName: chatName,
    );

    if (isNewMessage && contact?.name != null) {
      final stored = await messagesRepo.getMessageById(
        messageId: receivedMessage.messageId,
        chatId: chatId,
      );
      if (stored != null) {
        await messagesRepo.updateMessage(
          message: stored.copyWith(senderName: contact!.name),
          chatId: chatId,
        );
      }
    }

    await updateChatRepoAndNotify(
      receivedMessage: receivedMessage,
      chatId: chatId,
      notify: isNewMessage,
      chatName: chatName,
      remoteCoreIds: List<String>.from(remoteCoreIds),
    );

    return Tuple3(
      receivedMessage.messageId,
      ConfirmMessageStatus.delivered,
      chatId,
    );
  }

  Future<void> deleteReceivedMessage({
    required Map<String, dynamic> receivedDeleteJson,
    required String chatId,
    required String remoteCoreId,
  }) async {
    final handler = await _incomingHandler();
    await handler.deleteReceivedMessage(
      receivedDeleteJson: receivedDeleteJson,
      chatId: chatId,
      remoteCoreId: remoteCoreId,
    );
  }

  Future<void> updateReceivedMessage({
    required Map<String, dynamic> receivedUpdateJson,
    required String chatId,
    required String remoteCoreId,
  }) async {
    final handler = await _incomingHandler();
    await handler.updateReceivedMessage(
      receivedUpdateJson: receivedUpdateJson,
      chatId: chatId,
      remoteCoreId: remoteCoreId,
    );
  }

  Future<void> confirmReceivedMessage({
    required Map<String, dynamic> receivedconfirmJson,
    required String chatId,
    required String remoteCoreId,
  }) async {
    final handler = await _incomingHandler();
    await handler.confirmReceivedMessage(
      receivedconfirmJson: receivedconfirmJson,
      chatId: chatId,
      remoteCoreId: remoteCoreId,
    );
  }

  Future<void> notifyReceivedMessage({
    required MessageModel receivedMessage,
    required String chatId,
    required String senderName,
  }) async {
    final bigPicture = await _getBigPicture(receivedMessage, chatId);

    final payload =
        _createNotificationPayload(receivedMessage, chatId, senderName);

    await notificationsController.receivedMessageNotify(
      chatId: chatId,
      channelKey: NOTIFICATIONS.messagesChannelKey,
      title: senderName,
      body: receivedMessage.getMessageContent(),
      bigPicture: bigPicture,
      payload: payload.toJson(),
    );
  }

  Future<String?> _getBigPicture(MessageModel message, String chatId) async {
    if (message.type == MessageContentType.image) {
      return ((await messagesRepo.getMessageById(
        messageId: message.messageId,
        chatId: chatId,
      ))! as ImageMessageModel)
          .url;
    }
    return null;
  }

  NotificationsPayloadModel _createNotificationPayload(
      MessageModel receivedMessage, String chatId, String senderName) {
    return NotificationsPayloadModel(
      chatId: chatId,
      messageId: receivedMessage.messageId,
      senderName: senderName,
      replyMsg: receivedMessage.getMessageContent(),
    );
  }

  Future<void> updateChatRepoAndNotify({
    required MessageModel receivedMessage,
    required String chatId,
    required bool notify,
    required String chatName,
    required List<String> remoteCoreIds,
  }) async {
    bool isGroupChat = false;
    ChatHistoryModel? chatmodel = await chatHistoryRepo.getChat(chatId);

    int unReadMessagesCount = await messagesRepo.getUnReadMessagesCount(chatId);

    if (remoteCoreIds.length > 2) {
      isGroupChat = true;
    } else {
      isGroupChat = false;
    }

    chatmodel = chatmodel?.copyWith(
      lastMessage: receivedMessage.getMessageContent(),
      notificationCount: unReadMessagesCount,
      id: chatId,
      timestamp: receivedMessage.timestamp.toLocal(),
      isGroupChat: isGroupChat,
      name: isGroupChat ? chatName : chatmodel.name,
    );

    if (chatmodel != null) {
      await chatHistoryRepo.updateChat(chatmodel);
    }

    if (notify) {
      AppLog.write('notify-received', {'chatId': chatId});

      await notifyReceivedMessage(
        receivedMessage: receivedMessage,
        chatId: chatId,
        senderName: isGroupChat ? chatName : chatmodel!.name,
      );
    }
  }

  Future<String> getMessageJsonEncode({
    required String messageId,
    required ConfirmMessageStatus status,
    required List<String> remoteCoreIds,
    required ChatId chatId,
  }) async {
    final confirmMessageJson = ConfirmMessageModel(
      messageId: messageId,
      status: status,
    ).toJson();
    final dataChannelMessage = WrappedMessageModel(
      message: confirmMessageJson,
      dataChannelMessagetype: MessageType.confirm,
      chatId: chatId,
      chatName: await getChatName(chatId: chatId),
      remoteCoreIds: remoteCoreIds,
    );
    final dataChannelMessageJson = dataChannelMessage.toJson();

    return jsonEncode(dataChannelMessageJson);
  }

  Future<String> getChatName({required String chatId}) async {
    final chatModel = await chatHistoryRepo.getChat(chatId);

    if (chatModel != null) {
      return chatModel.name;
    } else {
      return "";
    }
  }

  Future<String> getSelfCoreId() async {
    final selfCoreId = await accountInfoRepo.getUserAddress();
    return selfCoreId ?? '';
  }
}
