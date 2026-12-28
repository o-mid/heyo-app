import 'dart:async';

/// Request tracking with a Completer. begin() must run before send so a
/// fast response is not dropped. Finished ids are removed.
class RequestTracker {
  RequestTracker({
    this.timeout = const Duration(seconds: 60),
  });

  final Duration timeout;
  final Map<String, Completer<bool>> _pending = {};
  final Map<String, bool> _early = {};

  bool isTracking(String id) => _pending.containsKey(id) || _early.containsKey(id);

  void begin(String id) {
    _pending.putIfAbsent(id, Completer<bool>.new);
  }

  void onResponseId(String id, {required bool succeeded}) {
    final pending = _pending[id];
    if (pending != null) {
      if (!pending.isCompleted) {
        pending.complete(succeeded);
      }
      return;
    }
    // Response arrived after send and before trackRequest. Keep it.
    _early[id] = succeeded;
  }

  Future<bool> trackRequest(String id) async {
    begin(id);
    final early = _early.remove(id);
    if (early != null) {
      _pending.remove(id);
      return early;
    }

    final pending = _pending[id]!;
    try {
      return await pending.future.timeout(timeout, onTimeout: () => false);
    } finally {
      _pending.remove(id);
    }
  }
}
