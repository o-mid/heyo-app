/// Rules used by MultipleConnectionHandler when two phones open at once.
///
/// The larger core id offers. If that phone already has a live session, it
/// keeps that session and does not adopt the smaller id's connection id.
enum LiveSignalAction {
  ignore,
  keepAndOffer,
  adoptAndOffer,
  adoptAndAnswer,
  adoptAndApply,
}

class LiveSessionRules {
  static bool isOfferer({
    required String selfCoreId,
    required String remoteCoreId,
  }) {
    return selfCoreId.compareTo(remoteCoreId) >= 0;
  }

  static LiveSignalAction onIncoming({
    required String type,
    required String selfCoreId,
    required String remoteCoreId,
    required bool hasLiveSession,
    required String? liveConnectionId,
    required String incomingConnectionId,
  }) {
    final offerer = isOfferer(
      selfCoreId: selfCoreId,
      remoteCoreId: remoteCoreId,
    );
    switch (type) {
      case 'initiate':
        if (!offerer) {
          return LiveSignalAction.ignore;
        }
        if (hasLiveSession) {
          return LiveSignalAction.keepAndOffer;
        }
        return LiveSignalAction.adoptAndOffer;
      case 'offer':
        if (offerer && hasLiveSession) {
          return LiveSignalAction.ignore;
        }
        return LiveSignalAction.adoptAndAnswer;
      case 'answer':
      case 'candidate':
        if (hasLiveSession &&
            liveConnectionId != null &&
            liveConnectionId != incomingConnectionId) {
          return LiveSignalAction.ignore;
        }
        return LiveSignalAction.adoptAndApply;
      default:
        return LiveSignalAction.ignore;
    }
  }
}
