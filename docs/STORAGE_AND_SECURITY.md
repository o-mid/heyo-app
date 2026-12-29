# Storage and security

## Database

`heyo.db` stays unencrypted. The unused MD5 + Salsa20 codec stays off. Encryption was not enabled.

## Account password

The hard-coded account password is unchanged.

## Logs

`p2p_node.dart` sets `printLogs: false`. Remaining `print(` and `debugPrint(` calls in `lib/` now go through `AppLog`, which takes an event name and safe fields. Tokens, keys, seeds, SDP, call request bodies, and message bodies are not logged. One commented `debugPrint` remains in `p2p_node_manager.dart`.

Dio no longer attaches `PrettyDioLogger`, so FCM tokens, signatures, and notification content are not written to the console. A P2P node error sent to Sentry uses the event name and a `hasError` flag. The native error string is not included. Remaining iOS CallKit `print` calls are gone.

`.gitlab-ci.yml` no longer echoes `SSH_PRIVATE_KEY`.

## TURN

`web_rtc_connection_manager.dart`, `signaling.dart`, and `web_rtc_call_connection_manager.dart` read ICE servers from `--dart-define`. The old TURN values are still in git history and must be changed on the server.

## Private key

`p2p_node.dart` still sends the private key to the native layer. That is required by the current node API. Native logs were not inspectable.

The full app was not built or run.
