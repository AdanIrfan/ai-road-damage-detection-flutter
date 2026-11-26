import 'package:web_socket_channel/web_socket_channel.dart';

/// Browsers do not allow custom headers on WebSockets; cookies and Origin are added automatically.
WebSocketChannel connectWebSocket(Uri uri, {Map<String, String> headers = const {}}) => WebSocketChannel.connect(uri);
