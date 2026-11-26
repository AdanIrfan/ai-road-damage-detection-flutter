import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/ui.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '404',
                style: monoStyle(context, size: 14, color: c.accentText, weight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text('Page not found', style: context.text.headlineSmall),
              const SizedBox(height: 8),
              Text('The page you are looking for does not exist.', style: context.text.bodyMedium?.copyWith(color: c.textMuted)),
              const SizedBox(height: 8),
              LinkText('Go to the home page', onTap: () => context.go('/')),
            ],
          ),
        ),
      ),
    );
  }
}
