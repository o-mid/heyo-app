/// Send one encoded payload to a peer. The app adapter owns WebRTC.
abstract class DataSender {
  Future<void> send({
    required String remoteCoreId,
    required String payload,
  });
}
