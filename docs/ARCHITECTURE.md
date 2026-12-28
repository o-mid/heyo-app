# Architecture

Heyo is a Flutter messenger. Chat traffic goes peer to peer over libp2p signalling and WebRTC data channels. Calls use a second WebRTC path. Chat history is stored locally in Sembast.

## Layers

- `lib/app/modules` and `lib/modules` hold the Flutter UI, GetX controllers, and platform adapters.
- `packages/messaging_core` holds message models, the message store, incoming handling, the outbox, request tracking, and session choice. It has no Flutter, GetX, WebRTC, or private-package import.
- Thin adapters in the app convert JSON between the old Flutter models and `messaging_core`. The live incoming path uses `AppChatDirectory`. `AppDataSender` and `AppCurrentIdentity` implement the core ports, but send and identity still go through the existing connection and account classes.

The Flutter message models under `lib/app/modules/messages/data/models` stay. UI and JSON conversion still call them.

## State

GetX is the main app state tool. Riverpod and get_it also appear. This pass does not replace GetX.

## Storage

The app database file is `heyo.db`, version 1, unencrypted. `messaging_core` adds `delivery_receipts`, `outbox`, and `messaging_core_meta` with `storageVersion` 3. Message JSON keys stay the same.

## What this pass cannot prove

The real app still depends on private git packages. Type checks run in a scratch copy with those packages removed. That copy is not a build.
