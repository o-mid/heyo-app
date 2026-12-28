class ConfirmMessageModel {
  static const messageIdSerializedName = 'messageId';
  static const statusSerializedName = 'status';
  static const kindSerializedName = 'kind';
  static const operationIdSerializedName = 'operationId';

  String messageId;
  ConfirmMessageStatus status;
  String? kind;
  String? operationId;

  ConfirmMessageModel({
    required this.messageId,
    required this.status,
    this.kind,
    this.operationId,
  });

  factory ConfirmMessageModel.fromJson(Map<String, dynamic> json) =>
      ConfirmMessageModel(
        messageId: json[messageIdSerializedName],
        status: ConfirmMessageStatus.values.byName(json[statusSerializedName]),
        kind: json[kindSerializedName] as String?,
        operationId: json[operationIdSerializedName] as String?,
      );

  Map<String, dynamic> toJson() => {
        messageIdSerializedName: messageId,
        statusSerializedName: status.name,
        if (kind != null) kindSerializedName: kind,
        if (operationId != null) operationIdSerializedName: operationId,
      };
}

enum ConfirmMessageStatus {
  delivered,
  read,
}
