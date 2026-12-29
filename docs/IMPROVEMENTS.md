# Improvements and remaining work

Date: 29 December 2026
This pass continued on local `main`.

The full app was not built or run.

## Done in this pass

| Area | Change | Verification |
|---|---|---|
| Session start | Smaller core id sends `initiate`; larger id offers. Both-open keeps the larger id session | `LiveSessionRules` test in `part1_bugs_test.dart` |
| Outbox resend | On connect, pending rows for that peer are resent in write order | restart test and offline send-then-delete test |
| Delete and reaction confirms | Receiver confirms with kind and a unique reaction operation id | two-handler test |
| Confirm outbox | Only the confirmed kind is removed | two-handler test |
| Membership | Incoming payload cannot change participants | core test; `DataHandler` no longer copies payload members |
| Reactions | Peer may change only its own reaction | core test |
| Inner payloads | Bad inner JSON is dropped with a reason | core test |
| Transactions | Receive-and-save, reaction merge, local change plus outbox | core store transactions; app usecases |
| Fakes | `messaging_core` lib no longer imports or exports fakes | core test |
| TURN | `--dart-define` in the three WebRTC files | source change; values not printed |
| Logs | Remaining `print(` and `debugPrint(` calls go through `AppLog` with an event name and safe fields | source change |
| Confirm kind | An unknown confirm kind is dropped and does not clear a pending message | `confirm_kind_test.dart` |
| Reaction order | Sequence check, reaction merge, and last-seq write run in one transaction | overlapping test in `reaction_order_test.dart` |
| HTTP logs | Dio no longer logs request bodies, headers, or responses | source change |
| CallKit prints | Remaining iOS CallKit `print` calls are gone | source change |
| `.gitignore` | Root ignore file added | file added; tracked generated files listed below |
| Docs | README and `docs/` match the code above | this pass |
| Live location stop | Stop sharing writes the new end time to the store | source change; peer is not notified |
| Account header | Core id and avatar rebuild after load; the hard-coded name is gone | source change |
| Call offer glare | A second `initiate` does not start a second offer on the same session | source change |
| Binary media | Image, video, audio, and file send uses chunked data-channel frames with ACK and retry | `binary_frame_test.dart`; app path wired, not run on a device |
| Data channel JSON | A malformed text payload is dropped | source change |
| Communicator pin | Pinned to reachable `3429fc230b7e926f2b2c0013537068d1ec4b9fad` | `git ls-remote` of `o-mid/flutter_p2p_communicator` main |

## Tracked files to untrack later

These are still in git. They were not untracked here, because that needs a git write:

- `.dart_tool/dartpad/web_plugin_registrant.dart`
- `.dart_tool/extension_discovery/README.md`
- `.dart_tool/extension_discovery/vs_code.json`
- `.dart_tool/package_config.json`
- `.dart_tool/package_config_subset`
- `.dart_tool/version`
- `.flutter-plugins`
- `.flutter-plugins-dependencies`

`pubspec.lock`, `packages/messaging_core/pubspec.lock`, and `ios/Podfile.lock` are tracked on purpose in many Flutter apps. Leave those unless you decide otherwise.

## Left unchanged on purpose

- Encryption stays off.
- Account password stays unchanged.
- Wi-Fi Direct stays unfinished. The private `heyo_wifi_direct` package is still required for that path.
- Private key still goes to the native node.
- `startNode` still passes `enableProd: false`. The 1.16.2 plugin accepts that argument and ignores it.
- Flutter message models under `lib/` stay. UI still uses them.
- `setHold` still builds a CallKit transaction and does not request it.
- GetX stays.

## Blocked on private packages

These are still git dependencies on `ssh.git.energy`:

- `core_web3dart`
- `core_blockies`
- `flutter_bip39`
- `heyo_wifi_direct`
- `core_flutter_lint`

`flutter_ed448` is a transitive git dependency in `pubspec.lock`, not a direct pubspec entry.

## Not claimed

The app was not built or run. App `flutter test` was not run. Real `flutter pub get` still needs the private packages.
