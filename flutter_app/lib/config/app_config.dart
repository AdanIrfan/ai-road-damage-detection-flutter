import 'package:flutter/foundation.dart';

/// Build-time configuration, passed with `--dart-define=NAME=value`.
///
/// Nothing secret lives here: the app only knows where the main backend is. The AI service URL,
/// its secret and the JWT keys stay on the server (CLAUDE.md §5, §11).
class AppConfig {
  const AppConfig._();

  /// Origin of the Node.js main backend, e.g. `http://localhost:3000` or `https://api.example.org`.
  ///
  /// Web: leave empty when the web build is served from the same origin as `/api` (recommended for
  /// production); then requests go to the page's own origin.
  /// Android emulator: `http://10.0.2.2:3000` reaches the host machine's port 3000.
  static const String _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// The browser origin the backend's CORS allow-list knows (CORS_ORIGIN), e.g. the web app's
  /// origin. Used ONLY by the native apps for the chat WebSocket handshake, which the backend
  /// refuses without an allowed `Origin` header (that check protects browsers from cross-site
  /// WebSocket hijacking; native apps are not browsers and still need a valid session cookie).
  static const String _webOrigin = String.fromEnvironment('WEB_ORIGIN', defaultValue: 'http://localhost:5173');

  /// Base URL for REST calls. Never ends with a slash.
  static String get apiBaseUrl {
    if (_apiBaseUrl.isNotEmpty) return _trimSlash(_apiBaseUrl);
    if (kIsWeb) return _trimSlash(Uri.base.origin);
    // Native default: the Android emulator's alias for the host machine.
    return defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:3000' : 'http://localhost:3000';
  }

  static String get webOrigin => _trimSlash(_webOrigin);

  /// ws:// or wss:// URL for a backend path, on the same origin as the REST API (so the session
  /// cookie, scoped to `/api`, is sent with the handshake).
  static Uri webSocketUri(String path) {
    final base = Uri.parse(apiBaseUrl);
    return base.replace(scheme: base.scheme == 'https' ? 'wss' : 'ws', path: path);
  }

  static String _trimSlash(String value) => value.endsWith('/') ? value.substring(0, value.length - 1) : value;
}
