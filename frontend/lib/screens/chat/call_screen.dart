import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../../services/call_audio_service.dart';
import '../../services/device_security_service.dart';
import '../../services/notification_service.dart';
import '../../services/realtime_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

/// Tracks whether an active call UI is currently presented to suppress duplicate invites.
class CallSessionTracker {
  CallSessionTracker._();
  static bool active = false;
}

/// Global overlay host that surfaces incoming voice/video calls on any screen.
class IncomingCallHost extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  const IncomingCallHost({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  @override
  State<IncomingCallHost> createState() => _IncomingCallHostState();
}

class _IncomingCallHostState extends State<IncomingCallHost> {
  StreamSubscription<Map<String, dynamic>>? _sub;
  StreamSubscription<void>? _shakeSub;
  StreamSubscription<DateTime>? _screenshotSub;
  Map<String, dynamic>? _pendingInvite;
  final Set<String> _handledCallIds = {};
  Timer? _autoTimeout;
  bool _feedbackSheetOpen = false;
  bool _showScreenshotBanner = false;
  Timer? _screenshotBannerTimer;

  @override
  void initState() {
    super.initState();
    _sub = RealtimeService.instance.events.listen(_onEvent);
    NotificationService.instance.addResumeCallback(_reconcileActiveCalls);
    _shakeSub = DeviceSecurityService.instance.onShake.listen((_) {
      _openQuickFeedbackOnShake();
    });
    _screenshotSub = DeviceSecurityService.instance.onScreenshot.listen((_) {
      if (!mounted) return;
      setState(() => _showScreenshotBanner = true);
      _screenshotBannerTimer?.cancel();
      _screenshotBannerTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _showScreenshotBanner = false);
      });
    });
  }

  @override
  void dispose() {
    NotificationService.instance.removeResumeCallback(_reconcileActiveCalls);
    _autoTimeout?.cancel();
    _screenshotBannerTimer?.cancel();
    _sub?.cancel();
    _shakeSub?.cancel();
    _screenshotSub?.cancel();
    CallAudioService.instance.stop();
    super.dispose();
  }

  Future<void> _openQuickFeedbackOnShake() async {
    final navContext = widget.navigatorKey.currentContext;
    if (navContext == null || _feedbackSheetOpen) return;
    _feedbackSheetOpen = true;
    final ctrl = TextEditingController();
    bool sending = false;
    await showModalBottomSheet<void>(
      context: navContext,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.bug_report_outlined,
                      color: VynkColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Shake Bug Report',
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Spotted something off? Tell us what happened on this screen.',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  autofocus: true,
                  style: TextStyle(color: VynkColors.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Describe the bug or quick feedback...',
                  ),
                ),
                const SizedBox(height: 14),
                VynkButton(
                  label: sending ? 'Sending...' : 'Send Report',
                  loading: sending,
                  onPressed: sending
                      ? null
                      : () async {
                          final msg = ctrl.text.trim();
                          if (msg.length < 3) return;
                          setSheetState(() => sending = true);
                          try {
                            await ApiService().submitFeedback(
                              category: 'shake_bug',
                              message: msg,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (_) {
                            setSheetState(() => sending = false);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    ctrl.dispose();
    _feedbackSheetOpen = false;
  }

  Future<void> _reconcileActiveCalls() async {
    if (!mounted || CallSessionTracker.active || _pendingInvite != null) return;
    try {
      final active = await ApiService().getActiveCalls();
      if (!mounted || active.isEmpty) return;
      final first = active.first;
      _onEvent({
        'type': 'call_invite',
        'call_id': first['call_id'],
        'call_type': first['call_type'],
        'caller_id': first['caller_id'],
        'caller_name': first['caller_name'],
        'caller_mbti': first['caller_mbti'],
        'caller_photo_version': first['caller_photo_version'],
      });
    } catch (_) {}
  }

  void _onEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['type'];
    if (type == 'call_invite') {
      final callerId = event['caller_id']?.toString() ?? '';
      final callId = event['call_id']?.toString() ?? '';
      if (callId.isNotEmpty &&
          (_pendingInvite?['call_id']?.toString() == callId ||
              _handledCallIds.contains(callId))) {
        return;
      }
      if (CallSessionTracker.active || _pendingInvite != null) {
        if (callerId.isNotEmpty) {
          RealtimeService.instance.sendRaw({
            'type': 'call_decline',
            'to': callerId,
            'call_id': callId,
            'reason': 'busy',
          });
        }
        return;
      }
      if (callId.isNotEmpty) {
        _handledCallIds.add(callId);
      }
      HapticFeedback.heavyImpact();
      CallAudioService.instance.startIncomingRingtone();
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
        NotificationService.instance.showIncomingCallNotification(event);
      }
      setState(() => _pendingInvite = event);
      _autoTimeout?.cancel();
      _autoTimeout = Timer(const Duration(seconds: 35), _decline);
    } else if (type == 'call_end' || type == 'call_rejected') {
      final cid = event['call_id']?.toString();
      if (_pendingInvite != null &&
          (cid == null || cid == _pendingInvite!['call_id'])) {
        _autoTimeout?.cancel();
        CallAudioService.instance.stop();
        NotificationService.instance.cancelIncomingCallNotification();
        setState(() => _pendingInvite = null);
      }
    }
  }

  void _decline() {
    _autoTimeout?.cancel();
    CallAudioService.instance.stop();
    NotificationService.instance.cancelIncomingCallNotification();
    final invite = _pendingInvite;
    if (invite == null) return;
    final callerId = invite['caller_id']?.toString() ?? '';
    final callId = invite['call_id']?.toString() ?? '';
    if (callerId.isNotEmpty) {
      RealtimeService.instance.sendRaw({
        'type': 'call_decline',
        'to': callerId,
        'call_id': callId,
        'reason': 'declined',
      });
    }
    setState(() => _pendingInvite = null);
    if (callId.isNotEmpty) {
      unawaited(
        ApiService().respondToCallSession(
          callId: callId,
          action: 'decline',
          reason: 'declined',
        ),
      );
    }
  }

  void _accept() {
    _autoTimeout?.cancel();
    CallAudioService.instance.stop();
    NotificationService.instance.cancelIncomingCallNotification();
    final invite = _pendingInvite;
    if (invite == null) return;
    setState(() => _pendingInvite = null);

    final nav = widget.navigatorKey.currentState;
    if (nav == null) return;

    final callerId = invite['caller_id']?.toString() ?? '';
    final callerName = invite['caller_name']?.toString() ?? 'Vynk Match';
    final callerPhoto = invite['caller_photo_version']?.toString();
    final callId = invite['call_id']?.toString() ?? '';
    final isVideo = invite['call_type'] == 'video';

    nav.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => VynkCallScreen(
          otherUserId: callerId,
          otherUserName: callerName,
          otherUserPhotoVersion: callerPhoto,
          callId: callId,
          isVideo: isVideo,
          isIncoming: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invite = _pendingInvite;
    return Stack(
      children: [
        widget.child,
        if (_showScreenshotBanner)
          Positioned(
            bottom: MediaQuery.paddingOf(context).bottom + 76,
            left: 24,
            right: 24,
            child: IgnorePointer(
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: VynkColors.surface.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: VynkColors.borderSubtle),
                      boxShadow: VynkColors.surfaceShadow(
                        opacity: 0.25,
                        blurRadius: 12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: VynkColors.textSecondary,
                          size: 15,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Screenshot noticed · Logged privately',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (invite != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 10,
            left: 14,
            right: 14,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: VynkColors.surface.withValues(alpha: 0.98),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: VynkColors.primary.withValues(alpha: 0.45),
                  ),
                  boxShadow: VynkColors.primaryGlow(opacity: 0.25),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: VynkColors.surfaceLight,
                      backgroundImage: CachedNetworkImageProvider(
                        VynkImages.userPhoto(
                          userId: invite['caller_id']?.toString() ?? '',
                          photoVersion:
                              invite['caller_photo_version']?.toString(),
                          fallbackSeed:
                              invite['caller_name']?.toString() ?? 'Vynk',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            invite['caller_name']?.toString() ?? 'Vynk Match',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            invite['call_type'] == 'video'
                                ? 'Incoming video call...'
                                : 'Incoming voice call...',
                            style: GoogleFonts.outfit(
                              color: VynkColors.primaryLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Decline call',
                      onPressed: _decline,
                      style: IconButton.styleFrom(
                        backgroundColor: VynkColors.nope,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.call_end_rounded, size: 20),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Accept call',
                      onPressed: _accept,
                      style: IconButton.styleFrom(
                        backgroundColor: VynkColors.success,
                        foregroundColor: Colors.white,
                      ),
                      icon: Icon(
                        invite['call_type'] == 'video'
                            ? Icons.videocam_rounded
                            : Icons.call_rounded,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class VynkCallScreen extends StatefulWidget {
  final String otherUserId;
  final String otherUserName;
  final String? otherUserPhotoVersion;
  final String callId;
  final bool isVideo;
  final bool isIncoming;

  const VynkCallScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserPhotoVersion,
    required this.callId,
    required this.isVideo,
    required this.isIncoming,
  });

  @override
  State<VynkCallScreen> createState() => _VynkCallScreenState();
}

class _VynkCallScreenState extends State<VynkCallScreen> {
  final _localRenderer = RTCVideoRenderer();
  final _remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescSet = false;
  bool _offerSent = false;

  String _statusText = 'Connecting...';
  bool _connected = false;
  bool _micMuted = false;
  bool _speakerOn = true;
  bool _cameraOff = false;
  bool _closing = false;

  Timer? _durationTimer;
  Timer? _ringTimeout;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    CallSessionTracker.active = true;
    _speakerOn = widget.isVideo;
    _statusText = widget.isIncoming ? 'Connecting...' : 'Calling...';
    _wsSub = RealtimeService.instance.events.listen(_onWsEvent);
    if (!widget.isVideo && !_speakerOn) {
      DeviceSecurityService.instance.setCallProximityEnabled(true);
    }
    _start();
  }

  @override
  void dispose() {
    CallSessionTracker.active = false;
    CallAudioService.instance.stop();
    DeviceSecurityService.instance.setCallProximityEnabled(false);
    _durationTimer?.cancel();
    _ringTimeout?.cancel();
    _wsSub?.cancel();
    _cleanupMedia();
    super.dispose();
  }

  Future<void> _cleanupMedia() async {
    try {
      for (final track in _localStream?.getTracks() ?? const <MediaStreamTrack>[]) {
        await track.stop();
      }
      await _localStream?.dispose();
    } catch (_) {}
    try {
      await _pc?.close();
      await _pc?.dispose();
    } catch (_) {}
    try {
      await _localRenderer.dispose();
      await _remoteRenderer.dispose();
    } catch (_) {}
  }

  Future<void> _start() async {
    final wsOk = await RealtimeService.instance.ensureConnected();
    if (!wsOk) {
      _finishWithStatus('Real-time connection unavailable');
      return;
    }

    await _localRenderer.initialize();
    await _remoteRenderer.initialize();

    late final Future<List<Map<String, dynamic>>> iceFuture;
    iceFuture = ApiService().getIceServers();
    unawaited(RealtimeService.instance.ensureConnected());

    try {
      try {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': {
            'echoCancellation': true,
            'noiseSuppression': true,
            'autoGainControl': true,
          },
          'video': widget.isVideo
              ? {
                  'facingMode': 'user',
                  'width': {'ideal': 640, 'max': 640},
                  'height': {'ideal': 480, 'max': 480},
                  'frameRate': {'ideal': 20, 'max': 24},
                }
              : false,
        });
      } catch (_) {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': widget.isVideo ? {'facingMode': 'user'} : false,
        });
      }
      _localRenderer.srcObject = _localStream;
      if (!kIsWeb) {
        await Helper.setSpeakerphoneOn(_speakerOn);
      }
    } catch (e) {
      if (!mounted) return;
      _finishWithStatus('Microphone/camera permission required');
      return;
    }

    await _createPeerConnection(await iceFuture);

    if (widget.isIncoming) {
      final session = await ApiService().getCallSession(widget.callId);
      final status = session?['status']?.toString() ?? 'ringing';
      if (session != null && status != 'ringing' && status != 'accepted') {
        _finishWithStatus('This call has already ended');
        return;
      }
      await RealtimeService.instance.ensureConnected();
      try {
        await ApiService().respondToCallSession(
          callId: widget.callId,
          action: 'accept',
        );
      } catch (_) {
        RealtimeService.instance.sendRaw({
          'type': 'call_accept',
          'to': widget.otherUserId,
          'call_id': widget.callId,
        });
      }
    } else {
      CallAudioService.instance.startOutgoingRingback();
      try {
        await ApiService().startCallSession(
          recipientId: widget.otherUserId,
          callType: widget.isVideo ? 'video' : 'voice',
          callId: widget.callId,
        );
      } catch (e) {
        final msg = e.toString().replaceFirst('Exception: ', '').trim();
        if (msg.contains('turned off') ||
            msg.contains('offline') ||
            msg.contains('reached')) {
          _finishWithStatus(msg);
          return;
        }
        RealtimeService.instance.sendRaw({
          'type': 'call_invite',
          'to': widget.otherUserId,
          'call_id': widget.callId,
          'call_type': widget.isVideo ? 'video' : 'voice',
        });
      }
      _ringTimeout = Timer(const Duration(seconds: 40), () {
        if (!_connected && mounted) {
          _hangup(status: 'No answer');
        }
      });
    }
  }

  Future<void> _createPeerConnection([
    List<Map<String, dynamic>>? preloadedIce,
  ]) async {
    final iceServers = preloadedIce ?? await ApiService().getIceServers();
    final config = {
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
      'bundlePolicy': 'max-bundle',
      'rtcpMuxPolicy': 'require',
      'iceCandidatePoolSize': 6,
    };
    final pc = await createPeerConnection(config);
    _pc = pc;

    for (final track in _localStream?.getTracks() ?? const <MediaStreamTrack>[]) {
      await pc.addTrack(track, _localStream!);
    }

    pc.onIceCandidate = (candidate) {
      final rawCand = candidate.candidate;
      if (rawCand == null || rawCand.trim().isEmpty) return;
      RealtimeService.instance.sendRaw({
        'type': 'call_ice',
        'to': widget.otherUserId,
        'call_id': widget.callId,
        'candidate': {
          'candidate': rawCand,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        },
      });
    };

    pc.onTrack = (event) async {
      if (!mounted) return;
      if (event.streams.isNotEmpty) {
        setState(() {
          _remoteRenderer.srcObject = event.streams.first;
        });
      } else {
        final fallbackStream =
            _remoteRenderer.srcObject ?? await createLocalMediaStream('remote');
        await fallbackStream.addTrack(event.track);
        if (mounted) {
          setState(() {
            _remoteRenderer.srcObject = fallbackStream;
          });
        }
      }
    };

    pc.onIceConnectionState = (state) {
      debugPrint('[VynkCall] ICE state: $state');
      if (!mounted) return;
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        _markConnected();
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _finishWithStatus('Connection failed — try same Wi-Fi');
      }
    };

    pc.onConnectionState = (state) {
      debugPrint('[VynkCall] Peer state: $state');
      if (!mounted) return;
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _markConnected();
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _finishWithStatus(
          _connected
              ? 'Call ended'
              : 'Network blocked direct video — try Wi-Fi or configure TURN',
        );
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _finishWithStatus('Call ended');
      }
    };
  }

  void _markConnected() {
    if (_connected) return;
    _ringTimeout?.cancel();
    CallAudioService.instance.stop();
    _connected = true;
    if (!kIsWeb) {
      Helper.setSpeakerphoneOn(_speakerOn);
    }
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsedSeconds++);
    });
    if (mounted) {
      setState(() => _statusText = 'Connected');
    }
  }

  Future<void> _onWsEvent(Map<String, dynamic> event) async {
    if (!mounted || _closing) return;
    final cid = event['call_id']?.toString();
    if (cid != null && cid != widget.callId) return;

    final type = event['type'];
    if (type == 'call_accept') {
      if (_offerSent) return;
      _offerSent = true;
      _ringTimeout?.cancel();
      if (mounted) setState(() => _statusText = 'Connecting...');
      final pc = _pc;
      if (pc != null) {
        final offer = await pc.createOffer({
          'offerToReceiveAudio': true,
          'offerToReceiveVideo': widget.isVideo,
        });
        await pc.setLocalDescription(offer);
        RealtimeService.instance.sendRaw({
          'type': 'call_offer',
          'to': widget.otherUserId,
          'call_id': widget.callId,
          'sdp': offer.sdp,
          'sdp_type': offer.type,
        });
      }
    } else if (type == 'call_offer') {
      final pc = _pc;
      final sdp = event['sdp']?.toString();
      final sdpType = event['sdp_type']?.toString() ?? 'offer';
      if (pc != null && sdp != null) {
        await pc.setRemoteDescription(RTCSessionDescription(sdp, sdpType));
        _remoteDescSet = true;
        for (final c in _pendingCandidates) {
          try {
            await pc.addCandidate(c);
          } catch (_) {}
        }
        _pendingCandidates.clear();
        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        RealtimeService.instance.sendRaw({
          'type': 'call_answer',
          'to': widget.otherUserId,
          'call_id': widget.callId,
          'sdp': answer.sdp,
          'sdp_type': answer.type,
        });
        if (mounted && !_connected) {
          setState(() => _statusText = 'Connecting audio & video...');
        }
      }
    } else if (type == 'call_answer') {
      final pc = _pc;
      final sdp = event['sdp']?.toString();
      final sdpType = event['sdp_type']?.toString() ?? 'answer';
      if (pc != null && sdp != null) {
        await pc.setRemoteDescription(RTCSessionDescription(sdp, sdpType));
        _remoteDescSet = true;
        for (final c in _pendingCandidates) {
          try {
            await pc.addCandidate(c);
          } catch (_) {}
        }
        _pendingCandidates.clear();
        if (mounted && !_connected) {
          setState(() => _statusText = 'Connecting audio & video...');
        }
      }
    } else if (type == 'call_ice') {
      final raw = event['candidate'];
      if (raw is Map<String, dynamic>) {
        final candStr = raw['candidate']?.toString() ?? '';
        if (candStr.trim().isEmpty) return;
        final candidate = RTCIceCandidate(
          candStr,
          raw['sdpMid']?.toString(),
          (raw['sdpMLineIndex'] as num?)?.toInt(),
        );
        if (_remoteDescSet && _pc != null) {
          try {
            await _pc!.addCandidate(candidate);
          } catch (_) {}
        } else {
          _pendingCandidates.add(candidate);
        }
      }
    } else if (type == 'call_decline') {
      final reason = event['reason']?.toString() == 'busy'
          ? 'Busy on another call'
          : 'Call declined';
      _finishWithStatus(reason);
    } else if (type == 'call_rejected') {
      _finishWithStatus(
        event['message']?.toString() ?? 'Call unavailable',
      );
    } else if (type == 'call_end') {
      _finishWithStatus('Call ended');
    }
  }

  void _hangup({String status = 'Call ended'}) {
    unawaited(
      ApiService().respondToCallSession(
        callId: widget.callId,
        action: _connected ? 'end' : (widget.isIncoming ? 'decline' : 'cancel'),
      ),
    );
    RealtimeService.instance.sendRaw({
      'type': 'call_end',
      'to': widget.otherUserId,
      'call_id': widget.callId,
    });
    if (!widget.isIncoming) {
      final kindLabel = widget.isVideo ? 'Video call' : 'Voice call';
      final summary = _elapsedSeconds > 0
          ? '$kindLabel · ${_formatDuration(_elapsedSeconds)}'
          : 'Missed $kindLabel';
      ApiService()
          .sendMessage(
            receiverId: widget.otherUserId,
            content: summary,
            meta: {
              'type': 'call_log',
              'call_type': widget.isVideo ? 'video' : 'voice',
              'duration_s': _elapsedSeconds,
              'missed': _elapsedSeconds == 0,
            },
          )
          .then<void>((_) {}, onError: (_) {});
    }
    _finishWithStatus(status, delayMs: 250);
  }

  void _finishWithStatus(String text, {int delayMs = 1400}) {
    if (_closing) return;
    _closing = true;
    CallAudioService.instance.stop();
    DeviceSecurityService.instance.setCallProximityEnabled(false);
    _durationTimer?.cancel();
    _ringTimeout?.cancel();
    if (mounted) {
      setState(() {
        _connected = false;
        _statusText = text;
      });
    }
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleMute() {
    HapticFeedback.selectionClick();
    final next = !_micMuted;
    for (final track in _localStream?.getAudioTracks() ?? const <MediaStreamTrack>[]) {
      track.enabled = !next;
    }
    setState(() => _micMuted = next);
  }

  Future<void> _toggleSpeaker() async {
    HapticFeedback.selectionClick();
    final next = !_speakerOn;
    if (!kIsWeb) {
      await Helper.setSpeakerphoneOn(next);
    }
    if (!widget.isVideo) {
      await DeviceSecurityService.instance.setCallProximityEnabled(!next);
    }
    if (mounted) setState(() => _speakerOn = next);
  }

  void _toggleCamera() {
    if (!widget.isVideo) return;
    HapticFeedback.selectionClick();
    final next = !_cameraOff;
    for (final track in _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[]) {
      track.enabled = !next;
    }
    setState(() => _cameraOff = next);
  }

  Future<void> _flipCamera() async {
    if (!widget.isVideo) return;
    final tracks = _localStream?.getVideoTracks() ?? const <MediaStreamTrack>[];
    if (tracks.isNotEmpty) {
      await Helper.switchCamera(tracks.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = VynkImages.userPhoto(
      userId: widget.otherUserId,
      photoVersion: widget.otherUserPhotoVersion,
      fallbackSeed: widget.otherUserName,
    );

    return Scaffold(
      backgroundColor: VynkColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.isVideo)
            RTCVideoView(
              _remoteRenderer,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            ),
          if (!widget.isVideo || !_connected) ...[
            if (!widget.isVideo)
              Positioned(
                width: 1,
                height: 1,
                child: RTCVideoView(_remoteRenderer),
              ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF19152E), VynkColors.background],
                ),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 56,
                      backgroundColor: VynkColors.surfaceLight,
                      backgroundImage: CachedNetworkImageProvider(photoUrl),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      widget.otherUserName,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _connected
                          ? _formatDuration(_elapsedSeconds)
                          : _statusText,
                      style: GoogleFonts.outfit(
                        color: _connected
                            ? VynkColors.success
                            : VynkColors.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (widget.isVideo && !_cameraOff)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 16,
              right: 16,
              width: 108,
              height: 152,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: RTCVideoView(
                    _localRenderer,
                    mirror: true,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),
              ),
            ),
          if (widget.isVideo && _connected)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 20,
              left: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${widget.otherUserName} · ${_formatDuration(_elapsedSeconds)}',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: MediaQuery.paddingOf(context).bottom + 28,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _CallControlButton(
                  icon: _micMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  label: _micMuted ? 'Unmute' : 'Mute',
                  active: _micMuted,
                  onTap: _toggleMute,
                ),
                if (widget.isVideo) ...[
                  _CallControlButton(
                    icon: _cameraOff
                        ? Icons.videocam_off_rounded
                        : Icons.videocam_rounded,
                    label: _cameraOff ? 'Cam off' : 'Camera',
                    active: _cameraOff,
                    onTap: _toggleCamera,
                  ),
                  _CallControlButton(
                    icon: Icons.cameraswitch_rounded,
                    label: 'Flip',
                    onTap: _flipCamera,
                  ),
                ] else
                  _CallControlButton(
                    icon: _speakerOn
                        ? Icons.volume_up_rounded
                        : Icons.hearing_rounded,
                    label: 'Speaker',
                    active: _speakerOn,
                    onTap: _toggleSpeaker,
                  ),
                GestureDetector(
                  onTap: _hangup,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: VynkColors.nope,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.call_end_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!widget.isVideo)
            ValueListenableBuilder<bool>(
              valueListenable: DeviceSecurityService.instance.proximityNear,
              builder: (context, isNear, _) {
                if (!isNear) return const SizedBox.shrink();
                return Positioned.fill(
                  child: AbsorbPointer(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.94),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.hearing_rounded,
                              color: Colors.white.withValues(alpha: 0.4),
                              size: 36,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Earpiece active · Screen dimmed',
                              style: GoogleFonts.outfit(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _CallControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CallControlButton({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: active
                  ? Colors.white.withValues(alpha: 0.28)
                  : VynkColors.surface.withValues(alpha: 0.85),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
