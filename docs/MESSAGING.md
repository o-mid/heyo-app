# Messaging

## Store

`MessagesProvider` is a thin adapter over `messaging_core.MessageStore`. Create, update, and delete run in a Sembast transaction. Message JSON keys match the 2024 format.

A local send, delete, or reaction writes the message row and the outbox rows in one transaction.

## Incoming messages

`ReceivedMessageDataProcessor` calls `DataHandler.handleIncoming`. That builds `IncomingMessageHandler` with `AppDataSender` and runs `handleJson`.

A connected peer may act only on a chat they belong to. A first message may create a chat only when that peer is named in the payload. An existing chat keeps its member list. The payload cannot add or remove people.

Deletes apply only to messages the peer sent. A peer may change only its own reaction. A bad inner payload is dropped with a reason.

The receiver confirms a message, a delete, and a reaction. The confirm keeps `messageId` and `status` so an old client can still read it, and adds `kind` and `operationId`. Receiving the same delete or reaction twice confirms again.

A group message is marked delivered only after every other member has confirmed.

## Outbox

Send, delete-for-everyone, and reaction writes put one outbox row per other recipient. The local id is skipped. A confirm removes only the row of that kind. A reaction confirm also has to match that reaction's operation id. A confirm with no operation id does not clear a reaction row that has one. An unknown confirm kind is dropped. Older reaction updates are ignored when a newer sequence has already been applied. The sequence check, the merge, and the last-seq write run in one transaction.

On data-channel connect, `SyncMessages` calls `DataHandler.resendPendingForRecipient`, which resends every pending row for that peer in write order: messages, then reactions, then deletes when the timestamps match. The old unsent loop that resent with an empty chat name is gone.

## Binary send

Image, video, audio, and file send reads the local file and splits it with `splitBinaryFile`. Each frame is a JSON header, a newline, and the chunk bytes. The receiver ACKs each chunk. The sender retries a missing ACK up to five times. After the last chunk the receiver writes the file and stores the message from the frame metadata.

A malformed text payload on the data channel is dropped. It no longer throws inside `onMessage`.

The full app was not built or run, so this path is covered by `binary_frame_test.dart` and source wiring, not by a device transfer.

The full app was not built or run.
