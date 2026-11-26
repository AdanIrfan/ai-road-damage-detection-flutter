import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/api/admin_api.dart';
import '../../data/models/admin.dart';
import '../../data/models/report.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';
import 'admin_report_table.dart';

/// One-click queues. Each is just a set of URL filters, so it can be bookmarked and shared.
const quickViews = <(String, String)>[
  ('All', ''),
  ('Longest waiting', 'sort=waiting'),
  ('Highest severity', 'sort=severity'),
  ('New', 'status=SUBMITTED&sort=oldest'),
  ('Under review', 'status=UNDER_REVIEW&sort=oldest'),
  ('To assign', 'status=ACCEPTED&assignment=unassigned&sort=oldest'),
  ('Awaiting confirmation', 'status=ACCEPTED&repairStatus=COMPLETED'),
  ('Location to check', 'needsLocationReview=true'),
  ('AI failed', 'aiStatus=FAILED'),
];

/// Same filters regardless of their order in the URL (the page number is ignored).
bool sameView(Map<String, String> params, String query) {
  String normalise(Map<String, String> p) => (p.entries.where((e) => e.key != 'page').map((e) => '${e.key}=${e.value}').toList()..sort()).join('&');
  return normalise(params) == normalise(Uri.splitQueryString(query));
}

String _isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// All reports with search, quick views, filters and sorting kept in the URL.
/// Opening a report does not change its status.
class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key, required this.query});

  final Map<String, String> query;

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  Paginated<AdminReportListItem>? _result;
  bool _loading = true;
  String? _error;
  late final _search = TextEditingController(text: widget.query['search'] ?? '');
  int _request = 0;

  Map<String, String> get _filters => {
    for (final k in adminReportFilterKeys)
      if ((widget.query[k] ?? '').isNotEmpty) k: widget.query[k]!,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mapEquals(oldWidget.query, widget.query)) {
      _search.text = widget.query['search'] ?? '';
      _load();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _mapEquals(Map<String, String> a, Map<String, String> b) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(adminApiProvider).list({..._filters, 'pageSize': '20'});
      if (mounted && request == _request) setState(() => _result = result);
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  /// Changes one filter and goes back to page 1 (except when changing the page itself).
  void _setFilter(String name, String value) {
    final next = Map<String, String>.from(_filters);
    if (value.isEmpty) {
      next.remove(name);
    } else {
      next[name] = value;
    }
    if (name != 'page') next.remove('page');
    context.go(Uri(path: '/admin/reports', queryParameters: next.isEmpty ? null : next).toString());
  }

  Future<void> _pickDate(String name) async {
    final current = DateTime.tryParse(_filters[name] ?? '');
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) _setFilter(name, _isoDay(picked));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final filters = _filters;
    final active = filters.keys.any((k) => k != 'page' && k != 'sort');
    final result = _result;

    Widget select(String name, String label, List<(String, String)> options) =>
        AppSelect<String>(semanticLabel: label, width: 200, value: filters[name] ?? options.first.$1, options: options, onChanged: (v) => _setFilter(name, v));

    Widget dateButton(String name, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: c.textMuted)),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              label: filters[name] ?? 'Any date',
              icon: LucideIcons.calendar,
              variant: ButtonVariant.secondary,
              size: ButtonSize.sm,
              onPressed: () => _pickDate(name),
            ),
            if (filters[name] != null)
              IconButton(tooltip: 'Clear $label date', onPressed: () => _setFilter(name, ''), icon: const Icon(LucideIcons.x, size: 16)),
          ],
        ),
      ],
    );

    return Gap(
      gap: 24,
      children: [
        PageHeader(
          title: 'Reports',
          description: result == null
              ? 'All road damage reports. Opening a report does not change its status.'
              : '${plural(result.total, 'report')}${active ? ' match these filters' : ''}. Opening a report does not change its status.',
          actions: [
            LinkText('Show on map', size: 13, onTap: () => context.go(filters['status'] != null ? '/admin/map?status=${filters['status']}' : '/admin/map')),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (label, query) in quickViews)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterPill(
                    label: label,
                    selected: sameView(widget.query, query),
                    onTap: () => context.go(query.isEmpty ? '/admin/reports' : '/admin/reports?$query'),
                  ),
                ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Gap(
                  gap: 12,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (v) => _setFilter('search', v.trim()),
                            decoration: InputDecoration(
                              hintText: 'Citizen name or mobile, description, or full report id',
                              prefixIcon: Icon(LucideIcons.search, size: 16, color: c.textMuted),
                              constraints: const BoxConstraints(minHeight: 40),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AppButton(label: 'Search', variant: ButtonVariant.secondary, onPressed: () => _setFilter('search', _search.text.trim())),
                      ],
                    ),
                    Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        initiallyExpanded: active,
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(top: 8),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        expandedAlignment: Alignment.centerLeft,
                        title: Row(
                          children: [
                            Icon(LucideIcons.slidersHorizontal, size: 16, color: c.accentText),
                            const SizedBox(width: 8),
                            Text(
                              'Filters and sorting',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accentText),
                            ),
                          ],
                        ),
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.end,
                            children: [
                              select('status', 'Status', [('', 'All statuses'), for (final s in ReportStatus.values) (s.name, reportStatusLabel(s))]),
                              select('severity', 'Severity', [('', 'Any severity'), ('HIGH', 'High'), ('MEDIUM', 'Medium'), ('LOW', 'Low')]),
                              select('assignment', 'Assignment', [('', 'Assigned or not'), ('unassigned', 'Unassigned'), ('assigned', 'Assigned')]),
                              select('repairStatus', 'Repair status', [
                                ('', 'Any repair status'),
                                ('PENDING', 'Pending'),
                                ('WORKING', 'Working'),
                                ('COMPLETED', 'Completed (awaiting confirmation)'),
                              ]),
                              select('needsLocationReview', 'Location check', [
                                ('', 'Any location check'),
                                ('true', 'Location needs checking'),
                                ('false', 'Location OK'),
                              ]),
                              select('sort', 'Sort', [
                                ('newest', 'Newest first'),
                                ('oldest', 'Oldest first'),
                                ('severity', 'Highest severity first'),
                                ('waiting', 'Longest waiting (open reports)'),
                              ]),
                              dateButton('from', 'From'),
                              dateButton('to', 'To'),
                              select('captureMethod', 'Capture method', [
                                ('', 'Camera or gallery'),
                                ('LIVE_CAMERA', 'Live camera'),
                                ('GALLERY_UPLOAD', 'Gallery upload'),
                              ]),
                              select('aiStatus', 'Analysis', [('', 'Any analysis'), ('COMPLETED', 'Analysed'), ('FAILED', 'Analysis failed')]),
                              if (active)
                                AppButton(
                                  label: 'Clear filters',
                                  variant: ButtonVariant.ghost,
                                  onPressed: () {
                                    _search.clear();
                                    context.go('/admin/reports');
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
                  ],
                ),
              ),
              Divider(height: 1, color: c.border),
              if (_loading && result == null)
                const Padding(padding: EdgeInsets.all(20), child: SkeletonList(rows: 6))
              else if (result != null && result.items.isEmpty)
                EmptyState(
                  title: active ? 'No reports match these filters' : 'No reports yet',
                  description: active ? 'Clear or change the filters to see more reports.' : 'New reports from citizens will be listed here.',
                )
              else if (result != null)
                AdminReportTable(items: result.items, dimmed: _loading),
              if (result != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: PaginationBar(
                    page: result.page,
                    pageSize: result.pageSize,
                    total: result.total,
                    noun: 'report',
                    loading: _loading,
                    onPage: (p) => _setFilter('page', '$p'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
