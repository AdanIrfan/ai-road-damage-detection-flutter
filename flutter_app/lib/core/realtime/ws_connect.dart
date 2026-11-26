import 'package:web_socket_channel/web_socket_channel.dart';

import 'ws_connect_stub.dart' if (dart.library.js_interop) 'ws_connect_web.dart' if (dart.library.io) 'ws_connect_io.dart' as platform;

/// Opens the chat WebSocket.
/// - Web: the browser's WebSocket; it sends the httpOnly session cookie and the page's Origin itself.
/// - Android/iOS: dart:io WebSocket with the session cookie from the secure cookie jar and an
///   allowed `Origin` (the backend refuses handshakes without one). The JWT in the cookie is still
///   fully verified by the backend.
WebSocketChannel connectWebSocket(Uri uri, {Map<String, String> headers = const {}}) => platform.connectWebSocket(uri, headers: headers);
