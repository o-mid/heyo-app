# Storage and security

## Database

`heyo.db` stays unencrypted. The unused MD5 + Salsa20 codec stays off. Encryption was not enabled.

## Account password

The hard-coded account password is unchanged.

## Logs

`p2p_node.dart` sets `printLogs: false`. These prints were removed:

- VoIP token in `AppDelegate.swift` and `ios_call_kit_provider.dart`
- FCM token, FCM signature, and CorePass signature in `app_notification_provider.dart`
- Delegated credential signature in `intro_repo.dart`
- P2P request body in `libp2p_connection_contractor.dart`
- Combined core id, peer id, and addresses after peer id arrives
- ICE server map in `signaling.dart`
- Wi-Fi Direct message body on send
- Call intent in `NSUserActivity.swift`

Other `print(` calls remain. `.gitlab-ci.yml` no longer echoes `SSH_PRIVATE_KEY`.

## Private key

`p2p_node.dart` still sends the private key to the native layer. That is required by the current node API. Native logs were not inspectable.
