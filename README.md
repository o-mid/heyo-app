# Heyo

Heyo is a Flutter messenger. Chat goes peer to peer: libp2p signalling through `flutter_p2p_communicator`, then a WebRTC data channel. Calls use a second WebRTC path. History stays on the device in Sembast.

A team built Heyo from 2022 to 2024. The original tree is tagged `original-2024`. The December 2026 work started on branch `modernise` and was done with AI assistance. Local `main` now carries the same commits.

## Status

This tree is a repair pass, not a release. Encryption stays off. The hard-coded account password is unchanged. GetX stays. Message JSON is still the 2024 shape so an old client can read it.

The full app was not built or run. Real `flutter pub get` still needs private packages on `ssh.git.energy`. Type checks ran in a scratch copy with those packages removed.

## What works

On this branch, with `messaging_core` tests as the check:

- Incoming messages are stored, confirmed, and merged without letting a peer rewrite someone else's reaction or membership.
- Deletes and reactions are confirmed with a kind and an operation id. A second copy of the same confirm is safe.
- The outbox keeps one row per recipient for a send, a delete, and a reaction. On reconnect the app resends those rows in write order, so a delete cannot arrive before its message. Rows for the local id are not kept.
- Each reaction carries its own operation id. Confirming an earlier reaction does not drop a later one.
- The smaller core id sends an `initiate` request so the larger id starts the offer. If both sides open at once, the live handler keeps the larger id's session. That path is covered by `LiveSessionRules` tests. The app itself was not run.
- An unknown confirm kind is dropped. Overlapping reaction updates keep the newer sequence.
- Session ids stay numeric, because old peers still `int.parse` them.
- TURN settings come from `--dart-define`. The old values are still in git history and must be changed on the server.

Image, video, audio, and file send now go over the WebRTC data channel as chunked binary frames, with an ACK and retry. Wi-Fi Direct messaging is still unfinished.

## Tests

From `packages/messaging_core`:

```
dart analyze
dart test
```

Those tests use two handlers that exchange messages. GitHub Actions runs the same pair. See `docs/TESTING.md`.

The app itself was not built or run. App `flutter test` was not run.

## Folder map

- `lib/app` and `lib/modules`: Flutter UI, GetX, WebRTC, and the live connection path
- `packages/messaging_core`: message models, store, incoming handler, outbox, session handshake
- `heyo-plugin/flutter_ios_call_kit`: CallKit plugin
- `docs/`: architecture, messaging, P2P, calls, storage, testing, improvements
- `docs/DEVELOPMENT.md`: freezed, flutter_gen, and localisation

## Known limits

- Private git packages (`core_web3dart`, `core_blockies`, `flutter_bip39`, `heyo_wifi_direct`, `core_flutter_lint`) are still required to build the app.
- `flutter_p2p_communicator` is pinned to commit `3429fc230b7e926f2b2c0013537068d1ec4b9fad` of `o-mid/flutter_p2p_communicator` (package 1.16.2). Version 1.30.0 was not available locally.
- `startNode` still passes `enableProd: false`. The 1.16.1 plugin accepts that argument and ignores it.
- The private key still goes to the native node. That is what the current node API asks for.
- Root `.gitignore` is new. Some generated files are still tracked; they are listed in `docs/IMPROVEMENTS.md` for untracking later.

How-tos for freezed, flutter_gen, and localisation moved to `docs/DEVELOPMENT.md`.
