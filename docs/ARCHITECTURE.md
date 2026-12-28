# Architecture

Heyo is a Flutter messenger. Chat traffic goes peer to peer over libp2p signalling and WebRTC data channels. Calls use a second WebRTC path. Chat history is stored locally in Sembast.

A team built Heyo. The December 2026 work was done with AI assistance.

## Layers

- `lib/app/modules` and `lib/modules` hold the Flutter UI, GetX controllers, and platform adapters.
- `packages/messaging_core` holds message models, the message store, incoming handling, the outbox, request tracking, and the live session rules. It has no Flutter, GetX, WebRTC, or private-package import. Test fakes live under `packages/messaging_core/test`.
- `ReceivedMessageDataProcessor` calls `DataHandler.handleIncoming`, which uses `IncomingMessageHandler` and `AppDataSender`. `AppChatDirectory` is the chat store adapter.

The Flutter message models under `lib/app/modules/messages/data/models` stay. UI and JSON conversion still call them. Confirm JSON still has `messageId` and `status`. New confirms also carry `kind` and `operationId`.

## State

GetX is the main app state tool. Riverpod and get_it also appear. This pass does not replace GetX.

## Storage

The app database file is `heyo.db`, version 1, unencrypted. `messaging_core` adds `delivery_receipts`, `outbox`, and `messaging_core_meta` with `storageVersion` 3. Message JSON keys stay the same.

## What this pass cannot prove

The real app still depends on private git packages. Type checks run in a scratch copy with those packages removed. That copy is not a build. The full app was not built or run.
