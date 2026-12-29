import 'dart:async';

import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

import 'fake_account_session.dart';

void main() {
  test('logout opens intro when the account is gone', () async {
    final session = FakeAccountSession(loggedIn: true);
    expect(await logoutShouldOpenIntro(session), isTrue);
    expect(session.loggedIn, isFalse);
  });

  test('logout does not wait for the account stream to become true', () async {
    final session = FakeAccountSession(loggedIn: true);
    final opened = logoutShouldOpenIntro(session).timeout(
      const Duration(milliseconds: 50),
    );
    expect(await opened, isTrue);
  });

  test('waitForResult completes when the condition matches', () async {
    final controller = StreamController<bool>();
    addTearDown(controller.close);
    final pending = waitForResult(
      controller.stream,
      (value) => value == false,
      timeout: const Duration(seconds: 1),
    );
    controller.add(false);
    expect(await pending, isFalse);
  });

  test('waitForResult times out instead of hanging', () async {
    final controller = StreamController<bool>();
    addTearDown(controller.close);
    expect(
      () => waitForResult(
        controller.stream,
        (value) => value == true,
        timeout: const Duration(milliseconds: 20),
      ),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('gallery grid uses the album asset count', () {
    expect(galleryItemCount(hasPath: true, assetCount: 12), 12);
    expect(galleryItemCount(hasPath: false, assetCount: 12), 0);
  });

  test('a received location pin stays on the message coordinates', () {
    final pin = locationPin(
      messageLat: 35.7,
      messageLng: 51.4,
      isFromMe: false,
      isLive: true,
      readerLat: 10,
      readerLng: 20,
    );
    expect(pin.latitude, 35.7);
    expect(pin.longitude, 51.4);
  });

  test('the sender live share may follow local GPS', () {
    final pin = locationPin(
      messageLat: 35.7,
      messageLng: 51.4,
      isFromMe: true,
      isLive: true,
      readerLat: 10,
      readerLng: 20,
    );
    expect(pin.latitude, 10);
    expect(pin.longitude, 20);
  });

  test('the reader map does not track GPS for a received pin', () {
    expect(
      mapShouldTrackReader(isFromMe: false, isLive: false),
      isFalse,
    );
    expect(
      mapShouldTrackReader(isFromMe: false, isLive: true),
      isFalse,
    );
  });

  test('an invalid CallKit uuid is rejected', () {
    expect(parseCallUuid('not-a-uuid'), isNull);
    expect(
      parseCallUuid('AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE'),
      'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE',
    );
  });

  test('a non-VoIP push still completes', () {
    expect(shouldCompletePush(isVoip: false), isTrue);
    expect(shouldCompletePush(isVoip: true), isTrue);
  });

  test('forward targets come from real contacts, not the mock list', () {
    final contacts = [
      ForwardContact(coreId: 'real-1', name: 'Ada'),
      ForwardContact(coreId: 'real-2', name: 'Bea'),
    ];
    expect(
      forwardTargets(contacts).map((c) => c.coreId),
      ['real-1', 'real-2'],
    );
    expect(
      forwardTargets(contacts).any((c) => c.name == 'Crapps Wallbanger'),
      isFalse,
    );
  });
}
