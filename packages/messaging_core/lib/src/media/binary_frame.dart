import 'dart:convert';
import 'dart:typed_data';

/// One WebRTC binary frame: JSON header, newline, then the chunk bytes.
///
/// The 2024 sender used this shape. An ACK is the same shape with an empty
/// chunk and `type: acknowledge`.
class BinaryFrame {
  BinaryFrame({
    required this.header,
    required this.chunk,
  });

  final Map<String, dynamic> header;
  final List<int> chunk;

  String get filename => header['filename'] as String? ?? '';
  int get fileSize => header['fileSize'] as int? ?? 0;
  int get messageSize => header['messageSize'] as int? ?? 0;
  int get chunkStart => header['chunkStart'] as int? ?? 0;
  Map<String, dynamic> get meta {
    final raw = header['meta'];
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    return <String, dynamic>{};
  }

  bool get isAck => header['type'] == 'acknowledge';
  int get acknowledgeChunk => header['acknowledgeChunk'] as int? ?? -1;
  bool get acknowledgeFile => header['acknowledgeFile'] == true;

  Uint8List encode() {
    final headerBytes = utf8.encode('${jsonEncode(header)}\n');
    final out = BytesBuilder(copy: false)
      ..add(headerBytes)
      ..add(chunk);
    return out.toBytes();
  }

  static BinaryFrame? tryParse(List<int> bytes) {
    if (bytes.isEmpty) {
      return null;
    }
    final newline = bytes.indexOf(10);
    if (newline < 0) {
      return null;
    }
    try {
      final decoded = jsonDecode(utf8.decode(bytes.sublist(0, newline)));
      if (decoded is! Map) {
        return null;
      }
      return BinaryFrame(
        header: Map<String, dynamic>.from(decoded),
        chunk: bytes.sublist(newline + 1),
      );
    } catch (_) {
      return null;
    }
  }

  static BinaryFrame chunkFrame({
    required String filename,
    required int fileSize,
    required int messageSize,
    required int chunkStart,
    required Map<String, dynamic> meta,
    required List<int> chunk,
  }) {
    return BinaryFrame(
      header: {
        'filename': filename,
        'messageSize': messageSize,
        'chunkStart': chunkStart,
        'fileSize': fileSize,
        'meta': meta,
      },
      chunk: chunk,
    );
  }

  static BinaryFrame ackFrame({
    required int messageSize,
    required int acknowledgeChunk,
    required bool acknowledgeFile,
  }) {
    return BinaryFrame(
      header: {
        'messageSize': messageSize,
        'type': 'acknowledge',
        'acknowledgeChunk': acknowledgeChunk,
        'acknowledgeFile': acknowledgeFile,
      },
      chunk: const [],
    );
  }
}

/// Collects chunks until every byte of the file is present.
class BinaryAssembler {
  BinaryAssembler();

  final Map<int, BinaryFrame> _chunks = {};
  String? filename;
  int fileSize = 0;
  Map<String, dynamic> meta = {};

  bool get isComplete {
    if (fileSize <= 0) {
      return false;
    }
    return nextMissingStart() == fileSize;
  }

  /// Add one data chunk. Returns false when the frame is not usable.
  bool add(BinaryFrame frame) {
    if (frame.isAck || frame.chunk.isEmpty) {
      return false;
    }
    if (frame.filename.isEmpty || frame.fileSize <= 0) {
      return false;
    }
    if (filename != null && filename != frame.filename) {
      reset();
    }
    filename = frame.filename;
    fileSize = frame.fileSize;
    meta = frame.meta;
    _chunks[frame.chunkStart] = frame;
    return true;
  }

  int nextMissingStart() {
    var offset = 0;
    while (offset < fileSize) {
      final frame = _chunks[offset];
      if (frame == null) {
        return offset;
      }
      offset += frame.chunk.length;
    }
    return offset;
  }

  Uint8List? assemble() {
    if (!isComplete) {
      return null;
    }
    final out = BytesBuilder(copy: false);
    var offset = 0;
    while (offset < fileSize) {
      final frame = _chunks[offset]!;
      out.add(frame.chunk);
      offset += frame.chunk.length;
    }
    return out.toBytes();
  }

  void reset() {
    _chunks.clear();
    filename = null;
    fileSize = 0;
    meta = {};
  }
}

const defaultBinaryMessageSize = 100000;

/// Split [bytes] into frames that fit [messageSize], including the header.
List<BinaryFrame> splitBinaryFile({
  required List<int> bytes,
  required String filename,
  required Map<String, dynamic> meta,
  int messageSize = defaultBinaryMessageSize,
}) {
  final frames = <BinaryFrame>[];
  var start = 0;
  while (start < bytes.length || (bytes.isEmpty && frames.isEmpty)) {
    final probe = BinaryFrame.chunkFrame(
      filename: filename,
      fileSize: bytes.length,
      messageSize: messageSize,
      chunkStart: start,
      meta: meta,
      chunk: const [],
    );
    final headerLength = probe.encode().length;
    var room = messageSize - headerLength;
    if (room < 1) {
      room = 1;
    }
    final end = start + room > bytes.length ? bytes.length : start + room;
    frames.add(
      BinaryFrame.chunkFrame(
        filename: filename,
        fileSize: bytes.length,
        messageSize: messageSize,
        chunkStart: start,
        meta: meta,
        chunk: bytes.sublist(start, end),
      ),
    );
    if (bytes.isEmpty) {
      break;
    }
    start = end;
  }
  return frames;
}
