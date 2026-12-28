import 'package:messaging_core/messaging_core.dart' as core;

extension ResultListener<X> on Stream<X> {
  Future<X> waitForResult({
    required bool Function(X value) condition,
    Duration? timeout,
  }) {
    return core.waitForResult(
      this,
      condition,
      timeout: timeout ?? const Duration(seconds: 30),
    );
  }
}
