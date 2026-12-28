import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

void main() {
  const smallId = 'aaa-core';
  const largeId = 'zzz-core';

  test('both sides opening at once keep the larger id session', () {
    final small = LiveConnectionTable();
    final large = LiveConnectionTable();
    small.open(connectionId: '1001', remoteCoreId: largeId, createdAtMs: 1);
    large.open(connectionId: '2002', remoteCoreId: smallId, createdAtMs: 2);

    expect(
      large.actionFor(
        type: 'initiate',
        selfCoreId: largeId,
        remoteCoreId: smallId,
        incomingConnectionId: '1001',
        nowMs: 3,
      ),
      LiveSignalAction.keepAndOffer,
    );
    expect(
      small.actionFor(
        type: 'offer',
        selfCoreId: smallId,
        remoteCoreId: largeId,
        incomingConnectionId: '2002',
        nowMs: 3,
      ),
      LiveSignalAction.adoptAndAnswer,
    );
    small.adopt(connectionId: '2002', remoteCoreId: largeId, createdAtMs: 3);

    expect(large.latestFor(smallId)!.connectionId, '2002');
    expect(small.latestFor(largeId)!.connectionId, '2002');
  });

  test('delayed and reordered stale signals do not replace the live session',
      () {
    final small = LiveConnectionTable();
    small.open(connectionId: '1001', remoteCoreId: largeId, createdAtMs: 1);
    expect(
      small.actionFor(
        type: 'offer',
        selfCoreId: smallId,
        remoteCoreId: largeId,
        incomingConnectionId: '2002',
        nowMs: 2,
      ),
      LiveSignalAction.adoptAndAnswer,
    );
    small.adopt(connectionId: '2002', remoteCoreId: largeId, createdAtMs: 2);

    expect(
      small.actionFor(
        type: 'candidate',
        selfCoreId: smallId,
        remoteCoreId: largeId,
        incomingConnectionId: '1001',
        nowMs: 4,
      ),
      LiveSignalAction.ignore,
    );
    expect(
      small.actionFor(
        type: 'answer',
        selfCoreId: smallId,
        remoteCoreId: largeId,
        incomingConnectionId: '1001',
        nowMs: 5,
      ),
      LiveSignalAction.ignore,
    );
    expect(small.latestFor(largeId)!.connectionId, '2002');
  });

  test('a candidate that arrives before the offer is ignored until a session exists',
      () {
    final large = LiveConnectionTable();
    expect(
      large.actionFor(
        type: 'candidate',
        selfCoreId: largeId,
        remoteCoreId: smallId,
        incomingConnectionId: '1001',
        nowMs: 1,
      ),
      LiveSignalAction.adoptAndApply,
    );
  });
}
