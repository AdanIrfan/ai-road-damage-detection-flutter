import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:road_watch/core/api/api_error.dart';
import 'package:road_watch/core/realtime/chat_socket.dart';
import 'package:road_watch/data/models/chat.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// An in-memory WebSocket: the test plays the server.
class FakeSocket extends StreamChannelMixin<dynamic> implements WebSocketChannel {
  FakeSocket({this.failHandshake = false});

  final bool failHandshake;
  final incoming = StreamController<dynamic>();
  final sent = <Map<String, dynamic>>[];
  // ignore: close_sinks (a fake: nothing to release)
  late final _FakeSink _sink = _FakeSink(this);
  int? _closeCode;

  @override
  Future<void> get ready => failHandshake ? Future.error(WebSocketChannelException('refused')) : Future.value();

  @override
  Stream<dynamic> get stream => incoming.stream;

  @override
  WebSocketSink get sink => _sink;

  @override
  int? get closeCode => _closeCode;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;

  void serverSends(Map<String, dynamic> frame) => incoming.add(jsonEncode(frame));

  void serverCloses(int code) {
    _closeCode = code;
    incoming.close();
  }
}

class _FakeSink implements WebSocketSink {
  _FakeSink(this.socket);
  final FakeSocket socket;

  @override
  void add(dynamic data) => socket.sent.add(Map<String, dynamic>.from(jsonDecode('$data') as Map));

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<dynamic> stream) async {}

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}

  @override
  Future<void> get done => Future.value();
}

Map<String, dynamic> messageJson(String id, String clientId) => {
  'id': id,
  'conversationId': 'c1',
  'senderId': 'me',
  'clientId': clientId,
  'body': 'hello',
  'createdAt': '2026-11-26T10:00:00.000Z',
};

void main() {
  late List<FakeSocket> sockets;
  late List<String> statuses;
  late int connectedCount;
  late List<ChatMessage> acked;
  late Object? Function() sessionCheck;

  ChatSocketClient client({List<bool> failHandshakes = const []}) {
    var i = 0;
    return ChatSocketClient(
      ChatSocketEvents(
        onStatus: (status, reason) => statuses.add(reason == null ? status.name : '${status.name}:$reason'),
        onConnected: () => connectedCount++,
        onMessage: (_) {},
        onAck: (_, message) => acked.add(message),
        onError: (_, _, _) {},
      ),
      ChatSocketDeps(
        connect: () async {
          final s = FakeSocket(failHandshake: i < failHandshakes.length && failHandshakes[i]);
          i++;
          sockets.add(s);
          return s;
        },
        checkSession: () async {
          final result = sessionCheck();
          if (result is ApiError) throw result;
        },
        random: Random(1),
      ),
    );
  }

  setUp(() {
    sockets = [];
    statuses = [];
    connectedCount = 0;
    acked = [];
    sessionCheck = () => null;
  });

  test('sends after connecting and clears the pending message on ack', () {
    fakeAsync((async) {
      final c = client()..start();
      async.flushMicrotasks();
      expect(statuses.last, 'open');
      final id = c.send('c1', 'hello');
      expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(id), isTrue, reason: 'clientId is a UUID v4');
      expect(sockets.single.sent.single, {'type': 'send', 'clientId': id, 'conversationId': 'c1', 'body': 'hello'});
      sockets.single.serverSends({'type': 'ack', 'clientId': id, 'message': messageJson('m1', id)});
      async.flushMicrotasks();
      expect(acked.single.id, 'm1');
      c.stop();
    });
  });

  test('an unacknowledged message is re-sent with the SAME clientId after a reconnect (idempotent)', () {
    fakeAsync((async) {
      final c = client()..start();
      async.flushMicrotasks();
      final id = c.send('c1', 'hello');
      sockets.first.serverCloses(1006); // connection dropped before the ack
      async.flushMicrotasks();
      expect(statuses.last, 'reconnecting');
      async.elapse(const Duration(seconds: 1));
      expect(sockets, hasLength(2));
      expect(sockets[1].sent.single['clientId'], id);
      expect(connectedCount, 2, reason: 'the screen catches up over REST after every (re)connect');
      c.stop();
    });
  });

  test('close code 4001 checks the session (which refreshes it) before reconnecting', () {
    fakeAsync((async) {
      var checks = 0;
      sessionCheck = () {
        checks++;
        return null;
      };
      final c = client()..start();
      async.flushMicrotasks();
      sockets.first.serverCloses(closeSessionExpired);
      async.flushMicrotasks();
      expect(checks, 1);
      async.elapse(const Duration(seconds: 1));
      expect(sockets, hasLength(2));
      expect(statuses.last, 'open');
      c.stop();
    });
  });

  test('a failed handshake with an ended session (401) stops for good', () {
    fakeAsync((async) {
      sessionCheck = () => ApiError(401, 'UNAUTHENTICATED', 'Please log in.');
      client(failHandshakes: [true]).start();
      async.flushMicrotasks();
      expect(statuses.last, 'stopped:Your session has ended. Please log in again.');
      async.elapse(const Duration(minutes: 2));
      expect(sockets, hasLength(1));
    });
  });

  test('while the server is unreachable it keeps retrying with backoff (never gives up)', () {
    fakeAsync((async) {
      sessionCheck = () => ApiError(0, ApiError.networkCode, 'offline');
      final c = client(failHandshakes: [true, true, true, false])..start();
      async.flushMicrotasks();
      async.elapse(const Duration(minutes: 1));
      expect(statuses, contains('reconnecting'));
      expect(statuses.where((s) => s.startsWith('stopped')), isEmpty);
      // Once the server is back and the session check passes, it connects.
      // (each remaining failed handshake costs up to two 30 s backoff waits)
      sessionCheck = () => null;
      async.elapse(const Duration(minutes: 5));
      expect(statuses.last, 'open');
      c.stop();
    });
  });

  test('close code 4003 (account may no longer chat) stops without retrying', () {
    fakeAsync((async) {
      client().start();
      async.flushMicrotasks();
      sockets.first.serverCloses(closeForbidden);
      async.flushMicrotasks();
      expect(statuses.last, 'stopped:Chat is no longer available for this account.');
      async.elapse(const Duration(minutes: 1));
      expect(sockets, hasLength(1));
    });
  });
}
