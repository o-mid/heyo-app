class FakeDataChannel {
  FakeDataChannel({this.hasChannel = true});

  bool hasChannel;
  final List<String> sent = [];

  /// A missing channel is a failed send. The caller must not treat it as written.
  void send(String text) {
    if (!hasChannel) {
      throw StateError('data channel is not open');
    }
    sent.add(text);
  }
}
