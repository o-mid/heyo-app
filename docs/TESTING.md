# Testing

## messaging_core

From `packages/messaging_core`:

```
dart analyze
dart test
```

These tests use real fixtures in the old message JSON format.

GitHub Actions runs that same pair without the private packages. See `.github/workflows/messaging_core.yml`. The first `modernise` push failed because Dart 3.14 treats a bare `return` of a `Future` inside `try` as a warning, and `dart analyze` exits 2 on warnings. `peerMayAct` now awaits that call. The next push passed.

## App

The real app cannot `flutter pub get` without the private packages. App `flutter test` and a debug APK were not run.

Type checks used a scratch copy with those packages removed. That check is not a build.
