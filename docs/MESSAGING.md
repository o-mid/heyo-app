# Messaging

## Store

`MessagesProvider` is a thin adapter over `messaging_core.MessageStore`. Create, update, and delete run in a Sembast transaction. Message JSON keys match the 2024 format.

## Incoming messages

`ReceivedMessageDataProcessor` and the Wi-Fi Direct text handler ask `DataHandler.peerMayAct` before they change a chat. A connected peer may act only on a chat they belong to. A first message may create a chat only when that peer is named in the payload.

`DataHandler` then calls `IncomingMessageHandler` for save, delete, update, and confirm. Deletes apply only to messages the peer sent. Reactions merge by emoji and user. A group message is marked delivered only after every other member has confirmed.

## Outbox

Send, delete-for-everyone, and reaction writes put one outbox row per recipient. A delivered confirm removes that recipient's row.

## Binary send

Image, video, audio, and file send is still commented out in `send_message_usecase.dart`. Those messages stay `sending`. Incoming binary receive is also still commented out in `connection_data_handler.dart`. This pass leaves that product choice unchanged.
