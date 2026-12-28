// ignore_for_file: require_trailing_commas

import 'package:get/get.dart';
import 'package:heyo/modules/features/chats/domain/chat_history_repo.dart';
import 'package:heyo/app/modules/messages/data/models/messages/message_model.dart';
import 'package:heyo/app/modules/messages/data/repo/messages_abstract_repo.dart';
import 'package:heyo/app/modules/messages/data/usecases/send_message_usecase.dart';
import 'package:heyo/app/modules/messages/connection/models/data_channel_message_model.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:heyo/app/modules/p2p_node/p2p_state.dart';
import 'package:heyo/app/modules/messages/utils/message_to_send_message_type.dart';
import 'package:heyo/modules/features/chats/presentation/models/chat_model/chat_history_model.dart';
import 'package:heyo/app/modules/messages/connection/connection_data_handler.dart';
import 'package:heyo/app/modules/messages/connection/data/app_data_sender.dart';
import 'package:heyo/app/modules/messages/connection/data/data_channel_messaging_connection.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

import 'multiple_connections.dart';

class SyncMessages {
  SyncMessages({
    required this.p2pState,
    required this.multipleConnectionHandler,
    required this.accountInfo,
    required this.chatHistoryRepo,
    required this.messagesRepo,
    required this.sendMessageUseCase,
    required this.dataHandler,
    required this.dataChannelMessagingConnection,
  }) {
    _init();
  }

  final P2PState p2pState;
  final MultipleConnectionHandler multipleConnectionHandler;
  final AccountRepository accountInfo;
  final ChatHistoryRepo chatHistoryRepo;
  final MessagesAbstractRepo messagesRepo;
  final SendMessageUseCase sendMessageUseCase;
  final DataHandler dataHandler;
  final DataChannelMessagingConnection dataChannelMessagingConnection;

  _init() async {
    _initiateConnections();

    _sendUnsentMessages();
  }

  void _sendUnsentMessages() {
    multipleConnectionHandler.onRTCSessionConnected = (rtcSession) async {
      AppLog.write('session-connected', {'connectionId': rtcSession.connectionId});
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while (!rtcSession.isDataChannelConnectionAvailable &&
          DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      if (!rtcSession.isDataChannelConnectionAvailable) {
        return;
      }
      await dataHandler.resendPendingForRecipient(
        recipientId: rtcSession.remotePeer.remoteCoreId,
        sender: AppDataSender(dataChannelMessagingConnection),
      );

      List<ChatHistoryModel> userChats =
          await chatHistoryRepo.getChatsFromUserId(rtcSession.remotePeer.remoteCoreId);

      for (final chat in userChats) {
        final chatId = chat.id;

        final List<MessageModel?> unsentMessages = await messagesRepo.getUnsentMessages(chatId);

        AppLog.write('sync-unsent-count', {'count': unsentMessages.length, 'chatId': chatId});

        for (var message in unsentMessages) {
          AppLog.write('sync-unsent-item', {'connectionId': rtcSession.connectionId});

          if (message != null) {
            AppLog.write('sync-unsent-present', {'connectionId': rtcSession.connectionId});

            SendMessageType? sendMessageType = message.getSendMessageType(chatId);
            if (sendMessageType != null) {
              AppLog.write('sync-unsent-type', {'connectionId': rtcSession.connectionId});

              await sendMessageUseCase.execute(
                  messageConnectionType: MessageConnectionType.RTC_DATA_CHANNEL,
                  sendMessageType: sendMessageType,
                  chatName: '',
                  remoteCoreIds: chat.participants.map((e) => e.coreId).toList(),
                  isUpdate: true,
                  messageModel: message);
              AppLog.write('sync-unsent-sent', {'type': sendMessageType.runtimeType.toString(), 'participants': chat.participants.length});
            }
          }
        }
      }
    };
  }

  void _initiateConnections() async {
    p2pState.advertise.listen((advertised) async {
      if (advertised) {
        multipleConnectionHandler.selfCoreId =
            await accountInfo.getUserAddress();
        for (final value in await chatHistoryRepo.getAllChats()) {
          AppLog.write('sync-initiate-connection');
          for (final element in value.participants) {
            multipleConnectionHandler.getConnection(element.coreId);
          }
        }
      }
    });
    //  wait until getting advertised
    // await p2pState.advertise
    //     .waitForResult(condition: (advertise) => advertise == true);
    // //
    // await p2pState.delegationSuccessful
    //     .waitForResult(condition: (value) => value);
    //
    // final selfCoreId = (await accountInfo.getCorePassCoreId())!;
    // multipleConnectionHandler.reset();
    // for (var value in await chatHistoryRepo.getAllChats()) {
    //   AppLog.write('sync-initiate-connection');
    //
    //   multipleConnectionHandler.initiateConnections(value.id, selfCoreId);
    // }
  }
}
