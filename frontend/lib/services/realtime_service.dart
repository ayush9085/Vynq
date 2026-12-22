import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'api_service.dart';

/// Persistent WebSocket connection with automatic reconnect + keepalive pings
/// for real-time chat messages, typing indicators, read receipts, and alerts.
class RealtimeService {
  RealtimeService._() {
    ApiService.addLogoutListener(disconnect);
  }
  static final RealtimeService instance = RealtimeService._();

  final ApiService _api = ApiService();
  final StreamController<Map<String, dynamic>> _eventsController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  bool _shouldRun = false;
  int _retryAttempt = 0;

  bool get isConnected => _channel != null;

  bool _foreground = true;
  String? _activeChatUserId;

  Future<void> connect() async {
    _shouldRun = true;
    if (_channel != null) return;
    await _openSocket();
  }

  void setPresenceState({
    bool? foreground,
    String? activeChatUserId,
    bool clearActiveChat = false,
  }) {
    if (foreground != null) _foreground = foreground;
    if (clearActiveChat) {
      _activeChatUserId = null;
    } else if (activeChatUserId != null) {
      _activeChatUserId = activeChatUserId;
    }
    sendRaw({
      'type': 'presence_state',
      'foreground': _foreground,
      'active_chat_user_id': _foreground ? _activeChatUserId : null,
    });
  }

  Future<bool> ensureConnected() async {
    _shouldRun = true;
    if (_channel != null) return true;
    await _openSocket();
    return _channel != null;
  }

  /// Close the socket while the mobile app is backgrounded so the server
  /// routes messages and incoming calls via high-priority FCM wakeups.
  void pauseForBackground() {
    _foreground = false;
    _shouldRun = false;
    _retryAttempt = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  Future<void> resumeFromBackground({String? activeChatUserId}) async {
    _foreground = true;
    if (activeChatUserId != null) {
      _activeChatUserId = activeChatUserId;
    }
    _shouldRun = true;
    if (_channel != null) {
      setPresenceState(foreground: true, activeChatUserId: _activeChatUserId);
      return;
    }
    await _openSocket();
  }

  void disconnect() {
    _shouldRun = false;
    _retryAttempt = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  Future<void> _openSocket() async {
    if (!_shouldRun) return;
    try {
      final token = await _api.token();
      if (token == null || token.isEmpty || !_shouldRun) return;

      final httpUri = Uri.parse(ApiService.baseUrl);
      final wsScheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = httpUri.replace(
        scheme: wsScheme,
        path: '/ws',
        queryParameters: {'token': token},
      );

      final channel = WebSocketChannel.connect(wsUri);
      await channel.ready;
      if (!_shouldRun) {
        await channel.sink.close();
        return;
      }

      _channel = channel;
      _retryAttempt = 0;
      _startPing();
      sendRaw({
        'type': 'presence_state',
        'foreground': _foreground,
        'active_chat_user_id': _foreground ? _activeChatUserId : null,
      });

      _sub = channel.stream.listen(
        (raw) {
          if (raw is! String) return;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              _eventsController.add(decoded);
            }
          } catch (_) {}
        },
        onError: (_) => _handleDisconnect(),
        onDone: _handleDisconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _handleDisconnect();
    }
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      sendRaw({'type': 'ping'});
    });
  }

  void _handleDisconnect() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _sub?.cancel();
    _sub = null;
    _channel = null;

    if (!_shouldRun) return;
    _retryAttempt = (_retryAttempt + 1).clamp(1, 5);
    final delaySecs = switch (_retryAttempt) {
      1 => 2,
      2 => 4,
      3 => 8,
      _ => 15,
    };
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySecs), _openSocket);
  }

  void sendRaw(Map<String, dynamic> payload) {
    final ch = _channel;
    if (ch == null) return;
    try {
      ch.sink.add(jsonEncode(payload));
    } catch (_) {}
  }

  void sendTyping(String toUserId, bool isTyping) {
    sendRaw({
      'type': 'typing',
      'to': toUserId,
      'is_typing': isTyping,
    });
  }

  void sendReadReceipt(String toUserId) {
    sendRaw({
      'type': 'read',
      'to': toUserId,
    });
  }
}
