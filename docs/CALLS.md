# Calls

Calls use a separate WebRTC signalling path from chat. TURN values stay in source. This pass does not move them.

## CallKit

Incoming CallKit ids that are not UUIDs are dropped instead of force-unwrapped. End, connect, timeout, and save-end paths do the same.

`CallManager.requestCall` now calls its completion on failure as well as success. A failed start does not report the call as connected.

Hold from the CallKit UI still goes through `setHold`, which builds a transaction and does not request it. That path is unchanged.

## Push

A non-VoIP PushKit callback now calls `completion()`. The VoIP token is no longer printed from `AppDelegate.swift` or from `ios_call_kit_provider.dart`.
