import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'config/app_config.dart';
import 'core/api/api_client.dart';
import 'core/api/session_transport.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web: real paths (/admin/reports?status=…) like the React app, not #/ fragments. No-op elsewhere.
  usePathUrlStrategy();
  if (!kDebugMode) ErrorWidget.builder = buildErrorWidget;

  // Platform-specific session handling (browser cookies on the web, a Keychain/Keystore-backed
  // cookie jar on phones), configured before the first request.
  final transport = createSessionTransport();
  final dio = Dio(BaseOptions(baseUrl: AppConfig.apiBaseUrl));
  await transport.configure(dio);
  final api = ApiClient(dio, transport.refreshLock);

  runApp(
    ProviderScope(
      overrides: [sessionTransportProvider.overrideWithValue(transport), apiClientProvider.overrideWithValue(api)],
      // The API client already retries once after refreshing the session; Riverpod's automatic
      // retry would repeat failed requests (and their side effects) a second time.
      retry: (retryCount, error) => null,
      child: const RoadWatchApp(),
    ),
  );
}
