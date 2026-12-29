import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_p2p_communicator/flutter_p2p_communicator.dart';
import 'package:flutter_p2p_communicator/model/req_res_model.dart';
import 'package:get/get.dart';
import 'package:heyo/app/modules/shared/controllers/connection_controller.dart';
import 'package:heyo/app/modules/shared/data/providers/events/send_event_provider.dart';
import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:heyo/app/modules/messages/connection/multiple_connections.dart';
import 'package:heyo/app/modules/p2p_node/p2p_state.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';
import 'package:heyo/app/modules/shared/providers/crypto/storage/libp2p_storage_provider.dart';
import 'package:heyo/app/routes/app_pages.dart';

class P2PNodeResponseStream {
  P2PNodeResponseStream({
    required this.p2pState,
    required this.libP2PStorageProvider,
    required this.accountRepository,
    required this.sendEventProvider,
    required this.connectionController,
  }) {
    //_checkAddressJob();
  }

  SendEventProvider sendEventProvider;
  StreamSubscription<P2PReqResNodeModel?>? _nodeResponseSubscription;
  bool advertiseRequested = false;
  final P2PState p2pState;

  //bool shouldCheckAddrs = false;
  LibP2PStorageProvider libP2PStorageProvider;
  ConnectionController connectionController;

  /// temporarily added here since there is nothing to determine this class is in
  /// data or domain layer
  AccountRepository accountRepository;

  void setUp() {
    _setUpResponseStream();
  }

  void reset() {
    //shouldCheckAddrs = false;
    advertiseRequested = false;
    p2pState.responses = [];
    _nodeResponseSubscription?.cancel();
    _nodeResponseSubscription = null;
  }

  _setUpResponseStream() {
    _nodeResponseSubscription ??= FlutterP2pCommunicator.responseStream
        ?.distinct()
        .where((event) => event != null)
        .listen((event) async {
      _onNewResponseEvent(event!);
    });
  }

  _onNewResponseEvent(P2PReqResNodeModel event) async {
    // 1. prints the event info
    // 2. check for advertised and if so send a advertise response

    final responseId = event.id;
    if (responseId != null) {
      p2pState.onResponse(responseId, succeeded: event.error == null);
    }

    AppLog.write('p2p-response', {
      'eventName': event.name.toString(),
      'eventId': event.id,
      'hasError': event.error != null,
    });

    if (event.error != null) {
      unawaited(
        sendEventProvider.sendErrorEvent(
          'p2p-node-error',
          {
            'event': event.name.toString(),
            'hasError': true,
            'advertised': p2pState.advertise.value.toString(),
            'connection_status':
                connectionController.currentConnectionStatus.value.toString(),
            'network_type' : (await Connectivity().checkConnectivity()).name,
          },
        ),
      );
    }

    p2pState.responses.add(event);
    AppLog.write('p2p-response-done', {
      'eventId': event.id,
      'eventName': event.name.toString(),
      'hasError': event.error != null,
    });

  /*  if (event.name == P2PReqResNodeNames.connect && event.error == null) {
      final info = P2PReqResNodeModel(name: P2PReqResNodeNames.advertise);
      Future.delayed(const Duration(seconds: 1), () async {
        final id = await FlutterP2pCommunicator.sendRequest(info: info);
      });
      *//* -------------------------------------------------------------------------- *//*
      *//*                                  get addrs                                 *//*
      *//* -------------------------------------------------------------------------- *//*
      await FlutterP2pCommunicator.sendRequest(
          info: P2PReqResNodeModel(name: P2PReqResNodeNames.peerID));

      await FlutterP2pCommunicator.sendRequest(
          info: P2PReqResNodeModel(name: P2PReqResNodeNames.addrs));
    } else if (event.name == P2PReqResNodeNames.advertise &&
        event.error == null) {
      // now you can start talking or communicating to others
      p2pState.advertise.value = true;
    } else*/ if (event.name == P2PReqResNodeNames.addDelegatedCoreID &&
        event.error != null &&
        event.error!.contains('invalid')) {
      await accountRepository.logout();
      if (Get.isRegistered<MultipleConnectionHandler>()) {
        Get.find<MultipleConnectionHandler>().reset();
      }
      await Get.offAllNamed(AppPages.INITIAL);
    } else if (event.name == P2PReqResNodeNames.addrs && event.error == null) {
      p2pState.address.value = (event.body!["addrs"] as List<dynamic>)
          .map((e) => e.toString())
          .toList();
      // _checkAddrs(p2pState.address.value);
    }
    if (event.name == P2PReqResNodeNames.peerID && event.error == null) {
      p2pState.peerId.value = event.body!["peerID"].toString();
    }
  }

/*  Future<void> _checkAddressJob() async {
    return Future.delayed(const Duration(seconds: 15), () async {
      if (shouldCheckAddrs) {
        await FlutterP2pCommunicator.sendRequest(
          info: P2PReqResNodeModel(name: P2PReqResNodeNames.addrs),
        );
      }
      _checkAddressJob();
    });
  }*/

/*
  Future<void> _checkAddrs(List<String> addresses) async {
    var isConnected = false;
    for (final element in addresses) {
      if (element.contains("p2p-circuit") && element.contains("ip")) {
        isConnected = true;
      }
    }
    if (isConnected != true) {
      _applyConnectRequest();
    }
  }
*/
/*
  Future<void> _applyConnectRequest() async {
    await Future.forEach(libP2PNodes, (P2PAddrModel element) async {
      unawaited(_sendConnectRequest(element));
    });
  }*/

/*
  Future<void> _sendConnectRequest(P2PAddrModel element) async {
    final info = P2PReqResNodeModel(
      name: P2PReqResNodeNames.connect,
      body: element.toJson(),
    );

    final result = await p2pState
        .trackRequest(await FlutterP2pCommunicator.sendRequest(info: info));
    if (result != true) {
      Future.delayed(const Duration(seconds: 4), () async {
        unawaited(_sendConnectRequest(element));
      });
    }
  }
*/
}
