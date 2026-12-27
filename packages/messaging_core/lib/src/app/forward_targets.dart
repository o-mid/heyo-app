class ForwardContact {
  ForwardContact({required this.coreId, required this.name});

  final String coreId;
  final String name;
}

/// Live forward screen uses three hard-coded mock users.
List<ForwardContact> forwardTargets(List<ForwardContact> contacts) {
  return List<ForwardContact>.from(contacts);
}
