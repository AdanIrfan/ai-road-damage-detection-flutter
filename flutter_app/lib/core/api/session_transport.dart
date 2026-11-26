import 'package:dio/dio.dart';

import 'refresh_lock.dart';
import 'session_transport_stub.dart'
    if (dart.library.js_interop) 'session_transport_web.dart'
    if (dart.library.io) 'session_transport_io.dart' as platform;

/// How the session cookies travel on this platform.
///
/// - Web: the browser stores the httpOnly cookies; requests are sent with credentials.
/// - Android/iOS: a cookie jar whose storage is the Keychain (iOS) / Keystore-backed encrypted
///   preferences (Android). Same cookies, same paths, same expiry, same rotation as in a browser.
abstract class SessionTransport {
  /// Configures [dio] (adapter or interceptors) for this platform.
  Future<void> configure(Dio dio);

  /// Removes stored session cookies (after logout or when the session ended). Web: no-op, the
  /// server clears its httpOnly cookies on logout.
  Future<void> clear();

  /// The `Cookie` header for the chat WebSocket handshake. Web: null (the browser adds cookies).
  Future<String?> cookieHeaderFor(Uri uri);

  RefreshLock get refreshLock;

  /// True when the platform's WebSocket client cannot set headers (the browser).
  bool get isBrowser;
}

SessionTransport createSessionTransport() => platform.createSessionTransport();
