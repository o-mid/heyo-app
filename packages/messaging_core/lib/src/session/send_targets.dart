import '../ports/channel_ready.dart';

/// Live sendSDP currently passes remoteCoreId as the peer id.
/// Use the peer id when the connection already has one.
String sdpRemotePeerId({
  required String remoteCoreId,
  String? remotePeerId,
}) {
  if (remotePeerId != null && remotePeerId.isNotEmpty) {
    return remotePeerId;
  }
  return remoteCoreId;
}

/// Copy the list before adding self. The live send path mutates the caller list.
List<String> recipientsForSend(List<String> remoteCoreIds, String selfCoreId) {
  final copy = List<String>.from(remoteCoreIds);
  if (!copy.contains(selfCoreId)) {
    copy.add(selfCoreId);
  }
  return copy.where((id) => id != selfCoreId).toList();
}

/// Wait until the data channel is open. The live sync path waits 5 seconds
/// even when the channel is already up, and sends anyway when it is not.
Future<bool> waitForOpenChannel(
  ChannelReady channel, {
  required Duration timeout,
  Duration pollInterval = const Duration(milliseconds: 50),
  Future<void> Function(Duration duration)? delay,
}) async {
  final wait = delay ?? Future.delayed;
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (channel.isOpen) {
      return true;
    }
    await wait(pollInterval);
  }
  return channel.isOpen;
}
