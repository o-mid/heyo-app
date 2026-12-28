
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:heyo/app/modules/shared/utils/ice_servers.dart';
import 'package:heyo/app/modules/shared/utils/app_log.dart';

class WebRTCConnectionManager{
  String sdpSemantics = 'unified-plan';

  static Map<String, dynamic> get iceServers => IceServers.config();

  static const Map<String, dynamic> config = {
    'mandatory': {},
    'optional': [
      {'DtlsSrtpKeyAgreement': true},
    ]
  };

  static const Map<String, dynamic> dcConstraints = {
    'mandatory': {
      'OfferToReceiveAudio': false,
      'OfferToReceiveVideo': false,
    },
    'optional': [],
  };

  WebRTCConnectionManager();



  void setListeners(
    //  MediaStream? localStream,
      RTCPeerConnection pc, {
       // Function(RTCDataChannel dataChannel)? onAddDataChannel,
     //   Function(MediaStream mediaStream)? onAddRemoteStream,
      //  Function(RTCPeerConnectionState connectionState)?,
        //onConnectionStateChangeStage,
        Function(RTCIceCandidate candidate)? onIceCandidate,
      }) {

    pc.onRenegotiationNeeded=(){
      AppLog.write('rtc-renegotiation');
    };
    pc.onIceCandidate = (candidate) {
      if(candidate==null){
        return;
      }
      onIceCandidate?.call(candidate);
    };
     pc.onIceGatheringState = (RTCIceGatheringState state) {
      AppLog.write('ice-gathering-state', {'state': state.name});
    };

  }

  Future<RTCSessionDescription> setupUpOffer(
      RTCPeerConnection pc ,String media) async {
    RTCSessionDescription sessionDescription =
    await pc.createOffer(media == 'data' ?  dcConstraints : {});
    await pc.setLocalDescription(sessionDescription);
    return sessionDescription;
  }

  Future<RTCSessionDescription> setupAnswer(
      RTCPeerConnection pc ,String media) async {
    RTCSessionDescription sessionDescription =
    await pc.createAnswer(media == 'data' ?  dcConstraints : {});
    await pc.setLocalDescription(sessionDescription);
    return sessionDescription;
  }

  Future<RTCPeerConnection> createRTCPeerConnection() async {
    RTCPeerConnection pc = await createPeerConnection({
      ...iceServers,
      ...{'sdpSemantics': sdpSemantics}
    }, config);
    return pc;
  }
}