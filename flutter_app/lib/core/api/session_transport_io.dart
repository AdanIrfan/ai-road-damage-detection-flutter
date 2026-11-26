import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'refresh_lock.dart';
import 'session_transport.dart';

SessionTransport createSessionTransport() => _NativeSessionTransport();

/// Android/iOS: the backend's cookies (access, refresh, CSRF) are kept in a cookie jar, exactly as
/// a browser would keep them: per domain and path, with their expiry, and `Secure` cookies only
/// over HTTPS. The jar is persisted in the platform's secure storage (iOS Keychain, Android
/// Keystore-backed encryption), never in plain files or shared preferences.
class _NativeSessionTransport implements SessionTransport {
  late final PersistCookieJar _jar = PersistCookieJar(storage: SecureCookieStorage());

  @override
  final RefreshLock refreshLock = LocalRefreshLock();

  @override
  Future<void> configure(Dio dio) async {
    dio.interceptors.add(CookieManager(_jar));
  }

  @override
  Future<void> clear() => _jar.deleteAll();

  @override
  Future<String?> cookieHeaderFor(Uri uri) async {
    // The handshake goes to the API origin over http(s); cookies are matched like a request there.
    final httpUri = uri.replace(scheme: uri.scheme == 'wss' ? 'https' : 'http');
    final cookies = await _jar.loadForRequest(httpUri);
    if (cookies.isEmpty) return null;
    return cookies.map((c) => '${c.name}=${c.value}').join('; ');
  }

  @override
  bool get isBrowser => false;
}

/// cookie_jar storage backed by flutter_secure_storage.
class SecureCookieStorage implements Storage {
  SecureCookieStorage([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _prefix = 'road_watch_cookies.';

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}

  @override
  Future<String?> read(String key) => _storage.read(key: '$_prefix$key');

  @override
  Future<void> write(String key, String value) => _storage.write(key: '$_prefix$key', value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: '$_prefix$key');

  @override
  Future<void> deleteAll(List<String> keys) async {
    for (final key in keys) {
      await _storage.delete(key: '$_prefix$key');
    }
  }
}
