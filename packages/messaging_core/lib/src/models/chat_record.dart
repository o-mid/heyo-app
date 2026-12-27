class ChatParticipant {
  ChatParticipant({required this.coreId, required this.chatId});

  final String coreId;
  final String chatId;

  Map<String, dynamic> toJson() => {
        'coreId': coreId,
        'chatId': chatId,
      };

  factory ChatParticipant.fromJson(Map<String, dynamic> json) => ChatParticipant(
        coreId: json['coreId'] as String,
        chatId: json['chatId'] as String,
      );
}

class ChatRecord {
  ChatRecord({
    required this.id,
    required this.name,
    required this.participants,
    this.isGroupChat = false,
    this.lastMessage = '',
    this.lastReadMessageId = '',
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);

  final String id;
  final String name;
  final List<ChatParticipant> participants;
  final bool isGroupChat;
  final String lastMessage;
  final String lastReadMessageId;
  final DateTime timestamp;

  List<String> get coreIds => participants.map((p) => p.coreId).toList();

  ChatRecord copyWith({
    String? name,
    List<ChatParticipant>? participants,
    bool? isGroupChat,
    String? lastMessage,
    String? lastReadMessageId,
    DateTime? timestamp,
  }) {
    return ChatRecord(
      id: id,
      name: name ?? this.name,
      participants: participants ?? this.participants,
      isGroupChat: isGroupChat ?? this.isGroupChat,
      lastMessage: lastMessage ?? this.lastMessage,
      lastReadMessageId: lastReadMessageId ?? this.lastReadMessageId,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
