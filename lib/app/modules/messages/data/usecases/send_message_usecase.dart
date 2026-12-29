import 'dart:convert';
import 'dart:io';

import 'package:heyo/app/modules/messages/data/models/metadatas/file_metadata.dart';
import 'package:heyo/app/modules/messages/data/models/metadatas/image_metadata.dart';
import 'package:heyo/app/modules/messages/data/models/reaction_model.dart';
import 'package:heyo/app/modules/messages/data/models/reply_to_model.dart';
import 'package:heyo/app/modules/messages/connection/connection_repo.dart';
import 'package:heyo/app/modules/messages/connection/rtc_connection_repo.dart';
import 'package:heyo/app/modules/messages/connection/models/data_channel_message_model.dart';
import 'package:heyo/app/modules/shared/data/providers/database/app_database.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:messaging_core/messaging_core.dart' as core;
import 'package:tuple/tuple.dart';

import '../../utils/message_from_type.dart';
import '../message_processor.dart';
import '../models/messages/message_model.dart';
import '../models/metadatas/audio_metadata.dart';
import '../models/metadatas/video_metadata.dart';
import '../repo/messages_abstract_repo.dart';

class SendMessageUseCase {
  SendMessageUseCase({
    required this.messagesRepo,
    required this.connectionRepository,
    required this.processor,
    required this.appDatabaseProvider,
    required this.accountInfo,
  });

  final MessagesAbstractRepo messagesRepo;
  final MessageProcessor processor;
  final ConnectionRepository connectionRepository;
  final AppDatabaseProvider appDatabaseProvider;
  final AccountRepository accountInfo;

  execute(
      {required MessageConnectionType messageConnectionType,
      required SendMessageType sendMessageType,
      required List<String> remoteCoreIds,
      required String chatName,
      bool isUpdate = false,
      MessageModel? messageModel = null}) async {
    Tuple3<MessageModel?, bool, String> messageObject =
        messageFromType(messageType: sendMessageType, messageModel: messageModel);
    MessageModel? msg = messageObject.item1;
    bool isDataBinary = messageObject.item2;
    String messageLocalPath = messageObject.item3;

    if (msg == null) {
      return;
    }
    final rawmessageJson = msg.toJson();

    final processedMessage = await processor.getMessageDetails(
      channelMessageType: ChannelMessageType.message(
        message: rawmessageJson,
        isDataBinary: isDataBinary,
        messageLocalPath: messageLocalPath,
        remoteCoreIds: remoteCoreIds,
        chatId: msg.chatId,
        //TODO : Group chat name
        chatName: chatName,
      ),
    );
    final db = await appDatabaseProvider.database;
    final store = core.MessageStore(db);
    final outbox = core.OutboxStore(db);
    final coreMessage =
        core.messageFromJson(Map<String, dynamic>.from(msg.toJson())).copyWith(
              status: core.MessageStatus.sending,
            );
    await store.transaction((txn) async {
      if (isUpdate) {
        await store.updateMessage(
          message: coreMessage,
          chatId: sendMessageType.chatId,
          client: txn,
        );
      } else {
        await store.createMessage(
          message: coreMessage,
          chatId: sendMessageType.chatId,
          client: txn,
        );
      }
      final selfId = await accountInfo.getUserAddress() ?? '';
      for (final remoteId in remoteCoreIds) {
        if (remoteId.isEmpty || remoteId == selfId) {
          continue;
        }
        await outbox.put(
          core.OutboxRow(
            chatId: sendMessageType.chatId,
            messageId: msg.messageId,
            recipientId: remoteId,
            kind: core.OutboxKind.message,
            payload: Map<String, dynamic>.from(processedMessage.messageJson),
            operationId: msg.messageId,
          ),
          client: txn,
        );
      }
    });

    if (isDataBinary && messageLocalPath.isNotEmpty) {
      final file = File(messageLocalPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final repo = connectionRepository;
        if (repo is RTCMessagingConnectionRepository) {
          await repo.sendBinaryFile(
            bytes: bytes,
            filename: file.uri.pathSegments.last,
            meta: Map<String, dynamic>.from(msg.toJson()),
            remoteCoreIds: remoteCoreIds,
          );
        }
      }
    } else {
      await connectionRepository.sendTextMessage(
        messageConnectionType: messageConnectionType,
        text: jsonEncode(processedMessage.messageJson),
        remoteCoreIds: remoteCoreIds,
      );
    }
  }
}

class SendMessageType {
  final ReplyToModel? replyTo;
  final String chatId;
  final Map<String, ReactionModel> reactions;

  SendMessageType(
      {required this.replyTo,
      required this.chatId,
      this.reactions = const <String, ReactionModel>{}});

  factory SendMessageType.text({
    required String text,
    required ReplyToModel? replyTo,
    required String chatId,
  }) = SendTextMessage;

  factory SendMessageType.audio(
      {required String path,
      required AudioMetadata metadata,
      required ReplyToModel? replyTo,
      required String chatId}) = SendAudioMessage;

  factory SendMessageType.location(
      {required double lat,
      required double long,
      required String address,
      required ReplyToModel? replyTo,
      required String chatId}) = SendLocationMessage;

  factory SendMessageType.liveLocation(
      {required double startLat,
      required double startLong,
      required Duration duration,
      required ReplyToModel? replyTo,
      required String chatId}) = SendLiveLocationMessage;

  factory SendMessageType.image(
      {required String path,
      required ImageMetadata metadata,
      required ReplyToModel? replyTo,
      required String chatId}) = SendImageMessage;

  factory SendMessageType.video(
      {required String path,
      required VideoMetadata metadata,
      required ReplyToModel? replyTo,
      required String chatId}) = SendVideoMessage;

  factory SendMessageType.file(
      {required FileMetaData metadata,
      required ReplyToModel? replyTo,
      required String chatId}) = SendFileMessage;
}

class SendTextMessage extends SendMessageType {
  final String text;

  SendTextMessage({
    required this.text,
    required super.replyTo,
    required super.chatId,
  });
}

class SendAudioMessage extends SendMessageType {
  final String path;
  final AudioMetadata metadata;

  SendAudioMessage({
    required this.path,
    required this.metadata,
    required super.replyTo,
    required super.chatId,
  });
}

class SendLocationMessage extends SendMessageType {
  final double lat;
  final double long;
  final String address;

  SendLocationMessage(
      {required this.lat,
      required this.long,
      required this.address,
      required super.replyTo,
      required super.chatId});
}

class SendLiveLocationMessage extends SendMessageType {
  final double startLat;
  final double startLong;
  final Duration duration;

  SendLiveLocationMessage(
      {required this.startLat,
      required this.startLong,
      required this.duration,
      required super.replyTo,
      required super.chatId});
}

class SendImageMessage extends SendMessageType {
  final String path;
  final ImageMetadata metadata;

  SendImageMessage({
    required this.path,
    required this.metadata,
    required super.replyTo,
    required super.chatId,
  });
}

class SendVideoMessage extends SendMessageType {
  final String path;
  final VideoMetadata metadata;

  SendVideoMessage({
    required this.path,
    required this.metadata,
    required super.replyTo,
    required super.chatId,
  });
}

class SendFileMessage extends SendMessageType {
  final FileMetaData metadata;

  SendFileMessage({
    required this.metadata,
    required super.replyTo,
    required super.chatId,
  });
}
