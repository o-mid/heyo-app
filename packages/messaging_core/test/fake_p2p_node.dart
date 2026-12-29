class FakeP2pResponse {
  FakeP2pResponse({required this.id, this.error});

  final String id;
  final String? error;
}

class FakeP2pNode {
  final List<FakeP2pResponse> responses = [];
  void Function(FakeP2pResponse event)? onResponse;

  void emit(FakeP2pResponse event) {
    responses.add(event);
    onResponse?.call(event);
  }
}
