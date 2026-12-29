import 'dart:typed_data';

import 'binary_frame.dart';

class BinaryReceiveOutcome {
  BinaryReceiveOutcome({
    this.dropped = false,
    this.dropReason,
    this.ack,
    this.isAck = false,
    this.acknowledgeChunk = -1,
    this.fileBytes,
    this.filename,
    this.meta = const {},
  });

  final bool dropped;
  final String? dropReason;
  final Uint8List? ack;
  final bool isAck;
  final int acknowledgeChunk;
  final Uint8List? fileBytes;
  final String? filename;
  final Map<String, dynamic> meta;
}

/// Assembles incoming binary frames for each remote peer.
class BinaryReceiveSession {
  final Map<String, BinaryAssembler> _assemblers = {};

  BinaryReceiveOutcome handle({
    required String remoteCoreId,
    required List<int> bytes,
  }) {
    final frame = BinaryFrame.tryParse(bytes);
    if (frame == null) {
      return BinaryReceiveOutcome(dropped: true, dropReason: 'bad binary');
    }
    if (frame.isAck) {
      return BinaryReceiveOutcome(
        isAck: true,
        acknowledgeChunk: frame.acknowledgeChunk,
      );
    }
    final assembler = _assemblers.putIfAbsent(
      remoteCoreId,
      BinaryAssembler.new,
    );
    if (!assembler.add(frame)) {
      return BinaryReceiveOutcome(
        dropped: true,
        dropReason: 'bad binary chunk',
      );
    }
    final ack = BinaryFrame.ackFrame(
      messageSize: frame.messageSize,
      acknowledgeChunk: frame.chunkStart,
      acknowledgeFile: assembler.isComplete,
    ).encode();
    if (!assembler.isComplete) {
      return BinaryReceiveOutcome(ack: ack);
    }
    final fileBytes = assembler.assemble();
    final filename = assembler.filename ?? 'file';
    final meta = Map<String, dynamic>.from(assembler.meta);
    assembler.reset();
    _assemblers.remove(remoteCoreId);
    return BinaryReceiveOutcome(
      ack: ack,
      fileBytes: fileBytes,
      filename: filename,
      meta: meta,
    );
  }
}

/// Send one binary chunk and wait for its ACK. Retries up to [maxAttempts].
Future<bool> sendBinaryChunkWithRetry({
  required Future<void> Function() send,
  required Future<void> Function() waitForAck,
  int maxAttempts = 5,
  void Function(int attempt, Object error)? onRetry,
}) async {
  Object? lastError;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    try {
      final ack = waitForAck();
      // Start the waiter first so a fast ACK is not missed, and catch a
      // waiter that fails before send returns.
      ack.ignore();
      await send();
      await ack;
      return true;
    } catch (error) {
      lastError = error;
      onRetry?.call(attempt + 1, error);
    }
  }
  if (lastError != null) {
    return false;
  }
  return false;
}
