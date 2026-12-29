import 'package:sembast/sembast.dart';

import 'chat_directory.dart';
import 'message_store.dart';
import 'outbox_store.dart';
import 'reaction_op_store.dart';
import 'receipt_store.dart';

/// Stores that belong to the signed-in account. Logout drops them so the
/// next account cannot read the previous messages or outbox rows.
const messagingAccountStoreNames = [
  MessageStore.messagesStoreName,
  'outbox',
  'delivery_receipts',
  'reaction_ops',
];

Future<void> clearAccountMessaging(Database db) async {
  await db.transaction((txn) async {
    await StoreRef<String, List<Object?>>(MessageStore.messagesStoreName)
        .drop(txn);
    await stringMapStoreFactory.store('outbox').drop(txn);
    await stringMapStoreFactory.store('delivery_receipts').drop(txn);
    await stringMapStoreFactory.store('reaction_ops').drop(txn);
  });
}

/// Signed-in messaging session used by logout tests. Logout clears the
/// real Sembast stores, not only a boolean flag.
class AccountMessageSession {
  AccountMessageSession({
    required this.messages,
    required this.chats,
    required this.outbox,
    ReceiptStore? receipts,
    ReactionOpStore? reactionOps,
  })  : receipts = receipts ?? ReceiptStore(messages.db),
        reactionOps = reactionOps ?? ReactionOpStore(messages.db);

  final MessageStore messages;
  final ChatDirectory chats;
  final OutboxStore outbox;
  final ReceiptStore receipts;
  final ReactionOpStore reactionOps;
  bool loggedIn = true;

  Future<void> logout() async {
    await clearAccountMessaging(messages.db);
    await chats.clear();
    loggedIn = false;
  }
}
