import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/admin.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/ui.dart';

/// Pick an engineer for an accepted report. Suggestions follow the agreed formula (active
/// engineers, fewest open jobs first); the admin makes the final choice.
Future<AdminActionResult?> showAssignEngineerDialog(BuildContext context, {required String reportId, required bool isReassignment}) =>
    showAdaptiveSheet<AdminActionResult>(
      context,
      builder: (context) => _AssignEngineerDialog(reportId: reportId, isReassignment: isReassignment),
    );

class _AssignEngineerDialog extends ConsumerStatefulWidget {
  const _AssignEngineerDialog({required this.reportId, required this.isReassignment});

  final String reportId;
  final bool isReassignment;

  @override
  ConsumerState<_AssignEngineerDialog> createState() => _AssignEngineerDialogState();
}

class _AssignEngineerDialogState extends ConsumerState<_AssignEngineerDialog> {
  List<EngineerSuggestion>? _engineers;
  String? _selected;
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref
        .read(adminApiProvider)
        .suggestions(widget.reportId)
        .then(
          (list) {
            if (!mounted) return;
            setState(() {
              _engineers = list;
              _selected = list.where((e) => !e.isCurrent).firstOrNull?.id;
            });
          },
          onError: (Object e) {
            if (mounted) setState(() => _error = errorMessage(e));
          },
        );
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final selected = _selected;
    if (selected == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(adminApiProvider).assign(widget.reportId, selected, _reason.text.trim());
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = errorMessage(error);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final engineers = _engineers;
    return PopScope(
      canPop: !_busy,
      child: SheetBody(
        title: widget.isReassignment ? 'Reassign report' : 'Assign engineer',
        child: Gap(
          gap: 16,
          children: [
            if (widget.isReassignment)
              const AppAlert(
                'Reassigning starts a new repair attempt for the new engineer. Earlier photos and notes are kept as evidence, and the new engineer must '
                'upload their own photos before completing.',
                tone: AlertTone.info,
              ),
            if (engineers == null && _error == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Spinner()),
              ),
            if (engineers != null && engineers.isEmpty) const AppAlert('No active engineer accounts. Create or activate an engineer first.'),
            if (engineers != null && engineers.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Engineers (fewest open jobs first)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<String>(
                    groupValue: _selected,
                    onChanged: (v) => setState(() => _selected = v),
                    child: Column(
                      children: [
                        for (final e in engineers)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Opacity(
                              opacity: e.isCurrent ? 0.6 : 1,
                              child: Material(
                                color: _selected == e.id ? c.accentSoft : c.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(Radii.sm),
                                  side: BorderSide(color: _selected == e.id ? c.accent : c.border),
                                ),
                                child: RadioListTile<String>(
                                  value: e.id,
                                  enabled: !e.isCurrent,
                                  dense: true,
                                  title: Text(e.fullName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${e.openJobs} open job${e.openJobs == 1 ? '' : 's'}${e.isCurrent ? ' · currently assigned' : ''}',
                                        style: TextStyle(fontSize: 13, color: c.textMuted),
                                      ),
                                      if (e.mustChangePassword)
                                        Text(
                                          'Has not replaced the temporary password yet (cannot open jobs until then).',
                                          style: TextStyle(fontSize: 12, color: c.warning),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            AppTextField(label: 'Reason', optional: true, controller: _reason, maxLength: 500),
            if (_error != null) AppAlert(_error!),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                AppButton(label: 'Cancel', variant: ButtonVariant.secondary, onPressed: _busy ? null : () => Navigator.of(context).pop()),
                AppButton(label: widget.isReassignment ? 'Reassign' : 'Assign', loading: _busy, onPressed: _selected == null ? null : _submit),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
