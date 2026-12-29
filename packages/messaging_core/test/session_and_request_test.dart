import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'fake_clock.dart';
import 'fake_data_channel.dart';

void main() {
  test('only the larger core id starts an offer', () {
    final clock = FakeClock(DateTime.utc(2024, 1, 1));
    final a = SessionChoice(clock: clock, selfCoreId: 'aaa');
    final b = SessionChoice(clock: clock, selfCoreId: 'zzz');

    final fromA = a.initiateSession('zzz');
    final fromB = b.initiateSession('aaa');

    expect(fromA.startedOffer, isFalse);
    expect(fromB.startedOffer, isTrue);
  });

  test('a non-numeric peer connection id is dropped', () {
    final clock = FakeClock(DateTime.utc(2024, 1, 1));
    final choice = SessionChoice(clock: clock, selfCoreId: 'aaa');
    expect(
      choice.acceptIncoming(
        connectionId: 'not-a-number',
        remoteCoreId: 'zzz',
      ),
      isNull,
    );
    expect(choice.connections, isEmpty);
  });

  test('two sessions started on a frozen clock get different ids', () {
    final clock = FakeClock(DateTime.utc(2024, 1, 1));
    final choice = SessionChoice(clock: clock, selfCoreId: 'zzz');

    final first = choice.initiateSession('aaa');
    final second = choice.initiateSession('bbb');

    expect(first.connectionId, isNot(second.connectionId));
    expect(int.tryParse(first.connectionId), isNotNull);
    expect(int.tryParse(second.connectionId), isNotNull);
  });

  test('a stale session uses local createdAt, not a parsed peer id', () {
    final clock = FakeClock(DateTime.utc(2024, 1, 1, 0, 0, 0));
    final choice = SessionChoice(clock: clock, selfCoreId: 'aaa');
    final session = choice.acceptIncoming(
      connectionId: '1',
      remoteCoreId: 'zzz',
    );

    expect(session, isNotNull);
    clock.advance(const Duration(seconds: 11));
    expect(choice.isStale(session!, clock.now()), isTrue);
  });

  test('a response that arrives before tracking starts is kept', () async {
    final tracker = RequestTracker(
      timeout: const Duration(milliseconds: 20),
    );

    tracker.begin('req-1');
    tracker.onResponseId('req-1', succeeded: true);
    expect(await tracker.trackRequest('req-1'), isTrue);
  });

  test('a response after tracking starts completes the request', () async {
    final tracker = RequestTracker(
      timeout: const Duration(seconds: 1),
    );

    tracker.begin('req-2');
    final pending = tracker.trackRequest('req-2');
    tracker.onResponseId('req-2', succeeded: true);
    expect(await pending, isTrue);
  });

  test('a request that gets no response times out and is cleared', () async {
    final tracker = RequestTracker(
      timeout: const Duration(milliseconds: 20),
    );
    tracker.begin('req-timeout');
    expect(await tracker.trackRequest('req-timeout'), isFalse);
    expect(tracker.isTracking('req-timeout'), isFalse);
  });

  test('finished request ids are cleared from the tracker', () async {
    final tracker = RequestTracker(
      timeout: const Duration(seconds: 1),
    );
    tracker.begin('req-3');
    final pending = tracker.trackRequest('req-3');
    tracker.onResponseId('req-3', succeeded: true);
    await pending;
    expect(tracker.isTracking('req-3'), isFalse);
  });

  test('send fails when the data channel is missing', () {
    final channel = FakeDataChannel(hasChannel: false);
    expect(() => channel.send('payload'), throwsStateError);
    expect(channel.sent, isEmpty);
  });

  test('SDP send uses the peer id when one is present', () {
    expect(
      sdpRemotePeerId(remoteCoreId: 'core-1', remotePeerId: 'peer-9'),
      'peer-9',
    );
    expect(
      sdpRemotePeerId(remoteCoreId: 'core-1', remotePeerId: null),
      'core-1',
    );
  });

  test('adding self to recipients does not mutate the caller list', () {
    final original = ['peer-a', 'peer-b'];
    final recipients = recipientsForSend(original, 'self');
    expect(original, ['peer-a', 'peer-b']);
    expect(recipients, ['peer-a', 'peer-b']);
  });

  test('unsent sync waits for the data channel instead of a fixed delay',
      () async {
    final channel = FakeDataChannel(hasChannel: false);
    final waiting = waitForOpenChannel(
      channel,
      timeout: const Duration(milliseconds: 50),
      pollInterval: const Duration(milliseconds: 5),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    channel.hasChannel = true;
    expect(await waiting, isTrue);
  });

  test('unsent sync gives up when the data channel stays closed', () async {
    final channel = FakeDataChannel(hasChannel: false);
    expect(
      await waitForOpenChannel(
        channel,
        timeout: const Duration(milliseconds: 20),
        pollInterval: const Duration(milliseconds: 5),
      ),
      isFalse,
    );
  });
}
