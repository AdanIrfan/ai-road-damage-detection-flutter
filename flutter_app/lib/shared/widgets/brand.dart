import 'package:material_ui/material_ui.dart';

import '../../core/format/labels.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';

/// Two road-marking dashes on an ink tile. "RoadWatch" is a temporary product name; the official
/// project title is unchanged (CLAUDE.md §15).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    final unit = size / 32;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Palette.ink800, borderRadius: BorderRadius.circular(8 * unit)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 4 * unit,
              height: 7 * unit,
              decoration: BoxDecoration(color: Palette.road400, borderRadius: BorderRadius.circular(unit)),
            ),
            SizedBox(height: 4 * unit),
            Container(
              width: 4 * unit,
              height: 7 * unit,
              decoration: BoxDecoration(color: Palette.road400, borderRadius: BorderRadius.circular(unit)),
            ),
          ],
        ),
      ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.onDark = false, this.showTagline = true});

  final bool onDark;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    return Semantics(
      label: productName,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BrandMark(),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                productName,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: onDark ? Palette.white : c.text, height: 1.2),
              ),
              if (showTagline) Text(productTagline, style: TextStyle(fontSize: 11, color: onDark ? Palette.inkOnDark : c.textMuted, height: 1.2)),
            ],
          ),
        ],
      ),
    );
  }
}
