import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const aId = 'aaa-core';
  const bId = 'bbb-core';
  const cId = 'ccc-core';
  const groupId = 'group-1';

  test('incoming payload does not rewrite group name or participants', () async {
    final storeA = MessageStore(
      await openMemoryDb('group-a-${DateTime.now().microsecondsSinceEpoch}'),
    );
    final storeB = MessageStore(
      await openMemoryDb('group-b-${DateTime.now().microsecondsSinceEpoch}'),
    );
    final chatsA = ChatDirectory();
    final chatsB = ChatDirectory();
    final channelA = FakeDataChannel();
    final channelB = FakeDataChannel();

    final handlerA = IncomingMessageHandler(
      messages: storeA,
      chats: chatsA,
      selfCoreId: aId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({bId: channelB}),
    );
    final handlerB = IncomingMessageHandler(
      messages: storeB,
      chats: chatsB,
      selfCoreId: bId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({aId: channelA}),
    );

    final participants = [
      ChatParticipant(coreId: aId, chatId: groupId),
      ChatParticipant(coreId: bId, chatId: groupId),
      ChatParticipant(coreId: cId, chatId: groupId),
    ];
    await chatsA.addChat(
      ChatRecord(
        id: groupId,
        name: 'Team',
        isGroupChat: true,
        participants: participants,
      ),
    );
    await chatsB.addChat(
      ChatRecord(
        id: groupId,
        name: 'Team',
        isGroupChat: true,
        participants: participants,
      ),
    );

    await handlerA.sendLocalMessage(
      message: textMessage(
        id: 'g1',
        chatId: groupId,
        text: 'hello group',
      ),
      chatId: groupId,
      remoteCoreIds: [aId, bId, cId],
      chatName: 'Hijacked',
    );

    expect(channelB.sent, isNotEmpty);
    final payload = Map<String, dynamic>.from(
      wrap(
        type: MessageType.message,
        chatId: groupId,
        remoteCoreIds: [aId, bId, cId, 'intruder'],
        chatName: 'Hijacked',
        message: textMessage(
          id: 'g1',
          chatId: groupId,
          isFromMe: false,
          text: 'hello group',
        ).toJson(),
      ),
    );

    await handlerB.handleJson(remoteCoreId: aId, receivedJson: payload);

    final chat = await chatsB.getChat(groupId);
    expect(chat, isNotNull);
    expect(chat!.name, 'Team');
    expect(chat.isGroupChat, isTrue);
    expect(chat.coreIds.toSet(), {aId, bId, cId});
    expect(
      await storeB.getMessageById(messageId: 'g1', chatId: groupId),
      isNotNull,
    );
  });

  test('an empty incoming group name does not blank the stored name', () async {
    final store = MessageStore(
      await openMemoryDb('group-empty-${DateTime.now().microsecondsSinceEpoch}'),
    );
    final chats = ChatDirectory();
    final handler = IncomingMessageHandler(
      messages: store,
      chats: chats,
      selfCoreId: bId,
      clock: FakeClock(DateTime.utc(2024, 6, 1)),
      sender: ChannelSender({aId: FakeDataChannel()}),
    );
    await chats.addChat(
      ChatRecord(
        id: groupId,
        name: 'Team',
        isGroupChat: true,
        participants: [
          ChatParticipant(coreId: aId, chatId: groupId),
          ChatParticipant(coreId: bId, chatId: groupId),
          ChatParticipant(coreId: cId, chatId: groupId),
        ],
      ),
    );

    await handler.handleJson(
      remoteCoreId: aId,
      receivedJson: wrap(
        type: MessageType.message,
        chatId: groupId,
        remoteCoreIds: [aId, bId, cId],
        chatName: '',
        message: textMessage(
          id: 'g2',
          chatId: groupId,
          isFromMe: false,
          text: 'still team',
        ).toJson(),
      ),
    );

    expect((await chats.getChat(groupId))!.name, 'Team');
  });
}
