import 'dart:async';
import 'dart:typed_data';

import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('binary receive rebuilds a file from synthetic frames and acks each chunk',
      () async {
    final bytes = List<int>.generate(1800, (i) => i % 256);
    final frames = splitBinaryFile(
      bytes: bytes,
      filename: 'clip.bin',
      meta: {
        'messageId': 'media-1',
        'type': 'file',
        'chatId': 'chat-1',
      },
      messageSize: 700,
    );
    expect(frames.length, greaterThan(1));

    final session = BinaryReceiveSession();
    BinaryReceiveOutcome? last;
    for (final frame in frames) {
      last = session.handle(
        remoteCoreId: 'peer',
        bytes: frame.encode(),
      );
      expect(last.dropped, isFalse);
      expect(last.ack, isNotNull);
      final ack = BinaryFrame.tryParse(last.ack!);
      expect(ack, isNotNull);
      expect(ack!.isAck, isTrue);
      expect(ack.acknowledgeChunk, frame.chunkStart);
    }

    expect(last!.fileBytes, bytes);
    expect(last.filename, 'clip.bin');
    expect(last.meta['messageId'], 'media-1');
  });

  test('a retry resends the same synthetic chunk until the ack arrives',
      () async {
    final frame = splitBinaryFile(
      bytes: Uint8List.fromList([9, 8, 7, 6]),
      filename: 'a.bin',
      meta: {'messageId': 'media-2'},
      messageSize: 400,
    ).single;
    final encoded = frame.encode();
    var sends = 0;
    var acks = 0;

    final ok = await sendBinaryChunkWithRetry(
      send: () async {
        sends += 1;
        expect(encoded, isNotEmpty);
      },
      waitForAck: () async {
        acks += 1;
        if (acks < 3) {
          throw TimeoutException('binary ack timeout');
        }
      },
    );

    expect(ok, isTrue);
    expect(sends, 3);
    expect(acks, 3);
  });

  test('five failed acks stop the retry and report failure', () async {
    var sends = 0;
    final ok = await sendBinaryChunkWithRetry(
      send: () async {
        sends += 1;
      },
      waitForAck: () async {
        throw TimeoutException('binary ack timeout');
      },
    );
    expect(ok, isFalse);
    expect(sends, 5);
  });
}
