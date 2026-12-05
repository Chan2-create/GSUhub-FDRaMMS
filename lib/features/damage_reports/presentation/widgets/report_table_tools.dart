import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/result.dart';
import '../../../../shells/admin/shell/bar_controls.dart';
import '../../../preferences/data/models/admin_preferences.dart';
import '../../../preferences/presentation/preferences_providers.dart';
import '../desktop/reports_desktop_tokens.dart';
import '../report_columns.dart';
import '../report_providers.dart';

void _say(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Saved filters (2026-12-02): the page's filters, search and sort kept
/// under a name, in the database, so they follow the administrator to
/// another computer. One click puts a saved set back; the page's own
/// address then holds it, as any filter does.
class SavedFiltersMenu extends ConsumerWidget {
  const SavedFiltersMenu({super.key, this.desktop = false});

  final bool desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = switch (ref.watch(savedReportFiltersProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <SavedReportFilter>[],
    };
    final query = _savedQuery(ref.watch(reportsViewProvider).toQuery());

    return MenuAnchor(
      style: desktop ? barPopoverStyle() : null,
      menuChildren: [
        MenuItemButton(
          key: const ValueKey('save-current-filters'),
          style: desktop ? reportsDeskMenuItemStyle() : null,
          leadingIcon: const Icon(Icons.bookmark_add_outlined, size: 18),
          onPressed: () => _saveCurrent(context, ref, query),
          child: const Text('Save current filters…'),
        ),
        if (saved.isNotEmpty) const Divider(height: 1),
        for (final filter in saved)
          MenuItemButton(
            style: desktop ? reportsDeskMenuItemStyle() : null,
            onPressed: () =>
                context.go(RoutePaths.adminReportsWith(filter.query)),
            leadingIcon: Icon(
              _sameAs(filter.query, query)
                  ? Icons.check_rounded
                  : Icons.bookmark_outline_rounded,
              size: 18,
            ),
            trailingIcon: IconButton(
              tooltip: 'Remove "${filter.name}"',
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              onPressed: () => _remove(context, ref, filter),
              icon: const Icon(Icons.close_rounded),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(filter.name, overflow: TextOverflow.ellipsis),
            ),
          ),
        if (saved.isEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              desktop ? ReportsDeskMetrics.popoverPadding : 16,
              4,
              desktop ? ReportsDeskMetrics.popoverPadding : 16,
              12,
            ),
            child: Text(
              'None saved yet. Set the filters you use often, then save '
              'them here.',
              style: AppTextStyles.bodySmall,
            ),
          ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.bookmarks_outlined, size: 18),
        label: Text(
          saved.isEmpty ? 'Saved filters' : 'Saved (${saved.length})',
        ),
        style: desktop
            ? reportsDeskToolbarButtonStyle()
            : OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
      ),
    );
  }

  /// The address parameters worth keeping: not the page number.
  static Map<String, String> _savedQuery(Map<String, String> query) => {
    for (final MapEntry(:key, :value) in query.entries)
      if (key != 'page') key: value,
  };

  static bool _sameAs(Map<String, String> a, Map<String, String> b) =>
      a.length == b.length &&
      a.entries.every((entry) => b[entry.key] == entry.value);

  Future<void> _saveCurrent(
    BuildContext context,
    WidgetRef ref,
    Map<String, String> query,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(),
    );
    if (name == null || !context.mounted) return;
    final result = await ref
        .read(adminPreferencesRepositoryProvider)
        .saveFilter(name, query);
    if (!context.mounted) return;
    _say(
      context,
      result.fold(
        (_) => 'Saved "$name". Find it under Saved filters.',
        (failure) => failure.message,
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    SavedReportFilter filter,
  ) async {
    final result = await ref
        .read(adminPreferencesRepositoryProvider)
        .removeFilter(filter.id);
    if (!context.mounted) return;
    _say(
      context,
      result.fold(
        (_) => 'Removed the saved filter "${filter.name}".',
        (failure) => failure.message,
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? get _problem {
    final name = _name.text.trim();
    if (name.isEmpty) return 'Give it a name.';
    if (name.length > SavedReportFilter.maxName) {
      return 'At most ${SavedReportFilter.maxName} characters.';
    }
    return null;
  }

  void _submit() {
    if (_problem == null) Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save these filters'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'The filters, the search and the sort on the page now. Saving '
            'under a name you already use replaces it.',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('saved-filter-name'),
            controller: _name,
            autofocus: true,
            maxLength: SavedReportFilter.maxName,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: 'For example, Critical electrical, Main Building',
              errorText: _name.text.isEmpty ? null : _problem,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _problem == null ? _submit : null,
        child: const Text('Save'),
      ),
    ],
  );
}

/// Which of the table's columns show (2026-12-02), saved per
/// administrator. The report's number and the row's actions always do.
class ReportColumnsMenu extends ConsumerWidget {
  const ReportColumnsMenu({super.key, this.desktop = false});

  final bool desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hiddenReportColumnsProvider);

    Future<void> save(Set<ReportColumn> next) async {
      final result = await ref
          .read(adminPreferencesRepositoryProvider)
          .setPreference(
            AdminPreferences.reportColumnsKey,
            reportColumnsPreference(next),
          );
      if (result case Error(:final failure) when context.mounted) {
        _say(context, failure.message);
      }
    }

    return MenuAnchor(
      style: desktop ? barPopoverStyle() : null,
      menuChildren: [
        for (final column in ReportColumn.values)
          CheckboxMenuButton(
            style: desktop ? reportsDeskMenuItemStyle() : null,
            value: !hidden.contains(column),
            closeOnActivate: false,
            onChanged: (shown) => save(
              shown ?? false
                  ? ({...hidden}..remove(column))
                  : {...hidden, column},
            ),
            child: Text(column.label),
          ),
        const Divider(height: 1),
        MenuItemButton(
          style: desktop ? reportsDeskMenuItemStyle() : null,
          leadingIcon: const Icon(Icons.restart_alt_rounded, size: 18),
          onPressed: hidden.isEmpty ? null : () => save(const {}),
          child: const Text('Reset to default'),
        ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.view_column_outlined, size: 18),
        label: Text(
          hidden.isEmpty ? 'Columns' : 'Columns (${hidden.length} hidden)',
        ),
        style: desktop
            ? reportsDeskToolbarButtonStyle()
            : OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
      ),
    );
  }
}
