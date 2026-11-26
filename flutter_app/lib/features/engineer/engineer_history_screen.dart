import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../data/models/engineer.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';
import '../admin/admin_report_table.dart' show Panel;
import 'engineer_job_list.dart';

/// Jobs confirmed as completed by an administrator while assigned to this engineer.
class EngineerHistoryScreen extends ConsumerStatefulWidget {
  const EngineerHistoryScreen({super.key});

  @override
  ConsumerState<EngineerHistoryScreen> createState() => _EngineerHistoryScreenState();
}

class _EngineerHistoryScreenState extends ConsumerState<EngineerHistoryScreen> {
  int _page = 1;
  Paginated<EngineerJobListItem>? _jobs;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final jobs = await ref.read(engineerApiProvider).list('history', _page);
      if (mounted) setState(() => _jobs = jobs);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobs = _jobs;
    return ContentWidth(
      maxWidth: 768,
      child: Gap(
        children: [
          PageHeader(
            title: 'Work history',
            description: jobs == null ? 'Repairs confirmed as completed.' : '${plural(jobs.total, 'repair')} confirmed as completed.',
          ),
          if (_error != null) AppAlert(_error!, action: LinkText('Try again', onTap: _load)),
          if (_loading && jobs == null)
            const Panel(
              child: Padding(padding: EdgeInsets.all(20), child: SkeletonList(rows: 3)),
            )
          else if (jobs != null && jobs.items.isEmpty)
            const Panel(
              child: EmptyState(
                icon: LucideIcons.history,
                title: 'No completed jobs yet',
                description: 'A job moves here once an administrator confirms your repair.',
              ),
            )
          else if (jobs != null)
            Opacity(
              opacity: _loading ? 0.6 : 1,
              child: EngineerJobList(jobs: jobs.items, history: true),
            ),
          if (jobs != null)
            PaginationBar(
              page: jobs.page,
              pageSize: jobs.pageSize,
              total: jobs.total,
              noun: 'job',
              loading: _loading,
              onPage: (p) {
                _page = p;
                _load();
              },
            ),
        ],
      ),
    );
  }
}
