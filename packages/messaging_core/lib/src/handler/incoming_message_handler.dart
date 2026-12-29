import 'dart:convert';

import '../clock.dart';
import '../models/chat_record.dart';
import '../models/confirm_message.dart';
import '../models/delete_message.dart';
import '../models/message.dart';
import '../models/reaction.dart';
import '../models/update_message.dart';
import '../models/wrapped_message.dart';
import '../ports/data_sender.dart';
import '../store/chat_directory.dart';
import '../store/message_store.dart';
import '../store/outbox_store.dart';
import '../store/reaction_op_store.dart';
import '../store/receipt_store.dart';

class IncomingResult {
  IncomingResult({
    this.dropped = false,
    this.dropReason,
    this.confirmJson,
  });

  final bool dropped;
  final String? dropReason;
  final String? confirmJson;
}

/// Incoming save/delete/update/confirm handling, with membership checks,
/// reaction merge, per-recipient receipts, and an outbox for deletes and reactions.
class IncomingMessageHandler {
  IncomingMessageHandler({
    required this.messages,
    required this.chats,
    required this.selfCoreId,
    required this.clock,
    this.sender,
    ReceiptStore? receipts,
    OutboxStore? outbox,
    ReactionOpStore? reactionOps,
  })  : receipts = receipts ?? ReceiptStore(messages.db),
        outbox = outbox ?? OutboxStore(messages.db),
        reactionOps = reactionOps ?? ReactionOpStore(messages.db);

  final MessageStore messages;
  final ChatDirectory chats;
  final String selfCoreId;
  final Clock clock;
  final DataSender? sender;
  final ReceiptStore receipts;
  final OutboxStore outbox;
  final ReactionOpStore reactionOps;
  int _reactionSeq = 0;

  Future<List<OutboxRow>> pendingOutbox(String chatId) =>
      outbox.pendingForChat(chatId);

  Future<IncomingResult> handleRaw({
    required String remoteCoreId,
    required String raw,
  }) async {
    late final Map<String, dynamic> json;
    try {
      json = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return IncomingResult(dropped: true, dropReason: 'bad json');
    }
    return handleJson(remoteCoreId: remoteCoreId, receivedJson: json);
  }

  Future<IncomingResult> handleJson({
    required String remoteCoreId,
    required Map<String, dynamic> receivedJson,
  }) async {
    late final WrappedMessageModel wrapped;
    try {
      wrapped = WrappedMessageModel.fromJson(receivedJson);
    } catch (_) {
      return IncomingResult(dropped: true, dropReason: 'bad payload');
    }

    if (!await _peerMayAct(remoteCoreId, wrapped)) {
      return IncomingResult(dropped: true, dropReason: 'peer not in chat');
    }

    // Copy so createChatModel cannot mutate the payload list the caller still holds.
    final remoteCoreIds = List<String>.from(wrapped.remoteCoreIds);

    await createChatModel(
      chatId: wrapped.chatId,
      chatName: wrapped.chatName,
      remoteCoreIds: remoteCoreIds,
    );

    final newRemoteCoreIds = List<String>.from(remoteCoreIds);
    if (newRemoteCoreIds.contains(selfCoreId)) {
      newRemoteCoreIds.remove(selfCoreId);
    }
    final isGroupChat = newRemoteCoreIds.length > 1;

    try {
      switch (wrapped.dataChannelMessagetype) {
        case MessageType.message:
          final confirmation = await saveReceivedMessage(
            receivedMessageJson: wrapped.message,
            chatId: wrapped.chatId,
            coreId: remoteCoreId,
            isGroupChat: isGroupChat,
            remoteCoreIds: remoteCoreIds,
            chatName: wrapped.chatName,
          );
          final confirmJson = await _sendConfirm(
            messageId: confirmation.messageId,
            status: confirmation.status,
            remoteCoreId: remoteCoreId,
            chatId: wrapped.chatId,
            remoteCoreIds: remoteCoreIds,
            kind: 'message',
            operationId: confirmation.messageId,
          );
          return IncomingResult(confirmJson: confirmJson);
        case MessageType.delete:
          final deleted = await deleteReceivedMessage(
            receivedDeleteJson: wrapped.message,
            chatId: wrapped.chatId,
            remoteCoreId: remoteCoreId,
          );
          String? lastConfirm;
          for (final id in deleted) {
            lastConfirm = await _sendConfirm(
              messageId: id,
              status: ConfirmMessageStatus.delivered,
              remoteCoreId: remoteCoreId,
              chatId: wrapped.chatId,
              remoteCoreIds: remoteCoreIds,
              kind: 'delete',
              operationId: id,
            );
          }
          return IncomingResult(confirmJson: lastConfirm);
        case MessageType.update:
          final incomingSeq = wrapped.operationSeq;
          final updated = await updateReceivedMessage(
            receivedUpdateJson: wrapped.message,
            chatId: wrapped.chatId,
            remoteCoreId: remoteCoreId,
            incomingSeq: incomingSeq,
          );
          if (updated.stale) {
            final staleId = updated.messageId;
            if (staleId == null) {
              return IncomingResult(
                dropped: true,
                dropReason: 'stale reaction',
              );
            }
            final confirmJson = await _sendConfirm(
              messageId: staleId,
              status: ConfirmMessageStatus.delivered,
              remoteCoreId: remoteCoreId,
              chatId: wrapped.chatId,
              remoteCoreIds: remoteCoreIds,
              kind: 'reaction',
              operationId: wrapped.operationId ?? staleId,
            );
            return IncomingResult(confirmJson: confirmJson);
          }
          final updatedId = updated.messageId;
          if (updatedId == null) {
            return IncomingResult(
              dropped: true,
              dropReason: 'bad inner update',
            );
          }
          final confirmJson = await _sendConfirm(
            messageId: updatedId,
            status: ConfirmMessageStatus.delivered,
            remoteCoreId: remoteCoreId,
            chatId: wrapped.chatId,
            remoteCoreIds: remoteCoreIds,
            kind: 'reaction',
            operationId: wrapped.operationId ?? updatedId,
          );
          return IncomingResult(confirmJson: confirmJson);
        case MessageType.confirm:
          final kind = wrapped.message['kind'] as String?;
          if (kind != null &&
              kind != OutboxKind.message.name &&
              kind != OutboxKind.delete.name &&
              kind != OutboxKind.reaction.name) {
            return IncomingResult(
              dropped: true,
              dropReason: 'bad confirm kind',
            );
          }
          await confirmReceivedMessage(
            receivedconfirmJson: wrapped.message,
            chatId: wrapped.chatId,
            remoteCoreId: remoteCoreId,
          );
          return IncomingResult();
      }
    } catch (_) {
      return IncomingResult(dropped: true, dropReason: 'bad inner payload');
    }
  }

  Future<void> createChatModel({
    required String chatId,
    required String chatName,
    required List<String> remoteCoreIds,
  }) async {
    final currentChatModel = await chats.getChat(chatId);
    var isGroupChat = false;

    if (remoteCoreIds.contains(selfCoreId)) {
      remoteCoreIds.remove(selfCoreId);
    }

    if (remoteCoreIds.length > 1) {
      isGroupChat = true;
      if (chatName == '' && currentChatModel != null) {
        chatName = currentChatModel.name;
      }
    } else if (remoteCoreIds.isNotEmpty) {
      final id = remoteCoreIds.first;
      chatName = chatName.isEmpty
          ? '${id.substring(0, id.length < 4 ? id.length : 4)}...${id.substring(id.length < 4 ? 0 : id.length - 4)}'
          : chatName;
    }

    remoteCoreIds.add(selfCoreId);
    final chatModel = ChatRecord(
      id: chatId,
      name: chatName,
      lastMessage: '',
      lastReadMessageId: '',
      timestamp: clock.now(),
      isGroupChat: isGroupChat,
      participants: remoteCoreIds
          .map((e) => ChatParticipant(coreId: e, chatId: chatId))
          .toList(),
    );

    if (currentChatModel == null) {
      await chats.addChat(chatModel);
    }
  }

  Future<({String messageId, ConfirmMessageStatus status})> saveReceivedMessage({
    required Map<String, dynamic> receivedMessageJson,
    required String chatId,
    required String coreId,
    required bool isGroupChat,
    required String chatName,
    required List<String> remoteCoreIds,
  }) async {
    final receivedMessage = messageFromJson(receivedMessageJson);

    await messages.transaction((txn) async {
      final currentMsg = await messages.getMessageByIdOn(
        client: txn,
        messageId: receivedMessage.messageId,
        chatId: chatId,
      );
      if (currentMsg == null) {
        await messages.createMessage(
          message: receivedMessage.copyWith(
            isFromMe: false,
            status: receivedMessage.status.deliveredStatus(),
            senderAvatar: coreId,
          ),
          chatId: chatId,
          client: txn,
        );
      }
    });

    await updateChatRepo(
      receivedMessage: receivedMessage,
      chatId: chatId,
      chatName: chatName,
      remoteCoreIds: remoteCoreIds,
    );

    return (
      messageId: receivedMessage.messageId,
      status: ConfirmMessageStatus.delivered,
    );
  }

  Future<bool> peerMayAct({
    required String remoteCoreId,
    required Map<String, dynamic> receivedJson,
  }) async {
    try {
      final wrapped = WrappedMessageModel.fromJson(receivedJson);
      return await _peerMayAct(remoteCoreId, wrapped);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _peerMayAct(
    String remoteCoreId,
    WrappedMessageModel wrapped,
  ) async {
    final chat = await chats.getChat(wrapped.chatId);
    if (chat != null) {
      return chat.coreIds.contains(remoteCoreId);
    }
    // A first message may create a chat, but only when the connected peer is
    // named in the payload. An existing chat is never opened by chatId alone.
    return wrapped.remoteCoreIds.contains(remoteCoreId);
  }

  Future<List<String>> deleteReceivedMessage({
    required Map<String, dynamic> receivedDeleteJson,
    required String chatId,
    required String remoteCoreId,
  }) async {
    final deleteMessage = DeleteMessageModel.fromJson(receivedDeleteJson);
    final allowed = <String>[];
    final confirmIds = <String>[];
    for (final id in deleteMessage.messageIds) {
      final stored = await messages.getMessageById(messageId: id, chatId: chatId);
      if (stored == null) {
        // Already gone. Receiving the delete twice still confirms.
        confirmIds.add(id);
        continue;
      }
      // Outgoing messages store an empty senderAvatar, so ownership is
      // isFromMe plus the connected peer matching the stored sender.
      final peerOwnsIt =
          stored.isFromMe == false && stored.senderAvatar == remoteCoreId;
      if (peerOwnsIt) {
        allowed.add(id);
        confirmIds.add(id);
      }
    }
    if (allowed.isNotEmpty) {
      await messages.deleteMessages(
        messageIds: allowed,
        chatId: chatId,
      );
    }
    return confirmIds;
  }

  Future<({String? messageId, bool stale})> updateReceivedMessage({
    required Map<String, dynamic> receivedUpdateJson,
    required String chatId,
    required String remoteCoreId,
    int? incomingSeq,
  }) async {
    final updateMessage = UpdateMessageModel.fromJson(receivedUpdateJson);
    final messageId = updateMessage.message.messageId;

    return messages.transaction((txn) async {
      if (incomingSeq != null) {
        final last = await reactionOps.lastSeq(
          chatId: chatId,
          messageId: messageId,
          peerId: remoteCoreId,
          client: txn,
        );
        if (incomingSeq <= last) {
          return (messageId: messageId, stale: true);
        }
      }

      final currentMessage = await messages.getMessageByIdOn(
        client: txn,
        messageId: messageId,
        chatId: chatId,
      );
      if (currentMessage == null) {
        if (incomingSeq != null) {
          await reactionOps.setSeq(
            chatId: chatId,
            messageId: messageId,
            peerId: remoteCoreId,
            seq: incomingSeq,
            client: txn,
          );
        }
        return (messageId: messageId, stale: false);
      }

      // A peer may only add or remove its own id. Other users stay as stored.
      final merged = Map<String, ReactionModel>.from(currentMessage.reactions);
      final keys = {
        ...merged.keys,
        ...updateMessage.message.reactions.keys,
      };
      for (final key in keys) {
        final localUsers = merged[key]?.users ?? const <String>[];
        final incomingUsers =
            updateMessage.message.reactions[key]?.users ?? const <String>[];
        final peerHas = incomingUsers.contains(remoteCoreId);
        final users = <String>{
          ...localUsers.where((id) => id != remoteCoreId),
          if (peerHas) remoteCoreId,
        }.toList();
        if (users.isEmpty) {
          merged.remove(key);
        } else {
          merged[key] = ReactionModel(
            users: users,
            isReactedByMe: users.contains(selfCoreId),
          );
        }
      }

      await messages.updateMessage(
        message: currentMessage.copyWith(reactions: merged),
        chatId: chatId,
        client: txn,
      );
      if (incomingSeq != null) {
        await reactionOps.setSeq(
          chatId: chatId,
          messageId: currentMessage.messageId,
          peerId: remoteCoreId,
          seq: incomingSeq,
          client: txn,
        );
      }
      return (messageId: currentMessage.messageId, stale: false);
    });
  }

  Future<void> confirmReceivedMessage({
    required Map<String, dynamic> receivedconfirmJson,
    required String chatId,
    required String remoteCoreId,
  }) async {
    final confirmMessage = ConfirmMessageModel.fromJson(receivedconfirmJson);
    final String messageId = confirmMessage.messageId;
    final kindName = confirmMessage.kind ?? 'message';
    OutboxKind? kind;
    for (final value in OutboxKind.values) {
      if (value.name == kindName) {
        kind = value;
        break;
      }
    }
    if (kind == null) {
      return;
    }

    if (confirmMessage.status == ConfirmMessageStatus.delivered) {
      final removed = await outbox.removeIfOperationMatches(
        chatId: chatId,
        messageId: messageId,
        recipientId: remoteCoreId,
        kind: kind,
        operationId: confirmMessage.operationId,
      );
      if (!removed) {
        return;
      }

      if (kind != OutboxKind.message) {
        return;
      }

      final currentMessage = await messages.getMessageById(
        messageId: messageId,
        chatId: chatId,
      );

      if (currentMessage != null) {
        await receipts.markDelivered(
          chatId: chatId,
          messageId: messageId,
          recipientId: remoteCoreId,
        );
        final chat = await chats.getChat(chatId);
        final needed = (chat?.coreIds ?? const <String>[])
            .where((id) => id != selfCoreId)
            .toSet();
        final got = await receipts.deliveredRecipients(
          chatId: chatId,
          messageId: messageId,
        );
        final allConfirmed = needed.isNotEmpty && needed.every(got.contains);
        if (allConfirmed && currentMessage.status != MessageStatus.read) {
          await messages.updateMessage(
            message: currentMessage.copyWith(status: MessageStatus.delivered),
            chatId: chatId,
          );
        }
      }
    } else {
      final List<MessageModel> chatMessages = await messages.getMessages(chatId);
      final index =
          chatMessages.lastIndexWhere((element) => element.messageId == messageId);

      if (index != -1) {
        final messagesToUpdate = chatMessages
            .sublist(0, index + 1)
            .where(
              (element) =>
                  element.isFromMe == true &&
                  (element.status == MessageStatus.delivered),
            )
            .toList();
        for (var item in messagesToUpdate) {
          await messages.updateMessage(
            message: item.copyWith(status: MessageStatus.read),
            chatId: chatId,
          );
        }
      }
    }
  }

  Future<void> updateChatRepo({
    required MessageModel receivedMessage,
    required String chatId,
    required String chatName,
    required List<String> remoteCoreIds,
  }) async {
    ChatRecord? chatmodel = await chats.getChat(chatId);
    await messages.getUnReadMessagesCount(chatId);

    if (chatmodel != null) {
      chatmodel = chatmodel.copyWith(
        lastMessage: receivedMessage is TextMessageModel
            ? receivedMessage.text
            : receivedMessage.type.name,
        timestamp: receivedMessage.timestamp.toLocal(),
        // Keep the stored group name. The incoming payload is not membership.
        name: chatmodel.name,
      );
      await chats.updateChat(chatmodel);
    }
  }

  Future<String> _sendConfirm({
    required String messageId,
    required ConfirmMessageStatus status,
    required String remoteCoreId,
    required String chatId,
    required List<String> remoteCoreIds,
    required String kind,
    required String operationId,
  }) async {
    final confirmMessageJson = ConfirmMessageModel(
      messageId: messageId,
      status: status,
      kind: kind,
      operationId: operationId,
    ).toJson();
    final wrapped = WrappedMessageModel(
      message: confirmMessageJson,
      dataChannelMessagetype: MessageType.confirm,
      chatId: chatId,
      chatName: (await chats.getChat(chatId))?.name ?? '',
      remoteCoreIds: remoteCoreIds,
    );
    final encoded = jsonEncode(wrapped.toJson());
    await _send(remoteCoreId, encoded);
    return encoded;
  }

  Future<void> _send(String remoteCoreId, String encoded) async {
    final appSender = sender;
    if (appSender == null) {
      return;
    }
    try {
      await appSender.send(remoteCoreId: remoteCoreId, payload: encoded);
    } on StateError {
      // Missing channel: leave the message sending / keep the outbox row.
    }
  }

  Future<void> sendLocalMessage({
    required MessageModel message,
    required String chatId,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    final stored = message.copyWith(status: MessageStatus.sending);
    final wrapped = WrappedMessageModel(
      dataChannelMessagetype: MessageType.message,
      chatName: chatName,
      remoteCoreIds: remoteCoreIds,
      chatId: chatId,
      message: stored.toJson(),
    );
    await messages.transaction((txn) async {
      await messages.createMessage(
        message: stored,
        chatId: chatId,
        client: txn,
      );
      for (final remoteId in remoteCoreIds) {
        if (remoteId == selfCoreId || remoteId.isEmpty) {
          continue;
        }
        await outbox.put(
            OutboxRow(
              chatId: chatId,
              messageId: stored.messageId,
              recipientId: remoteId,
              kind: OutboxKind.message,
              payload: wrapped.toJson(),
              operationId: stored.messageId,
            ),
          client: txn,
        );
      }
    });
    final encoded = jsonEncode(wrapped.toJson());
    for (final remoteId in remoteCoreIds) {
      if (remoteId != selfCoreId && remoteId.isNotEmpty) {
        await _send(remoteId, encoded);
      }
    }
  }

  /// Local send of a delete. The row stays in the outbox until the peer confirms.
  Future<void> deleteForEveryone({
    required String chatId,
    required List<String> messageIds,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    final wrapped = WrappedMessageModel(
      dataChannelMessagetype: MessageType.delete,
      chatName: chatName,
      remoteCoreIds: remoteCoreIds,
      chatId: chatId,
      message: DeleteMessageModel(messageIds: messageIds).toJson(),
    );
    await messages.transaction((txn) async {
      await messages.deleteMessages(
        messageIds: messageIds,
        chatId: chatId,
        client: txn,
      );
      for (final remoteId in remoteCoreIds) {
        if (remoteId == selfCoreId) {
          continue;
        }
        for (final messageId in messageIds) {
          await outbox.put(
            OutboxRow(
              chatId: chatId,
              messageId: messageId,
              recipientId: remoteId,
              kind: OutboxKind.delete,
              payload: wrapped.toJson(),
              operationId: messageId,
            ),
            client: txn,
          );
        }
      }
    });
    final encoded = jsonEncode(wrapped.toJson());
    for (final remoteId in remoteCoreIds) {
      if (remoteId != selfCoreId) {
        await _send(remoteId, encoded);
      }
    }
  }

  /// Local reaction toggle. Current app saves then sends once.
  Future<void> toggleReaction({
    required MessageModel message,
    required String emoji,
    required String chatId,
    required List<String> remoteCoreIds,
    required String chatName,
  }) async {
    var reaction = message.reactions[emoji] ?? ReactionModel();
    bool hasReacted = reaction.users.contains(selfCoreId);
    List<String> updatedUsers = List<String>.from(reaction.users);
    if (hasReacted) {
      updatedUsers.remove(selfCoreId);
    } else {
      updatedUsers.add(selfCoreId);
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
    _reactionSeq += 1;
    final operationId =
        '${message.messageId}-${clock.now().microsecondsSinceEpoch}-$_reactionSeq';
    final wrapped = WrappedMessageModel(
      dataChannelMessagetype: MessageType.update,
      chatName: chatName,
      remoteCoreIds: remoteCoreIds,
      chatId: chatId,
      message: UpdateMessageModel(message: updatedMessage).toJson(),
      operationId: operationId,
      operationSeq: _reactionSeq,
    );
    await messages.transaction((txn) async {
      await messages.updateMessage(
        message: updatedMessage,
        chatId: chatId,
        client: txn,
      );
      for (final remoteId in remoteCoreIds) {
        if (remoteId != selfCoreId) {
          await outbox.put(
            OutboxRow(
              chatId: chatId,
              messageId: message.messageId,
              recipientId: remoteId,
              kind: OutboxKind.reaction,
              payload: wrapped.toJson(),
              operationId: operationId,
            ),
            client: txn,
          );
        }
      }
    });
    final encoded = jsonEncode(wrapped.toJson());
    for (final remoteId in remoteCoreIds) {
      if (remoteId != selfCoreId) {
        await _send(remoteId, encoded);
      }
    }
  }

  Future<void> resendPendingForRecipient(String recipientId) async {
    if (recipientId == selfCoreId || recipientId.isEmpty) {
      await outbox.removeRecipient(recipientId);
      return;
    }
    await outbox.removeRecipient(selfCoreId);
    final rows = await outbox.pendingForRecipient(recipientId);
    for (final row in rows) {
      await _send(recipientId, jsonEncode(row.payload));
    }
  }

  Future<List<MessageModel?>> pendingResend(String chatId) {
    return messages.getUnsentMessages(chatId);
  }
}
