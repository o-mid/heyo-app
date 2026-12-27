import 'message.dart';

class UpdateMessageModel {
  static const messageSerializedName = 'message';
  MessageModel message;

  UpdateMessageModel({
    required this.message,
  });

  factory UpdateMessageModel.fromJson(Map<String, dynamic> json) =>
      UpdateMessageModel(
        message: messageFromJson(json[messageSerializedName] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() => {
        messageSerializedName: message.toJson(),
      };
}
