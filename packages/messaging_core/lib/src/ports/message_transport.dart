/// Send encoded messaging payloads to a remote peer.
abstract class MessageTransport {
  Future<void> send(String remoteCoreId, String encoded);
}