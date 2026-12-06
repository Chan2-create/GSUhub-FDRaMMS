import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/navigation/unsaved_work.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/widgets/console_tabs.dart';
import '../../classification/presentation/keyword_settings_section.dart';
import '../../classification/presentation/scoring_settings_section.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../user_management/presentation/departments_settings_section.dart';
import 'holidays_settings_section.dart';
import 'repair_confirmation_settings_section.dart';
import 'stuck_settings_section.dart';
import 'support_settings_section.dart';
import 'weekly_summary_settings_section.dart';
import 'widgets/settings_parts.dart';

/// The things Settings holds, one tab each.
enum SettingsTab {
  keywords('Keywords', 1180),
  priority('Priority scoring', 900),
  duplicates('Duplicate detection', 760),

  /// The departments and faculties accounts choose from (2026-11-17).
  departments('Departments', 760),

  /// The days no work is scheduled on (2026-11-26).
  holidays('Holidays', 760),

  /// How long a report may wait before it is flagged (2026-12-01).
  stuck('Stuck reports', 760),

  /// When an unanswered repair confirms itself (2026-12-05).
  confirmation('Repair confirmation', 760),

  /// Who to ask for help with GSUhub (2026-12-02).
  support('Support contact', 760),

  /// The administrator's own weekly summary email (2026-12-02).
  weeklySummary('Weekly summary', 760);

  const SettingsTab(this.label, this.maxWidth);

  final String label;

  /// How wide the tab's content may grow: no wider than reads well, so a
  /// switch is never a screen's width from its label.
  final double maxWidth;
}

/// Settings: the rules the console applies to incoming reports.
///
/// The classification keywords (Objective 4.A), the priority scoring and
/// the duplicate detection (Objective 7.A; configurable because the
/// manuscript's weights disagree, see each section).
///
/// **Arranged in tabs (2026-11-14).** The three used to be stacked on one
/// page, about five screens long, each card a different width with its
/// own save button. Now there is one topic on screen at a time, in a
/// column no wider than reads well, each ending in the same save bar. A
/// tab with edits that are not saved carries a dot, and stays as it was
/// left while another is open: nothing typed is lost by looking at
/// another tab.
///
/// The Figma file's Settings frame (`61:5550`) is a system-information
/// card (name, institution, version, environment, default urgency,
/// auto-archive), none of it a manuscript feature, so this page keeps the
/// console's existing style; listed for the GUI pass.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the Dashboard's page title, the tabs as Inventory draws them (a tab
/// with unsaved edits still marked with a dot), and
/// each tab's settings in Dashboard cards with the console's fields. The
/// tabs, what they keep while another is open, the warning before leaving
/// with unsaved edits, and every setting are unchanged.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with GuardsUnsavedWork {
  SettingsTab _open = SettingsTab.keywords;
  final Set<SettingsTab> _unsaved = {};

  /// Any tab with edits not saved: asked about before the sidebar leaves
  /// the page (2026-11-25).
  @override
  bool get hasUnsavedWork => _unsaved.isNotEmpty;

  void _report(SettingsTab tab, {required bool unsaved}) {
    if (_unsaved.contains(tab) == unsaved) return;
    setState(() => unsaved ? _unsaved.add(tab) : _unsaved.remove(tab));
  }

  Widget _content(SettingsTab tab) => switch (tab) {
    SettingsTab.keywords => KeywordSettingsSection(
      onUnsavedChanged: (unsaved) => _report(tab, unsaved: unsaved),
    ),
    SettingsTab.priority => PrioritySettingsSection(
      onUnsavedChanged: (unsaved) => _report(tab, unsaved: unsaved),
    ),
    SettingsTab.duplicates => DuplicateSettingsSection(
      onUnsavedChanged: (unsaved) => _report(tab, unsaved: unsaved),
    ),
    // Saved entry by entry: never anything unsaved to mark.
    SettingsTab.departments => const DepartmentsSettingsSection(),
    SettingsTab.holidays => const HolidaysSettingsSection(),
    SettingsTab.stuck => StuckSettingsSection(
      onUnsavedChanged: (unsaved) => _report(tab, unsaved: unsaved),
    ),
    SettingsTab.confirmation => RepairConfirmationSettingsSection(
      onUnsavedChanged: (unsaved) => _report(tab, unsaved: unsaved),
    ),
    SettingsTab.support => SupportSettingsSection(
      onUnsavedChanged: (unsaved) => _report(tab, unsaved: unsaved),
    ),
    // Saved at once: never anything unsaved to mark.
    SettingsTab.weeklySummary => const WeeklySummarySettingsSection(),
  };

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: TooltipTheme(
      data: TooltipTheme.of(context).copyWith(
        textStyle: DashText.caption.copyWith(color: AppColors.textOnDark),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The header and the tabs come in one after another on a
          // desktop, as on Damage Reports; on a phone, as they are.
          final animate = constraints.maxWidth >= Breakpoints.compact;
          Widget reveal(int index, Widget child) => animate
              ? ReportsDesktopReveal(staggerIndex: index, child: child)
              : child;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              reveal(0, const _Header()),
              const SizedBox(height: DashMetrics.gutter),
              reveal(
                1,
                InventoryDeskTabs<SettingsTab>(
                  tabs: SettingsTab.values,
                  selected: _open,
                  onSelected: (tab) => setState(() => _open = tab),
                  labelOf: (tab) => tab.label,
                  // No glyphs, and narrower: all eight fit in a row on a
                  // laptop, as they did before.
                  dense: true,
                  markedOf: _unsaved.contains,
                ),
              ),
              const SizedBox(height: DashMetrics.gutter),
              // Every tab stays built, so its edits survive a look at
              // another; only the open one is laid out on the page.
              reveal(
                2,
                SettingsFormTheme(
                  child: ConsoleTabPages<SettingsTab>(
                    tabs: SettingsTab.values,
                    open: _open,
                    pageOf: (tab) => Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: tab.maxWidth),
                        child: _content(tab),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Settings', style: DashText.pageTitle),
        ),
        const SizedBox(height: DashMetrics.headerGap),
        Text(
          'The rules GSUhub applies to incoming damage reports, the '
          'departments accounts belong to, and the holidays no work is '
          'scheduled on.',
          style: DashText.body,
        ),
        const SizedBox(height: ReportsDeskMetrics.toolbarGap),
      ],
    ),
  );
}
