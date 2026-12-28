# Improvements and remaining work

Date: 28 December 2026
Branch: `modernise`

## Done in this pass

| Area | Change | Verification |
|---|---|---|
| Message persistence | `MessagesProvider` delegates to `MessageStore` | core tests; analysis type-check |
| DB migration | `migrateMessagingCoreStorage` on open | storage migration test |
| Incoming messages | membership, own-message delete, reaction merge, group receipts | core tests; analysis type-check |
| Outbox | one row per recipient for send, delete, reaction | core tests; analysis type-check |
| Request tracking | `RequestTracker` in `P2PState` | core tests; analysis type-check |
| Session choice | larger core id offers; non-numeric ids dropped | core tests; analysis type-check |
| Logout, gallery, location pins, forward contacts | small app fixes | type-checked, not run |
| CallKit UUID and PushKit completion | drop bad UUID; always complete request and non-VoIP push | not run on device |
| Sensitive prints | tokens, signatures, request bodies, ICE map, message body | type-checked, not run |
| `printLogs` | set false | type-checked, not run |
| `flutter_p2p_communicator` | public git dep on `o-mid/flutter_p2p_communicator` | analysis pub get with `GIT_LFS_SKIP_SMUDGE=1`; type-check |
| SDP send | `sendSDP` now puts `remotePeerId` on the transfer model | type-checked, not run |
| GitLab CI | stop echoing `SSH_PRIVATE_KEY` | file change only; CI not run |
| messaging_core CI | GitHub Actions runs `dart analyze` and `dart test` | first push failed on Dart 3.14 `unawaited_return_in_try_block`; `peerMayAct` now awaits |

## Left unchanged on purpose

- Encryption stays off.
- Account password stays unchanged.
- TURN values stay in source.
- Binary media send stays commented out.
- Binary media receive stays commented out.
- Wi-Fi Direct stays unfinished.
- Private key still goes to the native node.
- `startNode` still passes `enableProd: false`. The public 1.16.0 plugin accepts that argument and ignores it. The native 1.16.0 node uses `enableStaticRelays`.
- Flutter message models under `lib/` stay. UI still uses them.
- `setHold` still builds a CallKit transaction and does not request it. The hold callback is already inside a CallKit action.
- App `lib/` still has many debug `print(` calls that do not print tokens or signatures.

## Blocked on private packages

These are still git dependencies on `ssh.git.energy`:

- `core_web3dart`
- `core_blockies`
- `flutter_bip39`
- `heyo_wifi_direct`
- `core_flutter_lint`

`flutter_ed448` is a transitive git dependency in `pubspec.lock`, not a direct pubspec entry.

A local `heyo_wifi_direct` 0.0.1 tree was found. Heyo asks for ref `faster_wifi_research`. That local tree was not wired. No local trees were found for the other private packages.

The files that import a private package still cannot be type-checked cleanly without those packages.

## Not claimed

The app was not built or run. App `flutter test` was not run. Real `flutter pub get` still needs the private packages.
