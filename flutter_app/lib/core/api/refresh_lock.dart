/// Serialises session refreshes.
///
/// Web: every tab shares the same cookies, so two tabs refreshing at once would present the same
/// single-use refresh token and the server would end the session everywhere. The web
/// implementation uses the browser's Web Locks API (lock `road-damage-session-refresh`, the same
/// name the React app used), and a tab that had to wait re-checks the session first.
/// Native: one app instance owns its cookie jar, so the single-flight future in ApiClient is enough.
abstract class RefreshLock {
  /// Runs [task]; `waitedForAnother` is true when another holder (tab) refreshed just before.
  Future<bool> run(Future<bool> Function(bool waitedForAnother) task);
}

/// No cross-process coordination (native apps, tests).
class LocalRefreshLock implements RefreshLock {
  @override
  Future<bool> run(Future<bool> Function(bool waitedForAnother) task) => task(false);
}
