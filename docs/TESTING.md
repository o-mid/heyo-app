# Testing

## messaging_core

From `packages/messaging_core`:

```
dart analyze
dart test
```

Part 1 tests live in `test/part1_bugs_test.dart`. They connect two handlers, A and B, and let those handlers exchange messages. Confirm payloads come from the receiving handler, not from the test. The both-open and stale-signal tests use `LiveSessionRules` and `LiveConnectionTable`, the same session map `MultipleConnectionHandler` uses. Unknown confirm kinds are covered in `test/confirm_kind_test.dart`. Overlapping reaction order is covered in `test/reaction_order_test.dart`. Binary frame encode, parse, ACK, and reassembly are covered in `test/binary_frame_test.dart`. App `flutter test` still cannot load without the private packages.

GitHub Actions runs `dart analyze` and `dart test` without the private packages. See `.github/workflows/messaging_core.yml`.

## App

The real app cannot `flutter pub get` without the private packages. App `flutter test` and a debug APK were not run. The full app was not built or run.

Type checks used a scratch copy with those packages removed. That check is not a build.
