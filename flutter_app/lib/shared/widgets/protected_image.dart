import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/providers.dart';

/// Report and repair photos are only served to authorised users (session cookie), never from a
/// public URL, so they are downloaded with the API client and shown from memory.
///
/// A small cache keeps the most recently used photos, so a list and the detail page opened from
/// it do not download the same picture twice (React lib/protectedImage.ts).
class ProtectedImageCache {
  ProtectedImageCache(this._api);

  final ApiClient _api;
  static const maxCached = 40;
  final _cache = <String, Future<Uint8List>>{}; // insertion-ordered: oldest first

  Future<Uint8List> load(String url) {
    final cached = _cache.remove(url);
    if (cached != null) {
      _cache[url] = cached; // most recently used goes last
      return cached;
    }
    final created = _api.getBytes(url);
    _cache[url] = created;
    created.catchError((Object _) {
      _cache.remove(url);
      return Uint8List(0);
    });
    while (_cache.length > maxCached) {
      _cache.remove(_cache.keys.first);
    }
    return created;
  }

  void clear() => _cache.clear();
}

/// One cache per logged-in user: it is rebuilt (emptied) whenever the account changes, so photos
/// one account was allowed to see are never shown to the next account on the same device.
final protectedImageCacheProvider = Provider((ref) {
  ref.watch(authControllerProvider.select((s) => s is Authenticated ? s.user.id : null));
  return ProtectedImageCache(ref.watch(apiClientProvider));
});

/// Loads [url] through the API and builds the image, a spinner, or the error message.
class ProtectedImage extends ConsumerStatefulWidget {
  const ProtectedImage({super.key, required this.url, this.fit = BoxFit.contain, this.semanticLabel, this.errorBuilder, this.loading});

  final String url;
  final BoxFit fit;
  final String? semanticLabel;
  final Widget Function(BuildContext context, String message)? errorBuilder;
  final Widget? loading;

  @override
  ConsumerState<ProtectedImage> createState() => _ProtectedImageState();
}

class _ProtectedImageState extends ConsumerState<ProtectedImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(protectedImageCacheProvider).load(widget.url);
  }

  @override
  void didUpdateWidget(covariant ProtectedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _future = ref.read(protectedImageCacheProvider).load(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final message = errorMessage(snapshot.error);
          return widget.errorBuilder?.call(context, message) ?? Center(child: Text(message, textAlign: TextAlign.center));
        }
        if (!snapshot.hasData) return widget.loading ?? const SizedBox.shrink();
        return Image.memory(
          snapshot.data!,
          fit: widget.fit,
          gaplessPlayback: true,
          semanticLabel: widget.semanticLabel,
          excludeFromSemantics: widget.semanticLabel == null,
        );
      },
    );
  }
}
