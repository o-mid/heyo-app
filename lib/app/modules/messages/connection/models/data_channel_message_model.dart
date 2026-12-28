enum MessageConnectionType { WIFI_DIRECT, RTC_DATA_CHANNEL }

enum MessageType {
  message,
  update,
  delete,
  confirm,
}

class WrappedMessageModel {
  factory WrappedMessageModel.fromJson(Map<String, dynamic> json) {
    return WrappedMessageModel(
      dataChannelMessagetype:
          MessageType.values.byName(json[dataChannelMessagetypeSerializedName] as String),
      chatName: json[chatNameSerializedName],
      remoteCoreIds: List<String>.from(json[remoteCoreIdsSerializedName] as List<dynamic>),
      chatId: json[chatIdSerializedName],
      message: json[messageSerializedName] as Map<String, dynamic>,
      operationId: json[operationIdSerializedName] as String?,
      operationSeq: json[operationSeqSerializedName] as int?,
    );
  }
  static const dataChannelMessagetypeSerializedName = "dataChannelMessagetype";
  static const messageSerializedName = "message";
  static const chatNameSerializedName = "chatName";
  static const remoteCoreIdsSerializedName = "remoteCoreIds";
  static const chatIdSerializedName = "chatId";
  static const operationIdSerializedName = "operationId";
  static const operationSeqSerializedName = "operationSeq";

  final MessageType dataChannelMessagetype;
  final String chatName;
  final List<String> remoteCoreIds;
  final String chatId;
  Map<String, dynamic> message;
  final String? operationId;
  final int? operationSeq;

  WrappedMessageModel({
    required this.dataChannelMessagetype,
    required this.chatName,
    required this.remoteCoreIds,
    required this.chatId,
    required this.message,
    this.operationId,
    this.operationSeq,
  });

  WrappedMessageModel copyWith({
    MessageType? dataChannelMessagetype,
    String? chatName,
    List<String>? remoteCoreIds,
    String? chatId,
    Map<String, dynamic>? message,
  }) {
    return WrappedMessageModel(
      dataChannelMessagetype: dataChannelMessagetype ?? this.dataChannelMessagetype,
      chatName: chatName ?? this.chatName,
      remoteCoreIds: remoteCoreIds ?? this.remoteCoreIds,
      chatId: chatId ?? this.chatId,
      message: message ?? this.message,
      operationId: operationId,
      operationSeq: operationSeq,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      dataChannelMessagetypeSerializedName: dataChannelMessagetype.name,
      chatNameSerializedName: chatName,
      remoteCoreIdsSerializedName: remoteCoreIds,
      chatIdSerializedName: chatId,
      messageSerializedName: message,
      if (operationId != null) operationIdSerializedName: operationId,
      if (operationSeq != null) operationSeqSerializedName: operationSeq,
    };
  }
}
