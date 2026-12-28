# Testing

## messaging_core

From `packages/messaging_core`:

```
dart analyze
dart test
```

These tests use real fixtures in the old message JSON format.

GitHub Actions can run that same pair without the private packages. See `.github/workflows/messaging_core.yml`.

## App

The real app cannot `flutter pub get` without the private packages. App `flutter test` and a debug APK were not run.

Type checks used a scratch copy with those packages removed. That check is not a build.
