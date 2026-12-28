# P2P

Signalling uses libp2p through `flutter_p2p_communicator`. After signalling, chat bytes move on a WebRTC data channel.

## Connection ids

Old peers call `int.parse` on the connection id. New ids stay numeric. A local sequence is appended so two ids started in the same millisecond stay distinct. A peer id that is not numeric is dropped.

Stale-session checks use the local creation time, not the parsed id.

## Who starts the offer

The larger core id starts the offer. Equal ids still start, so a session is not stuck.

## Request tracking

`P2PState.trackRequest` uses `messaging_core.RequestTracker`. The response handler records the result even if it arrives before tracking starts. Finished ids are removed.

## SDP send

The contractor passes `remotePeerId` when the session has one. `P2PCommunicator.sendSDP` now puts that value on `P2PTransferModel.remotePeerID`. The public 1.16.1 plugin writes `remotePeerID` into delegate transfer JSON when it is set. Incoming signalling uses `remotePeerID` when present, and falls back to the delegated core id when it is not.

`startNode` still passes `enableProd: false`. The published 1.16.0 API has `enableStaticRelays`, not `enableProd`. The plugin accepts `enableProd` so this call still compiles, and it does not send that flag to the native node.

## Wi-Fi Direct

Wi-Fi Direct messaging is unfinished. It is not deleted.
