import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/admin.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/ui.dart';
import '../profile/profile_screen.dart' show accountStatusTone;
import 'admin_report_table.dart';

/// One engineer: details (editable), status, workload and their open and completed jobs.
class EngineerDetailScreen extends ConsumerStatefulWidget {
  const EngineerDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EngineerDetailScreen> createState() => _EngineerDetailScreenState();
}

class _EngineerDetailScreenState extends ConsumerState<EngineerDetailScreen> {
  EngineerAccount? _engineer;
  List<AdminReportListItem>? _open;
  List<AdminReportListItem>? _completed;
  String? _loadError;
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  bool _saving = false;
  bool _statusBusy = false;
  String? _error;
  String? _notice;
  Map<String, String> _fields = const {};

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _mobile.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = ref.read(adminApiProvider);
    unawaited(
      api
          .engineer(widget.id)
          .then(
            (e) {
              if (!mounted) return;
              setState(() => _engineer = e);
              _name.text = e.user.fullName;
              _mobile.text = e.user.mobileNumber;
            },
            onError: (Object e) {
              if (mounted) setState(() => _loadError = errorMessage(e));
            },
          ),
    );
    // Jobs come from the admin report list, filtered by this engineer.
    unawaited(
      Future.wait([
        api.list({'engineerId': widget.id, 'status': 'ACCEPTED', 'pageSize': '50'}),
        api.list({'engineerId': widget.id, 'status': 'COMPLETED', 'pageSize': '50'}),
      ]).then(
        (r) {
          if (mounted) {
            setState(() {
              _open = r[0].items;
              _completed = r[1].items;
            });
          }
        },
        onError: (Object _) {
          if (mounted) {
            setState(() {
              _open = const [];
              _completed = const [];
            });
          }
        },
      ),
    );
  }

  void _apply(User updated, String message) {
    // Updates return the account without workload figures; keep the ones already loaded.
    setState(() {
      _engineer = _engineer?.withUser(updated);
      _notice = message;
    });
    _name.text = updated.fullName;
    _mobile.text = updated.mobileNumber;
  }

  Future<void> _save() async {
    final e = _engineer;
    if (e == null) return;
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
      _fields = const {};
    });
    try {
      final updated = await ref
          .read(adminApiProvider)
          .updateEngineer(
            e.user.id,
            fullName: _name.text.trim() != e.user.fullName ? _name.text : null,
            mobileNumber: _mobile.text.trim() != e.user.mobileNumber ? _mobile.text : null,
          );
      if (mounted) _apply(updated, 'Engineer details updated.');
    } catch (error) {
      if (mounted) {
        setState(() {
          if (error is ApiError) {
            _fields = {
              for (final x in error.fieldErrors.entries)
                if (x.value.isNotEmpty) x.key: x.value.first,
            };
          }
          _error = errorMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggle() async {
    final e = _engineer;
    if (e == null) return;
    final next = e.user.status == AccountStatus.ACTIVE ? AccountStatus.DEACTIVATED : AccountStatus.ACTIVE;
    if (next == AccountStatus.DEACTIVATED &&
        !await confirmAction(
          context,
          title: 'Deactivate engineer',
          message: 'Deactivate ${e.user.fullName}? They will be logged out immediately.',
          confirmLabel: 'Deactivate',
          danger: true,
        )) {
      return;
    }
    setState(() {
      _statusBusy = true;
      _error = null;
      _notice = null;
    });
    try {
      final updated = await ref.read(adminApiProvider).setEngineerStatus(e.user.id, next);
      if (mounted) _apply(updated, 'Account ${next == AccountStatus.ACTIVE ? 'activated' : 'deactivated'}.');
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _statusBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final back = LinkText('All engineers', onTap: () => context.go('/admin/engineers'));
    if (_loadError != null) return Gap(gap: 16, crossAxisAlignment: CrossAxisAlignment.start, children: [back, AppAlert(_loadError!)]);
    final e = _engineer;
    if (e == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(child: Spinner()),
      );
    }
    final u = e.user;
    final unchanged = _name.text.trim() == u.fullName && _mobile.text.trim() == u.mobileNumber;

    Widget stat(String label, int value) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w500, color: c.textMuted),
          ),
          const SizedBox(height: 4),
          Text('$value', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        ],
      ),
    );

    Widget jobs(List<AdminReportListItem>? list, String empty) => list == null
        ? const Padding(padding: EdgeInsets.all(20), child: Spinner())
        : list.isEmpty
        ? Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Text(empty, style: TextStyle(fontSize: 14, color: c.textMuted)),
          )
        : AdminReportTable(items: list);

    return Gap(
      gap: 24,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: Alignment.centerLeft, child: back),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(header: true, child: Text(u.fullName, style: context.text.headlineSmall)),
                const SizedBox(height: 4),
                Text('Maintenance engineer · created ${formatDate(u.createdAt)}', style: TextStyle(fontSize: 14, color: c.textMuted)),
              ],
            ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppBadge(accountStatusLabel(u.status), tone: accountStatusTone(u.status)),
                if (u.status == AccountStatus.ACTIVE)
                  AppButton(label: 'Send message', variant: ButtonVariant.secondary, onPressed: () => context.go('/chat?with=${u.id}')),
                AppButton(
                  label: u.status == AccountStatus.ACTIVE ? 'Deactivate' : 'Activate',
                  variant: u.status == AccountStatus.ACTIVE ? ButtonVariant.danger : ButtonVariant.primary,
                  loading: _statusBusy,
                  onPressed: _toggle,
                ),
              ],
            ),
          ],
        ),
        if (_notice != null) AppAlert(_notice!, tone: AlertTone.success),
        if (_error != null) AppAlert(_error!),
        if (u.mustChangePassword) const AppAlert('This engineer has not replaced the temporary password yet.', tone: AlertTone.info),
        AppCard(
          title: 'Details',
          child: Gap(
            gap: 16,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final a = AppTextField(label: 'Full name', controller: _name, error: _fields['fullName']);
                  final b = AppTextField(label: 'Mobile number', controller: _mobile, keyboardType: TextInputType.phone, error: _fields['mobileNumber']);
                  return constraints.maxWidth >= 640
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: a),
                            const SizedBox(width: 16),
                            Expanded(child: b),
                          ],
                        )
                      : Gap(gap: 16, children: [a, b]);
                },
              ),
              AppButton(label: 'Save changes', loading: _saving, onPressed: unchanged ? null : _save),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(child: stat('Open jobs', e.workload.openJobs)),
            const SizedBox(width: 12),
            Expanded(child: stat('Awaiting confirmation', e.workload.awaitingConfirmation)),
            const SizedBox(width: 12),
            Expanded(child: stat('Completed', e.workload.completedJobs)),
          ],
        ),
        AppCard(title: 'Assigned jobs', description: 'Accepted reports currently assigned to this engineer.', flush: true, child: jobs(_open, 'No open jobs.')),
        AppCard(
          title: 'Completed jobs',
          description: 'Reports confirmed as completed while assigned to this engineer.',
          flush: true,
          child: jobs(_completed, 'No completed jobs yet.'),
        ),
      ],
    );
  }
}
