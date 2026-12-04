import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/user.dart';
import '../api/api_error.dart';
import '../providers.dart';

/// Who is logged in. The session itself lives in httpOnly cookies; on start the app asks the
/// backend (GET /auth/me, which refreshes an expired session on the way).
sealed class AuthState {
  const AuthState();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class Authenticated extends AuthState {
  const Authenticated(this.user);
  final User user;
}

class Anonymous extends AuthState {
  const Anonymous();
}

/// The session could not be checked because the server was unreachable (no network, or the server
/// failed). Nothing is known about the user yet, so the app must NOT treat them as logged out
/// (that would show the login form to someone whose session is still valid); it offers a retry.
class ServerUnreachable extends AuthState {
  const ServerUnreachable();
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<void>? _sessionEnded;

  @override
  AuthState build() {
    final api = ref.watch(apiClientProvider);
    _sessionEnded = api.sessionEnded.listen((_) => _becomeAnonymous());
    ref.onDispose(() => _sessionEnded?.cancel());
    unawaited(_checkSession());
    return const AuthLoading();
  }

  Future<void> _checkSession() async {
    try {
      final user = await ref.read(authApiProvider).me();
      state = Authenticated(user);
    } catch (error) {
      if (error is ApiError && (error.isNetwork || error.status >= 500)) {
        debugPrint('Could not reach the server to load the session: $error');
        state = const ServerUnreachable();
        return;
      }
      // A 401 is normal for visitors who are not logged in.
      if (!(error is ApiError && error.status == 401)) {
        debugPrint('Could not load the session: $error');
      }
      state = const Anonymous();
    }
  }

  /// Checks the session again after the server was unreachable.
  Future<void> retrySessionCheck() async {
    if (state is! ServerUnreachable) return;
    state = const AuthLoading();
    await _checkSession();
  }

  Future<User> login(String mobileNumber, String password) async {
    final user = await ref.read(authApiProvider).login(mobileNumber, password);
    state = Authenticated(user);
    return user;
  }

  Future<void> logout() async {
    try {
      await ref.read(authApiProvider).logout();
    } catch (_) {
      // The local session is ended either way.
    } finally {
      await _becomeAnonymous();
    }
  }

  /// Replace the stored user after the server returned an updated copy.
  void setUser(User user) => state = Authenticated(user);

  Future<void> _becomeAnonymous() async {
    ref.read(apiClientProvider).forgetCsrfToken();
    await ref.read(sessionTransportProvider).clear();
    state = const Anonymous();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// The logged-in user; only for widgets inside authenticated routes.
///
/// During logout the auth state becomes Anonymous a moment before the signed-in pages are removed
/// (the router redirects on the next frame). Those pages keep the last user for that moment
/// instead of failing; nothing is fetched with it because the session has already ended.
class CurrentUser extends Notifier<User> {
  @override
  User build() {
    final state = ref.watch(authControllerProvider);
    if (state is Authenticated) return state.user;
    final last = stateOrNull;
    if (last != null) return last;
    throw StateError('currentUserProvider used outside an authenticated route');
  }
}

final currentUserProvider = NotifierProvider<CurrentUser, User>(CurrentUser.new);

String homePathFor(User user) => switch (user.role) {
  UserRole.ADMIN => '/admin',
  UserRole.CITIZEN => '/reports',
  UserRole.ENGINEER => '/engineer',
};
