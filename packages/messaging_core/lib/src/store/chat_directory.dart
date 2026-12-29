import '../models/chat_record.dart';

class ChatDirectory {
  final Map<String, ChatRecord> _chats = {};

  Future<ChatRecord?> getChat(String chatId) async => _chats[chatId];

  Future<void> addChat(ChatRecord chat) async {
    _chats[chat.id] = chat;
  }

  Future<void> updateChat(ChatRecord chat) async {
    _chats[chat.id] = chat;
  }

  Future<List<ChatRecord>> getAllChats() async => _chats.values.toList();

  Future<void> clear() async {
    _chats.clear();
  }
}
