# Calls

Calls use a separate WebRTC signalling path from chat. TURN host, username, and password come from `--dart-define` (`TURN_URL`, `TURN_USERNAME`, `TURN_PASSWORD`). The old values are still in git history and must be changed on the server. They are not printed.

## CallKit

Incoming CallKit ids that are not UUIDs are dropped instead of force-unwrapped. End, connect, timeout, and save-end paths do the same.

`CallManager.requestCall` now calls its completion on failure as well as success. A failed start does not report the call as connected.

Hold from the CallKit UI still goes through `setHold`, which builds a transaction and does not request it. That path is unchanged.

## Push

A non-VoIP PushKit callback now calls `completion()`. The VoIP token is no longer printed from `AppDelegate.swift` or from `ios_call_kit_provider.dart`. Remaining CallKit `print` calls in the iOS plugin are gone.

The full app was not built or run.
