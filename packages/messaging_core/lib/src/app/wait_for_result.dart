import 'dart:async';

/// Live waitForResult never times out. A missed event hangs the caller.
Future<T> waitForResult<T>(
  Stream<T> stream,
  bool Function(T value) condition, {
  Duration? timeout,
}) async {
  final done = Completer<T>();
  final listener = stream.listen((value) {
    if (condition(value) && !done.isCompleted) {
      done.complete(value);
    }
  });
  try {
    if (timeout == null) {
      return await done.future;
    }
    return await done.future.timeout(timeout);
  } finally {
    await listener.cancel();
  }
}
