import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/result.dart';
import '../../../features/damage_reports/data/models/damage_report.dart';
import '../../../features/damage_reports/presentation/report_providers.dart';
import '../../../features/facilities/data/models/building.dart';
import '../../../features/facilities/presentation/facility_directory.dart';
import '../../../features/user_management/data/models/app_user.dart';
import '../../../features/user_management/presentation/personnel_directory_providers.dart';
import '../../../features/work_orders/data/models/work_order.dart';
import '../../../features/work_orders/presentation/work_order_providers.dart';
import '../console_shortcuts.dart';
import '../global_search.dart';

/// The header's search (2026-12-01): report and work-order numbers,
/// locations and buildings, reporters and utility personnel, grouped in a
/// list under the field that opens the right page. It waits for a pause
/// in the typing before searching, and searches the lists the console
/// already holds, so it is quick and finds only what the administrator
/// may open. [iconOnly] is the phone bar's magnifier.
class AdminGlobalSearch extends ConsumerStatefulWidget {
  const AdminGlobalSearch({super.key, this.iconOnly = false});

  final bool iconOnly;

  /// The pause in typing before it searches.
  static const Duration debounce = Duration(milliseconds: 200);

  @override
  ConsumerState<AdminGlobalSearch> createState() => _AdminGlobalSearchState();
}

class _AdminGlobalSearchState extends ConsumerState<AdminGlobalSearch> {
  final _search = SearchController();

  @override
  void initState() {
    super.initState();
    // The / shortcut (2026-12-02).
    ref.listenManual(consoleSearchRequestsProvider, (_, _) {
      if (mounted) _search.openView();
    });
    // Keep the lists the search reads warm while the header is shown.
    ref
      ..listenManual(reportsStreamProvider, (_, _) {})
      ..listenManual(workOrdersStreamProvider, (_, _) {})
      ..listenManual(buildingsProvider, (_, _) {})
      ..listenManual(activeStaffProvider, (_, _) {});
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<T> _value<T>(AsyncValue<Result<List<T>>> value) => switch (value) {
    AsyncData(value: Success(:final value)) => value,
    _ => const [],
  };

  List<SearchHit> _hits(String query) => searchConsole(
    query,
    reports: _value<DamageReport>(ref.read(reportsStreamProvider)),
    workOrders: _value<WorkOrder>(ref.read(workOrdersStreamProvider)),
    buildings: _value<Building>(ref.read(buildingsProvider)),
    personnel: _value<AppUser>(ref.read(activeStaffProvider)),
  );

  void _open(SearchHit hit) {
    _search.closeView('');
    final name = hit.personnelSearch;
    if (name != null) {
      ref.read(personnelDirectoryViewProvider.notifier).setSearch(name);
    }
    GoRouter.of(context).go(hit.path);
  }

  Future<Iterable<Widget>> _suggestions(
    BuildContext context,
    SearchController controller,
  ) async {
    final query = controller.text;
    await Future<void>.delayed(AdminGlobalSearch.debounce);
    // Typed on meanwhile: the later search answers instead.
    if (controller.text != query) return const [];
    if (query.trim().length < 2) {
      return const [
        _Note(
          'Type at least two letters: a report or work-order number, a '
          'location, a building or a name.',
        ),
      ];
    }
    final hits = _hits(query);
    if (hits.isEmpty) return [_Note('Nothing found for "${query.trim()}".')];
    final rows = <Widget>[];
    SearchGroup? group;
    for (final hit in hits) {
      if (hit.group != group) {
        group = hit.group;
        rows.add(_GroupHeader(group.label));
      }
      rows.add(
        ListTile(
          dense: true,
          title: Text(hit.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: hit.subtitle.isEmpty
              ? null
              : Text(
                  hit.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          onTap: () => _open(hit),
        ),
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) => SearchAnchor(
    searchController: _search,
    isFullScreen: false,
    viewHintText: 'Search reports, work orders, buildings, people',
    viewConstraints: const BoxConstraints(
      minWidth: 360,
      maxWidth: 480,
      maxHeight: 460,
    ),
    builder: (context, controller) => widget.iconOnly
        ? IconButton(
            tooltip: 'Search',
            icon: Icon(Icons.search_rounded, color: AppColors.textMuted),
            onPressed: controller.openView,
          )
        : SizedBox(
            width: 260,
            height: 40,
            child: SearchBar(
              controller: controller,
              hintText: 'Search the console',
              leading: const Icon(Icons.search_rounded, size: 20),
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(AppColors.surfaceMuted),
              side: WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
              onTap: controller.openView,
              onChanged: (_) => controller.openView(),
            ),
          ),
    suggestionsBuilder: _suggestions,
  );
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(label, style: AppTextStyles.tableHeader),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, style: AppTextStyles.bodySmall),
  );
}
