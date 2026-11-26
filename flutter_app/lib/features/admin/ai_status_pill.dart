import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/admin.dart';

/// Tells administrators whether the AI analysis service is reachable and its model is loaded.
/// The backend asks the AI service; the app never talks to it and learns no address or secret.
/// While the AI service is down, reports are still saved (marked "analysis unavailable").
class AiStatusPill extends ConsumerStatefulWidget {
  const AiStatusPill({super.key});

  @override
  ConsumerState<AiStatusPill> createState() => _AiStatusPillState();
}

class _AiStatusPillState extends ConsumerState<AiStatusPill> {
  static const _pollInterval = Duration(seconds: 60);
  AiHealth? _health;
  bool _unknown = false;
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _check();
    _timer = Timer.periodic(_pollInterval, (_) {
      if (_foreground) _check();
    });
    _lifecycle = AppLifecycleListener(
      onShow: () {
        _foreground = true;
        _check();
      },
      onHide: () => _foreground = false,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final health = await ref.read(adminApiProvider).systemStatus();
      if (mounted) {
        setState(() {
          _health = health;
          _unknown = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _unknown = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_health == null && !_unknown) return const SizedBox.shrink();
    final c = context.civic;
    final h = _health;
    final (dot, text) = _unknown || h == null
        ? (Palette.ink400, 'AI service status unknown')
        : h.status == 'online' && h.modelLoaded == true
        ? (Palette.sevLow, 'AI service online · model loaded')
        : h.status == 'online'
        ? (Palette.sevMedium, 'AI service online · model not loaded')
        : h.status == 'offline'
        ? (Palette.danger700, 'AI service offline · reports are saved without analysis')
        : (Palette.ink400, 'AI service not configured');
    return Semantics(
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
