import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../preferences/data/models/admin_preferences.dart';
import '../../preferences/presentation/preferences_providers.dart';

/// Where a dashboard widget sits on a wide screen: across the page, in
/// the main column, or in the narrow column beside it. On a narrow screen
/// every widget is one under the other, in the administrator's order.
enum DashboardZone { full, main, side }

/// The dashboard's widgets (2026-12-02), each of which an administrator
/// may hide or move.
enum DashboardWidget {
  summary('Status summary', DashboardZone.full),
  recentReports('Recent reports', DashboardZone.main),
  overdue('Overdue reports', DashboardZone.main),
  workload('Utility personnel workload', DashboardZone.main),
  buildings('Open reports by building', DashboardZone.main),
  categories('Reports by category', DashboardZone.side),
  activity('Recent activity', DashboardZone.side),
  priority('Reports by priority', DashboardZone.full);

  const DashboardWidget(this.label, this.zone);

  final String label;
  final DashboardZone zone;

  /// Overdue and workload share a row when they are next to each other.
  bool get halfWidth =>
      this == DashboardWidget.overdue || this == DashboardWidget.workload;

  static DashboardWidget? fromName(String name) {
    for (final widget in values) {
      if (widget.name == name) return widget;
    }
    return null;
  }
}

/// One administrator's arrangement of the dashboard: the order of its
/// widgets and those hidden.
class DashboardLayout {
  DashboardLayout({
    List<DashboardWidget>? order,
    Set<DashboardWidget> hidden = const {},
  }) : order = _complete(order ?? DashboardWidget.values),
       hidden = Set.unmodifiable(hidden);

  /// The arrangement saved in [preferences], or the default. Widgets a
  /// newer console added, which the saved order does not know, go where
  /// the default puts them, after those it does.
  factory DashboardLayout.from(AdminPreferences preferences) => DashboardLayout(
    order: [
      for (final name in preferences.dashboardOrder ?? const <String>[])
        ?DashboardWidget.fromName(name),
    ],
    hidden: {
      for (final name in preferences.hiddenDashboardWidgets)
        ?DashboardWidget.fromName(name),
    },
  );

  static final DashboardLayout standard = DashboardLayout();

  final List<DashboardWidget> order;
  final Set<DashboardWidget> hidden;

  static List<DashboardWidget> _complete(List<DashboardWidget> order) {
    final seen = <DashboardWidget>{};
    return List.unmodifiable([
      for (final widget in order)
        if (seen.add(widget)) widget,
      for (final widget in DashboardWidget.values)
        if (!seen.contains(widget)) widget,
    ]);
  }

  bool get isStandard => hidden.isEmpty && _same(order, DashboardWidget.values);

  static bool _same(List<DashboardWidget> a, List<DashboardWidget> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The widgets shown, in order.
  List<DashboardWidget> get visible => [
    for (final widget in order)
      if (!hidden.contains(widget)) widget,
  ];

  /// [widget] moved [by] places (−1 up, +1 down), as far as the ends.
  DashboardLayout move(DashboardWidget widget, int by) {
    final next = [...order];
    final from = next.indexOf(widget);
    final to = (from + by).clamp(0, next.length - 1);
    if (from == to) return this;
    next
      ..removeAt(from)
      ..insert(to, widget);
    return DashboardLayout(order: next, hidden: hidden);
  }

  DashboardLayout toggle(DashboardWidget widget) => DashboardLayout(
    order: order,
    hidden: hidden.contains(widget)
        ? ({...hidden}..remove(widget))
        : {...hidden, widget},
  );

  /// What [AdminPreferences.dashboardLayoutKey] stores: null, the
  /// default, for the standard arrangement.
  Map<String, Object>? toPreference() => isStandard
      ? null
      : {
          'order': [for (final widget in order) widget.name],
          'hidden': [
            for (final widget in order)
              if (hidden.contains(widget)) widget.name,
          ],
        };
}

/// The signed-in administrator's arrangement.
final dashboardLayoutProvider = Provider<DashboardLayout>(
  (ref) => DashboardLayout.from(ref.watch(adminPreferencesProvider)),
);

/// Whether the dashboard is being arranged.
class DashboardEditingController extends Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool editing}) => state = editing;
}

final dashboardEditingProvider =
    NotifierProvider<DashboardEditingController, bool>(
      DashboardEditingController.new,
    );
