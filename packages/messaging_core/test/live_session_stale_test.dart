import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('a stale answer does not replace the smaller peer live session', () {
    final action = LiveSessionRules.onIncoming(
      type: 'answer',
      selfCoreId: 'aaa-core',
      remoteCoreId: 'zzz-core',
      hasLiveSession: true,
      liveConnectionId: '2002',
      incomingConnectionId: '1001',
    );
    expect(action, LiveSignalAction.ignore);
  });

  test('a stale candidate does not replace the larger peer live session', () {
    final action = LiveSessionRules.onIncoming(
      type: 'candidate',
      selfCoreId: 'zzz-core',
      remoteCoreId: 'aaa-core',
      hasLiveSession: true,
      liveConnectionId: '2002',
      incomingConnectionId: '1001',
    );
    expect(action, LiveSignalAction.ignore);
  });

  test('a matching answer is still applied', () {
    final action = LiveSessionRules.onIncoming(
      type: 'answer',
      selfCoreId: 'zzz-core',
      remoteCoreId: 'aaa-core',
      hasLiveSession: true,
      liveConnectionId: '2002',
      incomingConnectionId: '2002',
    );
    expect(action, LiveSignalAction.adoptAndApply);
  });
}
