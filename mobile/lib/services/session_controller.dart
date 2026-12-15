import 'package:flutter/foundation.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

import 'api_service.dart';

enum SessionConnectionState {
  idle,
  joining,
  connected,
  leaving,
  disconnected,
  error,
}

class SessionController extends ChangeNotifier {
  SessionController(this._api, {String appId = ApiConfig.agoraAppId})
      : _appId = appId;

  final ApiClient _api;
  final String _appId;
  RtcEngine? engine;
  final Set<int> remoteUids = {};
  bool reconnecting = false;
  SessionConnectionState state = SessionConnectionState.idle;
  String? sessionId;
  String? channelName;
  String? rtcToken;
  String? uid;
  DateTime? tokenExpiresAt;
  String? errorMessage;
  bool microphoneEnabled = true;
  bool cameraEnabled = true;

  Future<void> joinSession(String id) async {
    state = SessionConnectionState.joining;
    errorMessage = null;
    notifyListeners();
    try {
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        final permissions = await [
          Permission.camera,
          Permission.microphone,
        ].request();
        if (!permissions.values.every((status) => status.isGranted)) {
          throw const ApiException(
              403, 'Camera and microphone permissions are required');
        }
      }
      final response = await _api.postSession('/sessions/$id/video-token');
      final data = response['data'] is Map<String, dynamic>
          ? response['data'] as Map<String, dynamic>
          : response;
      sessionId = id;
      channelName = data['channel_name']?.toString();
      rtcToken = data['token']?.toString();
      uid = data['uid']?.toString();
      final expires = data['expires_at'];
      tokenExpiresAt = expires is num
          ? DateTime.fromMillisecondsSinceEpoch(expires.toInt() * 1000)
          : null;
      final channel = channelName;
      final token = rtcToken;
      final localUid = int.tryParse(uid ?? '');
      final appId = data['app_id']?.toString() ?? _appId;
      if (appId.isEmpty ||
          channel == null ||
          token == null ||
          localUid == null) {
        throw const ApiException(500, 'Video configuration was incomplete');
      }
      await _initializeEngine(appId);
      await engine!.joinChannel(
        token: token,
        channelId: channel,
        uid: localUid,
        options: const ChannelMediaOptions(
          channelProfile: ChannelProfileType.channelProfileCommunication,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );
      // The connected state is set by onJoinChannelSuccess, not by token retrieval.
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = SessionConnectionState.error;
    } catch (error) {
      errorMessage = 'Unable to join video session: $error';
      state = SessionConnectionState.error;
    }
    notifyListeners();
  }

  Future<void> leaveSession() async {
    if (sessionId == null && engine == null) return;
    state = SessionConnectionState.leaving;
    notifyListeners();
    try {
      try {
        await engine?.leaveChannel();
      } finally {
        await engine?.release();
        engine = null;
        remoteUids.clear();
      }
      if (sessionId != null) {
        await _api.postSession('/sessions/$sessionId/leave');
      }
      state = SessionConnectionState.disconnected;
      sessionId = null;
      channelName = null;
      rtcToken = null;
      uid = null;
    } catch (error) {
      errorMessage = error.toString();
      state = SessionConnectionState.error;
    }
    notifyListeners();
  }

  void toggleCamera() {
    cameraEnabled = !cameraEnabled;
    engine?.muteLocalVideoStream(!cameraEnabled);
    notifyListeners();
  }

  void toggleMicrophone() {
    microphoneEnabled = !microphoneEnabled;
    engine?.muteLocalAudioStream(!microphoneEnabled);
    notifyListeners();
  }

  Future<void> _initializeEngine(String appId) async {
    if (engine != null) return;
    final rtcEngine = createAgoraRtcEngine();
    engine = rtcEngine;
    await rtcEngine.initialize(RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication));
    rtcEngine.registerEventHandler(RtcEngineEventHandler(
      onJoinChannelSuccess: (_, __) {
        state = SessionConnectionState.connected;
        reconnecting = false;
        notifyListeners();
      },
      onUserJoined: (_, id, __) {
        remoteUids.add(id);
        notifyListeners();
      },
      onUserOffline: (_, id, __) {
        remoteUids.remove(id);
        notifyListeners();
      },
      onTokenPrivilegeWillExpire: (_, __) => _renewToken(),
      onConnectionStateChanged: (_, connectionState, __) {
        reconnecting =
            connectionState == ConnectionStateType.connectionStateReconnecting;
        if (connectionState == ConnectionStateType.connectionStateFailed) {
          errorMessage = 'Video connection failed';
          state = SessionConnectionState.error;
        }
        notifyListeners();
      },
      onError: (code, message) {
        errorMessage = 'Agora error $code: $message';
        state = SessionConnectionState.error;
        notifyListeners();
      },
    ));
    await rtcEngine.enableVideo();
    await rtcEngine.startPreview();
  }

  Future<void> _renewToken() async {
    final id = sessionId;
    if (id == null || engine == null) return;
    try {
      final response = await _api.postSession('/sessions/$id/video-token');
      final data = response['data'] is Map<String, dynamic>
          ? response['data'] as Map<String, dynamic>
          : response;
      final token = data['token']?.toString();
      if (token == null) {
        throw const ApiException(500, 'Token renewal response was incomplete');
      }
      if (state == SessionConnectionState.leaving || engine == null) return;
      rtcToken = token;
      await engine!.renewToken(token);
    } on ApiException catch (error) {
      errorMessage = error.message;
      state = SessionConnectionState.error;
      notifyListeners();
    }
  }
}
