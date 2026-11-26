import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api/admin_api.dart';
import '../data/api/auth_api.dart';
import '../data/api/chat_api.dart';
import '../data/api/engineer_api.dart';
import '../data/api/notifications_api.dart';
import '../data/api/reports_api.dart';
import 'api/api_client.dart';
import 'api/session_transport.dart';

/// Dependency wiring. The ApiClient and SessionTransport are created in main() (they configure
/// platform cookies before the first request) and injected with `overrideWithValue`; tests inject
/// fakes the same way.
final sessionTransportProvider = Provider<SessionTransport>((ref) => throw UnimplementedError('Injected in main()'));

final apiClientProvider = Provider<ApiClient>((ref) => throw UnimplementedError('Injected in main()'));

final authApiProvider = Provider((ref) => AuthApi(ref.watch(apiClientProvider)));
final reportsApiProvider = Provider((ref) => ReportsApi(ref.watch(apiClientProvider)));
final adminApiProvider = Provider((ref) => AdminApi(ref.watch(apiClientProvider)));
final engineerApiProvider = Provider((ref) => EngineerApi(ref.watch(apiClientProvider)));
final chatApiProvider = Provider((ref) => ChatApi(ref.watch(apiClientProvider)));
final notificationsApiProvider = Provider((ref) => NotificationsApi(ref.watch(apiClientProvider)));
