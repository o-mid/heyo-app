import 'package:messaging_core/messaging_core.dart';

class MemorySender implements DataSender {
  final sent = <String>[];

  @override
  Future<void> send({
    required String remoteCoreId,
    required String payload,
  }) async {
    sent.add(payload);
  }
}
