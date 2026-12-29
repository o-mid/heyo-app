import 'package:flutter_p2p_communicator/model/req_res_model.dart';
import 'package:get/get.dart';
import 'package:messaging_core/messaging_core.dart';

class P2PState extends GetxController {
  final address = <String>[].obs;
  final peerId = "".obs;
  final advertise = false.obs;
  List<P2PReqResNodeModel> responses = [];
  final RequestTracker tracker = RequestTracker();

  void onResponse(String id, {required bool succeeded}) {
    tracker.onResponseId(id, succeeded: succeeded);
  }

  Future<bool> trackRequest(String id) {
    return tracker.trackRequest(id);
  }

  void reset() {
    advertise.value = false;
    address.value = [];
    peerId.value = "";
  }
}
