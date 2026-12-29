import 'package:heyo/app/modules/shared/data/models/messaging_participant_model.dart';
import 'package:heyo/modules/features/chats/domain/chat_history_repo.dart';
import 'package:heyo/modules/features/chats/presentation/models/chat_model/chat_history_model.dart';
import 'package:messaging_core/messaging_core.dart';

/// Chat history adapter. IncomingMessageHandler talks to ChatDirectory.
class AppChatDirectory extends ChatDirectory {
  AppChatDirectory(this._repo);

  final ChatHistoryRepo _repo;

  ChatRecord _toRecord(ChatHistoryModel chat) {
    return ChatRecord(
      id: chat.id,
      name: chat.name,
      lastMessage: chat.lastMessage,
      lastReadMessageId: chat.lastReadMessageId,
      timestamp: chat.timestamp,
      isGroupChat: chat.isGroupChat,
      participants: chat.participants
          .map((p) => ChatParticipant(coreId: p.coreId, chatId: p.chatId))
          .toList(),
    );
  }

  ChatHistoryModel _toApp(ChatRecord chat, {ChatHistoryModel? previous}) {
    return ChatHistoryModel(
      id: chat.id,
      name: chat.name,
      lastMessage: chat.lastMessage,
      lastReadMessageId: chat.lastReadMessageId,
      timestamp: chat.timestamp,
      isGroupChat: chat.isGroupChat,
      notificationCount: previous?.notificationCount ?? 0,
      scrollPosition: previous?.scrollPosition ?? '',
      creatorCoreId: previous?.creatorCoreId ?? '',
      participants: chat.participants
          .map((p) => MessagingParticipantModel(coreId: p.coreId, chatId: p.chatId))
          .toList(),
    );
  }

  @override
  Future<ChatRecord?> getChat(String chatId) async {
    final chat = await _repo.getChat(chatId);
    return chat == null ? null : _toRecord(chat);
  }

  @override
  Future<void> addChat(ChatRecord chat) async {
    await _repo.addChatToHistory(_toApp(chat));
  }

  @override
  Future<void> updateChat(ChatRecord chat) async {
    final previous = await _repo.getChat(chat.id);
    await _repo.updateChat(_toApp(chat, previous: previous));
  }

  @override
  Future<List<ChatRecord>> getAllChats() async {
    final chats = await _repo.getAllChats();
    return chats.map(_toRecord).toList();
  }

  @override
  Future<void> clear() async {
    await _repo.deleteAllChats();
  }
}
