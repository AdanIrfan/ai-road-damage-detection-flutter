import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/report.dart';

/// Where a report is on its way from submission to a confirmed repair. The five steps are fixed;
/// the middle one is named after the actual decision (React ProgressStepper.tsx).
///
///   Submitted → Under review → Accepted | Delayed | Not accepted → Repair → Completed
class ReportStage {
  const ReportStage(this.index, this.labels, this.closed);

  /// Index of the current step (0–4); 5 when everything is done.
  final int index;
  final List<String> labels;

  /// The report ended without a repair (rejected).
  final bool closed;
}

ReportStage reportStage(ReportStatus status, bool repairActive) {
  final decision = switch (status) {
    ReportStatus.REJECTED => 'Not accepted',
    ReportStatus.DELAYED => 'Delayed',
    ReportStatus.ACCEPTED || ReportStatus.COMPLETED => 'Accepted',
    _ => 'Decision',
  };
  final labels = ['Submitted', 'Under review', decision, 'Repair', 'Completed'];
  return switch (status) {
    ReportStatus.SUBMITTED => ReportStage(0, labels, false),
    ReportStatus.UNDER_REVIEW => ReportStage(1, labels, false),
    ReportStatus.DELAYED => ReportStage(2, labels, false),
    ReportStatus.REJECTED => ReportStage(2, labels, true),
    ReportStatus.ACCEPTED => ReportStage(repairActive ? 3 : 2, labels, false),
    ReportStatus.COMPLETED => ReportStage(5, labels, false),
  };
}

Color _segment(BuildContext context, ReportStage stage, int step) {
  final c = context.civic;
  if (step < stage.index) return c.inverse;
  if (step == stage.index) return stage.closed ? Palette.ink400 : c.accent;
  return c.border;
}

/// Five thin segments for cards and list rows. The caller prints the stage in words next to it.
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.status, required this.repairActive});

  final ReportStatus status;
  final bool repairActive;

  @override
  Widget build(BuildContext context) {
    final stage = reportStage(status, repairActive);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(color: _segment(context, stage, i), borderRadius: BorderRadius.circular(Radii.pill)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Full stepper for detail pages: a row on wide screens, a vertical list on phones.
class ProgressStepper extends StatelessWidget {
  const ProgressStepper({super.key, required this.status, required this.repairActive, this.notes = const {}});

  final ReportStatus status;
  final bool repairActive;
  final Map<int, String> notes;

  @override
  Widget build(BuildContext context) {
    final stage = reportStage(status, repairActive);
    final c = context.civic;
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 560;
        final steps = <Widget>[];
        for (var step = 0; step < 5; step++) {
          final done = step < stage.index;
          final current = step == stage.index;
          final tone = done ? c.text : (current ? (stage.closed ? c.textSecondary : c.accentText) : c.textMuted);
          final label = Text(
            stage.labels[step],
            style: TextStyle(fontSize: 13, fontWeight: done || current ? FontWeight.w700 : FontWeight.w500, color: tone),
          );
          final note = notes[step] == null ? null : Text(notes[step]!, style: TextStyle(fontSize: 12, color: c.textMuted));
          final semantics =
              '${stage.labels[step]}${done
                  ? ', done'
                  : current
                  ? ', current step'
                  : ''}${notes[step] != null ? '. ${notes[step]}' : ''}';
          if (horizontal) {
            steps.add(
              Expanded(
                child: Semantics(
                  label: semantics,
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 4,
                        decoration: BoxDecoration(color: _segment(context, stage, step), borderRadius: BorderRadius.circular(Radii.pill)),
                      ),
                      const SizedBox(height: 6),
                      label,
                      ?note,
                    ],
                  ),
                ),
              ),
            );
            if (step < 4) steps.add(const SizedBox(width: 6));
          } else {
            steps.add(
              Semantics(
                label: semantics,
                excludeSemantics: true,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 16,
                        child: Column(
                          children: [
                            const SizedBox(height: 2),
                            _Dot(done: done, current: current, closed: stage.closed),
                            if (step < 4)
                              Expanded(
                                child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: done ? c.inverse : c.border),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [label, ?note]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
        }
        return horizontal
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: steps)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: steps);
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.done, required this.current, required this.closed});

  final bool done;
  final bool current;
  final bool closed;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    if (done) {
      return Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(color: c.inverse, shape: BoxShape.circle),
        child: Icon(LucideIcons.check, size: 11, color: c.onInverse),
      );
    }
    if (current) {
      return Container(
        width: 16,
        height: 16,
        decoration: closed
            ? const BoxDecoration(color: Palette.ink400, shape: BoxShape.circle)
            : BoxDecoration(
                color: c.surface,
                shape: BoxShape.circle,
                border: Border.all(color: c.accent, width: 4),
              ),
      );
    }
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: c.surface,
        shape: BoxShape.circle,
        border: Border.all(color: c.borderStrong, width: 2),
      ),
    );
  }
}
