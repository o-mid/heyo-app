import 'dart:convert';
import 'dart:typed_data';

import 'reaction.dart';
import 'reply_to.dart';

enum MessageContentType {
  text,
  image,
  video,
  audio,
  file,
  call,
  location,
  liveLocation,
  multiMedia,
}

enum MessageStatus {
  sending,
  sent,
  delivered,
  read,
  failed,
}

extension MessageStatusX on MessageStatus {
  MessageStatus readStatus() => MessageStatus.read;
  MessageStatus deliveredStatus() => MessageStatus.delivered;
}

abstract class MessageModel {
  static const statusSerializedName = 'status';
  static const typeSerializedName = 'type';
  static const messageIdSerializedName = 'messageId';
  static const chatIdSerializedName = 'chatId';
  static const timestampSerializedName = 'timestamp';
  static const replyToSerializedName = 'replyTo';
  static const reactionsSerializedName = 'reactions';
  static const senderNameSerializedName = 'senderName';
  static const senderAvatarSerializedName = 'senderAvatar';
  static const isFromMeSerializedName = 'isFromMe';
  static const isForwardedSerializedName = 'isForwarded';

  final MessageStatus status;
  final MessageContentType type;
  final String messageId;
  final String chatId;
  final DateTime timestamp;
  final ReplyToModel? replyTo;
  final Map<String, ReactionModel> reactions;
  final String senderName;
  final String senderAvatar;
  final bool isFromMe;
  final bool isForwarded;
  final bool isSelected;

  MessageModel({
    required this.messageId,
    required this.chatId,
    required this.timestamp,
    required this.senderName,
    required this.senderAvatar,
    required this.type,
    this.status = MessageStatus.sending,
    this.isFromMe = false,
    this.isSelected = false,
    this.isForwarded = false,
    this.replyTo,
    this.reactions = const {},
  });

  MessageModel copyWith({
    String? messageId,
    String? chatId,
    MessageStatus? status,
    DateTime? timestamp,
    MessageContentType? type,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    bool clearReply = false,
    String? senderAvatar,
    String? senderName,
  });

  Map<String, dynamic> toJson();
}

Map<String, ReactionModel> _reactionsFromMap(dynamic raw) {
  if (raw == null) {
    return <String, ReactionModel>{};
  }
  return (raw as Map<String, dynamic>).map(
    (k, v) => MapEntry(k, ReactionModel.fromJson(v as Map<String, dynamic>)),
  );
}

Map<String, ReactionModel> _reactionsFromEncoded(dynamic raw) {
  return (jsonDecode(raw as String) as Map<String, dynamic>).map(
    (k, v) => MapEntry(k, ReactionModel.fromJson(v as Map<String, dynamic>)),
  );
}

ReplyToModel? _replyFromJson(dynamic raw) {
  if (raw == null) {
    return null;
  }
  return ReplyToModel.fromJson(raw as Map<String, dynamic>);
}

class TextMessageModel extends MessageModel {
  static const textSerializedName = 'text';
  final String text;

  TextMessageModel({
    required this.text,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.status = MessageStatus.sending,
    super.isFromMe = false,
    super.isForwarded = false,
    super.type = MessageContentType.text,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  TextMessageModel copyWith({
    String? text,
    String? messageId,
    String? chatId,
    MessageStatus? status,
    MessageContentType? type,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    String? senderAvatar,
    bool clearReply = false,
    String? senderName,
  }) {
    return TextMessageModel(
      text: text ?? this.text,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory TextMessageModel.fromJson(Map<String, dynamic> json) =>
      TextMessageModel(
        text: json[textSerializedName],
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions: json[MessageModel.reactionsSerializedName] == null
            ? <String, ReactionModel>{}
            : _reactionsFromMap(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        textSerializedName: text,
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName:
            reactions.map((k, v) => MapEntry<String, dynamic>(k, v.toJson())),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class ImageMetadata {
  static const widthSerializedName = 'width';
  static const heightSerializedName = 'height';
  final double width;
  final double height;
  ImageMetadata({required this.width, required this.height});
  factory ImageMetadata.fromJson(Map<String, dynamic> json) => ImageMetadata(
        width: (json[widthSerializedName] as num).toDouble(),
        height: (json[heightSerializedName] as num).toDouble(),
      );
  Map<String, dynamic> toJson() => {
        widthSerializedName: width,
        heightSerializedName: height,
      };
}

class ImageMessageModel extends MessageModel {
  static const urlSerializedName = 'url';
  static const metadataSerializedName = 'metadata';
  static const isLocalSerializedName = 'isLocal';
  final String url;
  final ImageMetadata metadata;
  final bool isLocal;

  ImageMessageModel({
    required this.url,
    required this.isLocal,
    required this.metadata,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.status = MessageStatus.sending,
    super.type = MessageContentType.image,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  ImageMessageModel copyWith({
    String? url,
    bool? isLocal,
    String? messageId,
    String? chatId,
    MessageStatus? status,
    DateTime? timestamp,
    MessageContentType? type,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    bool clearReply = false,
    String? senderAvatar,
    String? senderName,
  }) {
    return ImageMessageModel(
      url: url ?? this.url,
      isLocal: isLocal ?? this.isLocal,
      metadata: metadata,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory ImageMessageModel.fromJson(Map<String, dynamic> json) =>
      ImageMessageModel(
        url: json[urlSerializedName],
        metadata:
            ImageMetadata.fromJson(json[metadataSerializedName] as Map<String, dynamic>),
        isLocal: json[isLocalSerializedName] as bool,
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        urlSerializedName: url,
        metadataSerializedName: metadata.toJson(),
        isLocalSerializedName: isLocal,
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class VideoMetadata {
  static const durationInSecondsSerializedName = 'durationInSeconds';
  static const thumbnailUrlSerializedName = 'thumbnailUrl';
  static const isLocalSerializedName = 'isLocal';
  static const thumbnailBytesSerializedName = 'thumbnailBytes';
  static const widthSerializedName = 'width';
  static const heightSerializedName = 'height';
  final int durationInSeconds;
  final String thumbnailUrl;
  final bool isLocal;
  Uint8List? thumbnailBytes;
  final double width;
  final double height;

  VideoMetadata({
    required this.durationInSeconds,
    required this.thumbnailUrl,
    required this.width,
    required this.height,
    required this.isLocal,
    this.thumbnailBytes,
  });

  factory VideoMetadata.fromJson(Map<String, dynamic> json) => VideoMetadata(
        durationInSeconds: json[durationInSecondsSerializedName] as int,
        thumbnailUrl: json[thumbnailUrlSerializedName],
        isLocal: json[isLocalSerializedName] as bool,
        thumbnailBytes: json[thumbnailBytesSerializedName] == null
            ? null
            : Uint8List.fromList(
                List<int>.from(
                    json[thumbnailBytesSerializedName] as Iterable<dynamic>),
              ),
        width: (json[widthSerializedName] as num).toDouble(),
        height: (json[heightSerializedName] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        durationInSecondsSerializedName: durationInSeconds,
        thumbnailUrlSerializedName: thumbnailUrl,
        isLocalSerializedName: isLocal,
        thumbnailBytesSerializedName: thumbnailBytes?.toList(),
        widthSerializedName: width,
        heightSerializedName: height,
      };
}

class VideoMessageModel extends MessageModel {
  static const urlSerializedName = 'url';
  static const metadataSerializedName = 'metadata';
  final String url;
  final VideoMetadata metadata;

  VideoMessageModel({
    required this.url,
    required this.metadata,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.type = MessageContentType.video,
    super.status = MessageStatus.sending,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  VideoMessageModel copyWith({
    String? messageId,
    String? chatId,
    String? url,
    MessageStatus? status,
    bool? isLocal,
    DateTime? timestamp,
    MessageContentType? type,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    bool clearReply = false,
    String? senderAvatar,
    String? senderName,
  }) {
    return VideoMessageModel(
      url: url ?? this.url,
      metadata: metadata,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory VideoMessageModel.fromJson(Map<String, dynamic> json) =>
      VideoMessageModel(
        url: json[urlSerializedName],
        metadata: VideoMetadata.fromJson(
            json[metadataSerializedName] as Map<String, dynamic>),
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        urlSerializedName: url,
        metadataSerializedName: metadata.toJson(),
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class AudioMetadata {
  static const durationInSecondsSerializedName = 'durationInSeconds';
  final int durationInSeconds;
  AudioMetadata({required this.durationInSeconds});
  factory AudioMetadata.fromJson(Map<String, dynamic> json) => AudioMetadata(
        durationInSeconds: json[durationInSecondsSerializedName] as int,
      );
  Map<String, dynamic> toJson() => {
        durationInSecondsSerializedName: durationInSeconds,
      };
}

class AudioMessageModel extends MessageModel {
  static const urlSerializedName = 'url';
  static const localUrlSerializedName = 'localUrl';
  static const metadataSerializedName = 'metadata';
  final String url;
  final String? localUrl;
  final AudioMetadata metadata;

  AudioMessageModel({
    required this.url,
    this.localUrl,
    required this.metadata,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.status = MessageStatus.sending,
    super.type = MessageContentType.audio,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  AudioMessageModel copyWith({
    String? localUrl,
    String? messageId,
    String? chatId,
    MessageStatus? status,
    MessageContentType? type,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    bool clearReply = false,
    String? senderAvatar,
    String? senderName,
  }) {
    return AudioMessageModel(
      url: url,
      localUrl: localUrl ?? this.localUrl,
      metadata: metadata,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      type: type ?? this.type,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
    );
  }

  factory AudioMessageModel.fromJson(Map<String, dynamic> json) =>
      AudioMessageModel(
        url: json[urlSerializedName],
        localUrl: json[localUrlSerializedName],
        metadata: AudioMetadata.fromJson(
            json[metadataSerializedName] as Map<String, dynamic>),
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        urlSerializedName: url,
        localUrlSerializedName: localUrl,
        metadataSerializedName: metadata.toJson(),
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class FileMetaData {
  static const pathSerializedName = 'path';
  static const nameSerializedName = 'name';
  static const extensionSerializedName = 'extension';
  static const sizeSerializedName = 'size';
  static const timestampSerializedName = 'timestamp';
  static const isImageSerializedName = 'isImage';
  final String path;
  final String name;
  final String extension;
  final String size;
  final DateTime timestamp;
  final bool isImage;

  FileMetaData({
    required this.path,
    required this.name,
    required this.extension,
    required this.size,
    required this.timestamp,
    required this.isImage,
  });

  factory FileMetaData.fromJson(Map<String, dynamic> json) => FileMetaData(
        path: json[pathSerializedName],
        name: json[nameSerializedName],
        extension: json[extensionSerializedName],
        size: json[sizeSerializedName],
        timestamp: DateTime.parse(json[timestampSerializedName]),
        isImage: json[isImageSerializedName] as bool,
      );

  Map<String, dynamic> toJson() => {
        pathSerializedName: path,
        nameSerializedName: name,
        extensionSerializedName: extension,
        sizeSerializedName: size,
        timestampSerializedName: timestamp.toIso8601String(),
        isImageSerializedName: isImage,
      };
}

class FileMessageModel extends MessageModel {
  static const metadataSerializedName = 'metadata';
  final FileMetaData metadata;

  FileMessageModel({
    required this.metadata,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.type = MessageContentType.file,
    super.status = MessageStatus.sending,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  FileMessageModel copyWith({
    String? messageId,
    String? chatId,
    MessageStatus? status,
    FileMetaData? metadata,
    bool? isLocal,
    MessageContentType? type,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    String? senderAvatar,
    bool? isSelected,
    bool clearReply = false,
    String? senderName,
  }) {
    return FileMessageModel(
      metadata: metadata ?? this.metadata,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory FileMessageModel.fromJson(Map<String, dynamic> json) =>
      FileMessageModel(
        metadata: FileMetaData.fromJson(
            json[metadataSerializedName] as Map<String, dynamic>),
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        metadataSerializedName: metadata.toJson(),
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

enum CallMessageStatus { missed, declined }

enum CallMessageType { audio, video }

class CallMessageModel extends MessageModel {
  static const callStatusSerializedName = 'callStatus';
  static const callTypeSerializedName = 'callType';
  final CallMessageStatus callStatus;
  final CallMessageType callType;

  CallMessageModel({
    required this.callStatus,
    this.callType = CallMessageType.audio,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.status = MessageStatus.sending,
    super.type = MessageContentType.call,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  CallMessageModel copyWith({
    String? messageId,
    String? chatId,
    MessageStatus? status,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    MessageContentType? type,
    bool clearReply = false,
    String? senderAvatar,
    String? senderName,
  }) {
    return CallMessageModel(
      callStatus: callStatus,
      callType: callType,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory CallMessageModel.fromJson(Map<String, dynamic> json) =>
      CallMessageModel(
        callStatus:
            CallMessageStatus.values.byName(json[callStatusSerializedName]),
        callType: CallMessageType.values.byName(json[callTypeSerializedName]),
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        callStatusSerializedName: callStatus.name,
        callTypeSerializedName: callType.name,
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class LocationMessageModel extends MessageModel {
  static const latitudeSerializedName = 'latitude';
  static const longitudeSerializedName = 'longitude';
  static const addressSerializedName = 'address';
  final double latitude;
  final double longitude;
  final String address;

  LocationMessageModel({
    required this.latitude,
    required this.longitude,
    required this.address,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.status = MessageStatus.sending,
    super.type = MessageContentType.location,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  MessageModel copyWith({
    String? messageId,
    String? chatId,
    MessageStatus? status,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    String? senderAvatar,
    bool? isForwarded,
    bool? isSelected,
    bool clearReply = false,
    MessageContentType? type,
    String? senderName,
  }) {
    return LocationMessageModel(
      address: address,
      latitude: latitude,
      longitude: longitude,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory LocationMessageModel.fromJson(Map<String, dynamic> json) =>
      LocationMessageModel(
        latitude: (json[latitudeSerializedName] as num).toDouble(),
        longitude: (json[longitudeSerializedName] as num).toDouble(),
        address: json[addressSerializedName],
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        latitudeSerializedName: latitude,
        longitudeSerializedName: longitude,
        addressSerializedName: address,
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class LiveLocationMessageModel extends MessageModel {
  static const latitudeSerializedName = 'latitude';
  static const longitudeSerializedName = 'longitude';
  static const endTimeSerializedName = 'endTime';
  final double latitude;
  final double longitude;
  final DateTime endTime;

  LiveLocationMessageModel({
    required this.latitude,
    required this.longitude,
    required this.endTime,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.senderName,
    required super.senderAvatar,
    super.status = MessageStatus.sending,
    super.type = MessageContentType.liveLocation,
    super.isFromMe = false,
    super.isForwarded = false,
    super.isSelected = false,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  MessageModel copyWith({
    DateTime? endTime,
    String? messageId,
    String? chatId,
    MessageStatus? status,
    MessageContentType? type,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    String? senderAvatar,
    bool clearReply = false,
    String? senderName,
  }) {
    return LiveLocationMessageModel(
      latitude: latitude,
      longitude: longitude,
      endTime: endTime ?? this.endTime,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      status: status ?? this.status,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      isSelected: isSelected ?? this.isSelected,
      reactions: reactions ?? this.reactions,
      replyTo: clearReply ? null : replyTo,
      type: type ?? this.type,
    );
  }

  factory LiveLocationMessageModel.fromJson(Map<String, dynamic> json) =>
      LiveLocationMessageModel(
        latitude: (json[latitudeSerializedName] as num).toDouble(),
        longitude: (json[longitudeSerializedName] as num).toDouble(),
        endTime: DateTime.parse(json[endTimeSerializedName]),
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        latitudeSerializedName: latitude,
        longitudeSerializedName: longitude,
        endTimeSerializedName: endTime.toIso8601String(),
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

class MultiMediaMessageModel extends MessageModel {
  static const mediaListSerializedName = 'mediaList';
  final List<dynamic> mediaList;

  MultiMediaMessageModel({
    required this.mediaList,
    required super.messageId,
    required super.chatId,
    required super.timestamp,
    required super.isFromMe,
    required super.senderName,
    required super.senderAvatar,
    super.isForwarded,
    super.isSelected,
    super.status = MessageStatus.sending,
    super.type = MessageContentType.multiMedia,
    super.replyTo,
    super.reactions = const <String, ReactionModel>{},
  });

  @override
  MultiMediaMessageModel copyWith({
    List<ImageMessageModel>? mediaList,
    String? messageId,
    String? chatId,
    MessageStatus? status,
    MessageContentType? type,
    DateTime? timestamp,
    Map<String, ReactionModel>? reactions,
    bool clearReply = false,
    bool? isFromMe,
    bool? isForwarded,
    bool? isSelected,
    String? senderName,
    String? senderAvatar,
  }) {
    return MultiMediaMessageModel(
      mediaList: mediaList ?? this.mediaList,
      messageId: messageId ?? this.messageId,
      chatId: chatId ?? this.chatId,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      reactions: reactions ?? this.reactions,
      status: status ?? this.status,
      replyTo: clearReply ? null : replyTo,
      isFromMe: isFromMe ?? this.isFromMe,
      isForwarded: isForwarded ?? this.isForwarded,
      type: type ?? this.type,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  factory MultiMediaMessageModel.fromJson(Map<String, dynamic> json) =>
      MultiMediaMessageModel(
        mediaList: List<dynamic>.from(
          (json[mediaListSerializedName] as List<dynamic>)
              .map((x) => messageFromJson(x as Map<String, dynamic>)),
        ),
        messageId: json[MessageModel.messageIdSerializedName],
        chatId: json[MessageModel.chatIdSerializedName],
        timestamp: DateTime.parse(json[MessageModel.timestampSerializedName]),
        senderName: json[MessageModel.senderNameSerializedName],
        senderAvatar: json[MessageModel.senderAvatarSerializedName],
        status: MessageStatus.values
            .byName(json[MessageModel.statusSerializedName]),
        type: MessageContentType.values
            .byName(json[MessageModel.typeSerializedName]),
        isFromMe: json[MessageModel.isFromMeSerializedName] as bool,
        isForwarded: json[MessageModel.isForwardedSerializedName] as bool,
        reactions:
            _reactionsFromEncoded(json[MessageModel.reactionsSerializedName]),
        replyTo: _replyFromJson(json[MessageModel.replyToSerializedName]),
      );

  @override
  Map<String, dynamic> toJson() => {
        mediaListSerializedName:
            List<dynamic>.from(mediaList.map((x) => x.toJson())),
        MessageModel.messageIdSerializedName: messageId,
        MessageModel.chatIdSerializedName: chatId,
        MessageModel.timestampSerializedName: timestamp.toIso8601String(),
        MessageModel.senderNameSerializedName: senderName,
        MessageModel.senderAvatarSerializedName: senderAvatar,
        MessageModel.statusSerializedName: status.name,
        MessageModel.typeSerializedName: type.name,
        MessageModel.isFromMeSerializedName: isFromMe,
        MessageModel.isForwardedSerializedName: isForwarded,
        MessageModel.reactionsSerializedName: jsonEncode(reactions),
        MessageModel.replyToSerializedName: replyTo?.toJson(),
      };
}

MessageModel messageFromJson(Map<String, dynamic> json) {
  final typeString = json[MessageModel.typeSerializedName];
  final type = MessageContentType.values.byName(typeString as String);
  switch (type) {
    case MessageContentType.text:
      return TextMessageModel.fromJson(json);
    case MessageContentType.image:
      return ImageMessageModel.fromJson(json);
    case MessageContentType.video:
      return VideoMessageModel.fromJson(json);
    case MessageContentType.audio:
      return AudioMessageModel.fromJson(json);
    case MessageContentType.file:
      return FileMessageModel.fromJson(json);
    case MessageContentType.call:
      return CallMessageModel.fromJson(json);
    case MessageContentType.location:
      return LocationMessageModel.fromJson(json);
    case MessageContentType.liveLocation:
      return LiveLocationMessageModel.fromJson(json);
    case MessageContentType.multiMedia:
      return MultiMediaMessageModel.fromJson(json);
  }
}
