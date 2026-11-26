import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/ui.dart';
import '../profile/profile_screen.dart' show accountStatusTone;
import 'create_engineer_form.dart';

const _pageSize = 10;

/// Engineer accounts: create, search, filter, activate/deactivate.
class EngineersScreen extends ConsumerStatefulWidget {
  const EngineersScreen({super.key});

  @override
  ConsumerState<EngineersScreen> createState() => _EngineersScreenState();
}

class _EngineersScreenState extends ConsumerState<EngineersScreen> {
  int _page = 1;
  String _search = '';
  AccountStatus? _status;
  final _searchInput = TextEditingController();
  Paginated<EngineerAccount>? _result;
  bool _loading = true;
  String? _error;
  bool _showCreate = false;
  String? _notice;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchInput.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(adminApiProvider).engineers(page: _page, pageSize: _pageSize, search: _search, status: _status);
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(User engineer) async {
    final next = engineer.status == AccountStatus.ACTIVE ? AccountStatus.DEACTIVATED : AccountStatus.ACTIVE;
    if (next == AccountStatus.DEACTIVATED &&
        !await confirmAction(
          context,
          title: 'Deactivate engineer',
          message: 'Deactivate ${engineer.fullName}? They will be logged out immediately.',
          confirmLabel: 'Deactivate',
          danger: true,
        )) {
      return;
    }
    setState(() {
      _busyId = engineer.id;
      _notice = null;
      _error = null;
    });
    try {
      final updated = await ref.read(adminApiProvider).setEngineerStatus(engineer.id, next);
      if (mounted) setState(() => _notice = '${updated.fullName} is now ${accountStatusLabel(updated.status).toLowerCase()}.');
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final result = _result;
    return Gap(
      gap: 24,
      children: [
        PageHeader(
          title: 'Maintenance engineers',
          description: 'Create engineer accounts and manage their access.',
          actions: [if (!_showCreate) AppButton(label: 'Add engineer', icon: LucideIcons.userPlus, onPressed: () => setState(() => _showCreate = true))],
        ),
        if (_showCreate)
          AppCard(
            title: 'New engineer',
            description: 'The engineer logs in with this mobile number and the temporary password.',
            child: CreateEngineerForm(
              onCancel: () => setState(() => _showCreate = false),
              onCreated: (engineer) {
                setState(() {
                  _showCreate = false;
                  _notice = 'Engineer account created for ${engineer.fullName}. Share the temporary password with them privately.';
                  _page = 1;
                });
                _load();
              },
            ),
          ),
        if (_notice != null) AppAlert(_notice!, tone: AlertTone.success),
        if (_error != null) AppAlert(_error!),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchInput,
                            textInputAction: TextInputAction.search,
                            decoration: const InputDecoration(hintText: 'Search by name or mobile number', constraints: BoxConstraints(minHeight: 40)),
                            onSubmitted: (_) {
                              _search = _searchInput.text.trim();
                              _page = 1;
                              _load();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          label: 'Search',
                          variant: ButtonVariant.secondary,
                          onPressed: () {
                            _search = _searchInput.text.trim();
                            _page = 1;
                            _load();
                          },
                        ),
                      ],
                    ),
                  ),
                  AppSelect<AccountStatus?>(
                    semanticLabel: 'Filter by status',
                    value: _status,
                    options: const [(null, 'All statuses'), (AccountStatus.ACTIVE, 'Active'), (AccountStatus.DEACTIVATED, 'Deactivated')],
                    onChanged: (v) {
                      _status = v;
                      _page = 1;
                      _load();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_loading && result == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: Spinner()),
                )
              else if (result != null && result.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    _search.isNotEmpty ? 'No engineers match your search.' : 'No engineer accounts yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: c.textMuted),
                  ),
                )
              else if (result != null)
                Opacity(
                  opacity: _loading ? 0.6 : 1,
                  child: Column(
                    children: [
                      for (var i = 0; i < result.items.length; i++)
                        _EngineerRow(
                          account: result.items[i],
                          first: i == 0,
                          busy: _busyId == result.items[i].user.id,
                          onToggle: () => _toggle(result.items[i].user),
                        ),
                    ],
                  ),
                ),
              if (result != null)
                PaginationBar(
                  page: result.page,
                  pageSize: result.pageSize,
                  total: result.total,
                  noun: 'engineer',
                  loading: _loading,
                  onPage: (p) {
                    _page = p;
                    _load();
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EngineerRow extends StatelessWidget {
  const _EngineerRow({required this.account, required this.first, required this.busy, required this.onToggle});

  final EngineerAccount account;
  final bool first;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final e = account.user;
    final active = e.status == AccountStatus.ACTIVE;
    return Container(
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: c.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 220, maxWidth: 360),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinkText(e.fullName, onTap: () => context.go('/admin/engineers/${e.id}')),
                Text(e.mobileNumber, style: TextStyle(fontSize: 13, color: c.textSecondary)),
                if (e.mustChangePassword) Text('Temporary password not changed yet', style: TextStyle(fontSize: 12, color: c.warning)),
              ],
            ),
          ),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppBadge(accountStatusLabel(e.status), tone: accountStatusTone(e.status)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(plural(account.workload.openJobs, 'open job'), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                  if (account.workload.awaitingConfirmation > 0)
                    Text('${account.workload.awaitingConfirmation} awaiting confirmation', style: TextStyle(fontSize: 12, color: c.textMuted)),
                ],
              ),
              Text('Created ${formatDate(e.createdAt)}', style: TextStyle(fontSize: 12, color: c.textMuted)),
              AppButton(
                label: active ? 'Deactivate' : 'Activate',
                size: ButtonSize.sm,
                variant: active ? ButtonVariant.secondary : ButtonVariant.primary,
                loading: busy,
                onPressed: onToggle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
