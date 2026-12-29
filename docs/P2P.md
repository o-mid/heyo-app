# P2P

Signalling uses libp2p through `flutter_p2p_communicator`. After signalling, chat bytes move on a WebRTC data channel.

## Connection ids

Old peers call `int.parse` on the connection id. New ids stay numeric. A local sequence is appended so two ids started in the same millisecond stay distinct. A peer id that is not numeric is dropped.

Stale-session checks use the local creation time, not the parsed id.

## Who starts the offer

The larger core id starts the offer. Equal ids still start, so a session is not stuck.

If the smaller id opens the chat first, it creates a session and sends an `initiate` request. The larger id starts the offer when that request arrives. If both sides open at once, the larger id keeps its own session and does not adopt the smaller id's connection id. Stale answers and ICE candidates with a different connection id are ignored on either peer. `LiveConnectionTable` is the session map `MultipleConnectionHandler` uses.

`MultipleConnectionHandler._initiateSession` is the live path. `SyncMessages` opens chats through `getConnection`. The full app was not built or run.

## Request tracking

`P2PState.trackRequest` uses `messaging_core.RequestTracker`. The response handler records the result even if it arrives before tracking starts. Finished ids are removed.

## SDP send

The contractor passes `remotePeerId` when the session has one. `P2PCommunicator.sendSDP` puts that value on `P2PTransferModel.remotePeerID`. The public 1.16.1 plugin writes `remotePeerID` into delegate transfer JSON when it is set.

`startNode` still passes `enableProd: false`. The 1.16.1 plugin accepts `enableProd` so this call still compiles, and it does not send that flag to the native node.

Heyo is pinned to communicator commit `3429fc230b7e926f2b2c0013537068d1ec4b9fad`.

## Wi-Fi Direct

Wi-Fi Direct messaging is unfinished. It is not deleted. Incoming Wi-Fi text now goes through `DataHandler.handleIncoming`.

The full app was not built or run.
