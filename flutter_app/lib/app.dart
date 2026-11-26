import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/format/labels.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/toast.dart';

/// The application: Civic Ink light and dark themes (following the device setting) and the router.
class RoadWatchApp extends ConsumerWidget {
  const RoadWatchApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: productName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(appRouterProvider),
      scaffoldMessengerKey: Toast.messengerKey,
    );
  }
}

/// Shown instead of a widget that failed to build, so one broken part never blanks the whole
/// screen (the React app's ErrorBoundary). Plain widgets only, so it cannot fail the same way.
Widget buildErrorWidget(FlutterErrorDetails details) {
  return const Material(
    color: Color(0xFFF6F7F9),
    child: Center(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Something went wrong',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF0E1A2B)),
            ),
            SizedBox(height: 8),
            Text(
              'This part of the screen could not be shown. Your data is safe. Go back or reload to continue.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Color(0xFF5B6675)),
            ),
          ],
        ),
      ),
    ),
  );
}
