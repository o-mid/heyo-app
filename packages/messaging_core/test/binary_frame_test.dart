import 'dart:typed_data';

import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('a chunk round trips through encode and parse', () {
    final frame = BinaryFrame.chunkFrame(
      filename: 'photo.jpg',
      fileSize: 5,
      messageSize: 100000,
      chunkStart: 0,
      meta: {'messageId': 'm1', 'type': 'image'},
      chunk: [1, 2, 3, 4, 5],
    );

    final parsed = BinaryFrame.tryParse(frame.encode());
    expect(parsed, isNotNull);
    expect(parsed!.filename, 'photo.jpg');
    expect(parsed.fileSize, 5);
    expect(parsed.chunk, [1, 2, 3, 4, 5]);
    expect(parsed.meta['messageId'], 'm1');
    expect(parsed.isAck, isFalse);
  });

  test('an ack frame has an empty chunk and a newline header', () {
    final ack = BinaryFrame.ackFrame(
      messageSize: 100000,
      acknowledgeChunk: 0,
      acknowledgeFile: true,
    );
    final parsed = BinaryFrame.tryParse(ack.encode());
    expect(parsed, isNotNull);
    expect(parsed!.isAck, isTrue);
    expect(parsed.acknowledgeChunk, 0);
    expect(parsed.acknowledgeFile, isTrue);
    expect(parsed.chunk, isEmpty);
  });

  test('a malformed frame is dropped', () {
    expect(BinaryFrame.tryParse(const []), isNull);
    expect(BinaryFrame.tryParse(utf8Bytes('not-json')), isNull);
    expect(BinaryFrame.tryParse(utf8Bytes('{"filename":"a"}')), isNull);
  });

  test('the assembler waits for a missing chunk and then rebuilds the file', () {
    final bytes = List<int>.generate(2500, (i) => i % 256);
    final frames = splitBinaryFile(
      bytes: bytes,
      filename: 'clip.bin',
      meta: {'messageId': 'm2'},
      messageSize: 800,
    );
    expect(frames.length, greaterThan(1));

    final assembler = BinaryAssembler();
    expect(assembler.add(frames.last), isTrue);
    expect(assembler.isComplete, isFalse);
    expect(assembler.assemble(), isNull);

    for (final frame in frames) {
      assembler.add(frame);
    }
    expect(assembler.isComplete, isTrue);
    expect(assembler.assemble(), bytes);
  });

  test('split frames stay within the message size', () {
    final bytes = List<int>.filled(5000, 7);
    final frames = splitBinaryFile(
      bytes: bytes,
      filename: 'a.bin',
      meta: {'k': 'v'},
      messageSize: 1200,
    );
    for (final frame in frames) {
      expect(frame.encode().length, lessThanOrEqualTo(1200));
    }
    final rebuilt = BytesBuilder();
    for (final frame in frames) {
      rebuilt.add(frame.chunk);
    }
    expect(rebuilt.toBytes(), bytes);
  });
}

List<int> utf8Bytes(String text) => text.codeUnits;
