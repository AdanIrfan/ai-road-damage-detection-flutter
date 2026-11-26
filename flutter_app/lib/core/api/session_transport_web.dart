import 'dart:js_interop';

import 'package:dio/browser.dart';
import 'package:dio/dio.dart';
import 'package:web/web.dart' as web;

import 'refresh_lock.dart';
import 'session_transport.dart';

SessionTransport createSessionTransport() => _WebSessionTransport();

class _WebSessionTransport implements SessionTransport {
  @override
  final RefreshLock refreshLock = _WebLocksRefreshLock();

  @override
  Future<void> configure(Dio dio) async {
    // Sends and accepts the backend's httpOnly cookies on cross-origin requests too (development:
    // Flutter's web server on another port of localhost). JavaScript never sees the cookies.
    dio.httpClientAdapter = BrowserHttpClientAdapter(withCredentials: true);
  }

  @override
  Future<void> clear() async {}

  @override
  Future<String?> cookieHeaderFor(Uri uri) async => null;

  @override
  bool get isBrowser => true;
}

/// Name shared with the React app, so both never refresh at the same moment in one browser.
const _lockName = 'road-damage-session-refresh';

class _WebLocksRefreshLock implements RefreshLock {
  @override
  Future<bool> run(Future<bool> Function(bool waitedForAnother) task) async {
    final locks = web.window.navigator.locks;
    // 1. Try to take the lock immediately.
    var ranImmediately = false;
    bool? immediate;
    final first = locks.request(
      _lockName,
      web.LockOptions(ifAvailable: true),
      ((web.Lock? lock) {
        if (lock == null) return null;
        ranImmediately = true;
        return task(false).then((value) {
          immediate = value;
          return value.toJS;
        }).toJS;
      }).toJS,
    );
    await first.toDart;
    if (ranImmediately) return immediate ?? false;

    // 2. Another tab is refreshing right now: wait for it, then re-check before refreshing.
    bool? waited;
    final second = locks.request(
      _lockName,
      ((web.Lock? lock) {
        return task(true).then((value) {
          waited = value;
          return value.toJS;
        }).toJS;
      }).toJS,
    );
    await second.toDart;
    return waited ?? false;
  }
}
