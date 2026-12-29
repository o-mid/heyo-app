import 'package:messaging_core/messaging_core.dart';

class FakeDataChannel implements ChannelReady {
  FakeDataChannel({this.hasChannel = true});

  bool hasChannel;
  final List<String> sent = [];

  @override
  bool get isOpen => hasChannel;

  /// A missing channel is a failed send. The caller must not treat it as written.
  void send(String text) {
    if (!hasChannel) {
      throw StateError('data channel is not open');
    }
    sent.add(text);
  }
}
