import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../data/models/chat.dart';
import '../api/api_error.dart';

/// The chat WebSocket client (one per chat screen), a port of the React lib/chatSocket.ts.
///
/// - The session cookie goes with the handshake (browser: automatically; phones: from the secure
///   cookie jar). No token is handled here.
/// - Each message gets a random clientId. Until the server acknowledges it (after storing it), it
///   stays pending and is re-sent after a reconnect; the server never stores a clientId twice.
/// - Close code 4001 (session expired) or a failed handshake: check the session over REST (the API
///   client refreshes an expired one), then reconnect with backoff. Only a real 401/403 stops the
///   client; while the server is unreachable it keeps retrying. 4003: the account may no longer chat.
/// - After every (re)connect `onConnected` fires so the screen can fetch missed messages over REST.
enum ConnectionStatus { connecting, open, reconnecting, stopped }

class ChatSocketEvents {
  const ChatSocketEvents({required this.onStatus, required this.onConnected, required this.onMessage, required this.onAck, required this.onError});

  final void Function(ConnectionStatus status, String? reason) onStatus;
  final void Function() onConnected;
  final void Function(ChatMessage message) onMessage;
  final void Function(String clientId, ChatMessage message) onAck;
  final void Function(String? clientId, String code, String message) onError;
}

/// How the client opens a socket and checks the session; injected so tests need no server.
class ChatSocketDeps {
  const ChatSocketDeps({required this.connect, required this.checkSession, this.random});

  /// Opens a socket to the chat endpoint (with any platform headers).
  final Future<WebSocketChannel> Function() connect;

  /// GET /auth/me through the API client. Throws ApiError on failure.
  final Future<void> Function() checkSession;
  final Random? random;
}

class _Pending {
  const _Pending(this.clientId, this.conversationId, this.body);
  final String clientId;
  final String conversationId;
  final String body;
}

const chatWsPath = '/api/v1/chat/ws';
const closeSessionExpired = 4001;
const closeForbidden = 4003;
const _maxBackoff = Duration(seconds: 30);

class ChatSocketClient {
  ChatSocketClient(this._events, this._deps) : _random = _deps.random ?? Random.secure();

  final ChatSocketEvents _events;
  final ChatSocketDeps _deps;
  final Random _random;

  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _sub;
  final _pending = <String, _Pending>{};
  int _attempts = 0;
  Timer? _timer;
  bool _stopped = false;
  bool _open = false;

  void start() {
    _stopped = false;
    _connect();
  }

  /// Permanently closes the connection (screen closed, logout).
  void stop() {
    _stopped = true;
    _timer?.cancel();
    _sub?.cancel();
    _socket?.sink.close(1000, 'Leaving chat');
    _socket = null;
  }

  /// Queues a message; it is sent now if connected, otherwise after the next reconnect.
  String send(String conversationId, String body) {
    final clientId = _uuidV4();
    final item = _Pending(clientId, conversationId, body);
    _pending[clientId] = item;
    _transmit(item);
    return clientId;
  }

  /// Sends a failed message again with the SAME clientId (never stored twice).
  void retry(String clientId, String conversationId, String body) {
    final item = _Pending(clientId, conversationId, body);
    _pending[clientId] = item;
    _transmit(item);
  }

  void _transmit(_Pending item) {
    if (_open && _socket != null) {
      _socket!.sink.add(jsonEncode({'type': 'send', 'clientId': item.clientId, 'conversationId': item.conversationId, 'body': item.body}));
    }
  }

  Future<void> _connect() async {
    if (_stopped) return;
    _events.onStatus(_attempts == 0 ? ConnectionStatus.connecting : ConnectionStatus.reconnecting, null);
    WebSocketChannel socket;
    try {
      socket = await _deps.connect();
      await socket.ready;
    } catch (_) {
      // Handshake refused (401/403 as HTTP) or server unreachable: check the session first.
      if (!_stopped) unawaited(_reconnect(checkSessionFirst: true));
      return;
    }
    if (_stopped) {
      unawaited(socket.sink.close(1000));
      return;
    }
    _socket = socket;
    _open = true;
    _attempts = 0;
    _events.onStatus(ConnectionStatus.open, null);
    _events.onConnected();
    // Anything not acknowledged before the connection dropped is sent again (idempotent).
    for (final item in _pending.values.toList()) {
      _transmit(item);
    }
    _sub = socket.stream.listen(_onFrame, onDone: () => _onClosed(socket), onError: (Object _) => _onClosed(socket), cancelOnError: true);
  }

  void _onFrame(dynamic data) {
    Map<String, dynamic> frame;
    try {
      frame = Map<String, dynamic>.from(jsonDecode('$data') as Map);
    } catch (_) {
      return;
    }
    final type = frame['type'];
    final clientId = frame['clientId'];
    if (type == 'ack' && clientId is String) {
      _pending.remove(clientId);
      try {
        _events.onAck(clientId, ChatMessage.fromJson(frame['message']));
      } catch (_) {}
    } else if (type == 'message') {
      try {
        _events.onMessage(ChatMessage.fromJson(frame['message']));
      } catch (_) {}
    } else if (type == 'error') {
      // A rejected message is not retried automatically; the user can retry it.
      if (clientId is String) _pending.remove(clientId);
      _events.onError(clientId is String ? clientId : null, '${frame['code'] ?? 'ERROR'}', '${frame['message'] ?? 'Message not sent.'}');
    }
  }

  void _onClosed(WebSocketChannel socket) {
    if (!identical(_socket, socket) || _stopped) return;
    _socket = null;
    _open = false;
    final code = socket.closeCode;
    if (code == closeForbidden) {
      _stopped = true;
      _events.onStatus(ConnectionStatus.stopped, 'Chat is no longer available for this account.');
      return;
    }
    unawaited(_reconnect(checkSessionFirst: code == closeSessionExpired));
  }

  Duration _backoff() {
    final ms = 500 * pow(2, min(_attempts - 1, 6)).toInt();
    return Duration(milliseconds: min(ms, _maxBackoff.inMilliseconds));
  }

  Future<void> _reconnect({required bool checkSessionFirst}) async {
    _attempts += 1;
    _events.onStatus(ConnectionStatus.reconnecting, null);
    final delay = _backoff();
    // Ask the API who we are: it renews an expired session on the way. A network error or 5xx
    // only means the server is not reachable yet, so keep retrying; only 401/403 ends the chat.
    if (checkSessionFirst) {
      final session = await _checkSession();
      if (_stopped) return;
      if (session == 'ended') {
        _stopped = true;
        _events.onStatus(ConnectionStatus.stopped, 'Your session has ended. Please log in again.');
        return;
      }
      if (session == 'unreachable') {
        _timer = Timer(delay, () => _reconnect(checkSessionFirst: true));
        return;
      }
    }
    _timer = Timer(delay, _connect);
  }

  Future<String> _checkSession() async {
    try {
      await _deps.checkSession();
      return 'ok';
    } catch (error) {
      return error is ApiError && (error.status == 401 || error.status == 403) ? 'ended' : 'unreachable';
    }
  }

  /// RFC 4122 version 4 UUID (the backend validates clientId as a UUID).
  String _uuidV4() {
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
