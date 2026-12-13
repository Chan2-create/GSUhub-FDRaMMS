import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/data/live_sync.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../features/dashboard/presentation/dashboard_layout.dart';
import '../../../features/dashboard/presentation/dashboard_period.dart';
import '../../../features/dashboard/presentation/dashboard_providers.dart';
import '../../../features/reports/presentation/report_providers.dart';
import '../../../features/reports/presentation/report_window.dart';
import '../shell/bar_controls.dart';
import '../shell/shell_icon.dart';
import 'period_segmented.dart';

/// The dashboard's head (2026-12-04, command center), in two rows that
/// never trade places (2026-12-10):
///
///   Dashboard                    ● Updated just now  Refresh  Edit
///   [Daily|Weekly|…|Custom]  ‹ Dec 7 – 13, 2026 ›  compared with …
///
/// The period bar leads its own row, so it stays put whatever the dates
/// after it say. Before, the dates sat under the title and the bar shared
/// that row only while it fit: "Today" fit, "Dec 7 – 13, 2026" did not,
/// and the bar jumped to a new line under the pointer as it was clicked.
/// No explainer line: the dates say what the numbers count.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        spacing: DashMetrics.controlGroupGap,
        overflowSpacing: DashMetrics.controlGap,
        children: [
          Semantics(
            header: true,
            child: Text('Dashboard', style: DashText.pageTitle),
          ),
          const Wrap(
            spacing: DashMetrics.controlGap,
            runSpacing: DashMetrics.controlGap,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DashboardFreshness(),
              DashboardReportButton(),
              DashboardEditButton(),
            ],
          ),
        ],
      ),
      const SizedBox(height: DashMetrics.controlGap),
      const Wrap(
        spacing: DashMetrics.controlGroupGap,
        runSpacing: DashMetrics.controlGap,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [DashboardPeriodControl(), DashboardPeriodWords()],
      ),
    ],
  );
}

/// View report (2026-12-13, the GSU Administrator's feedback; Export
/// report, 2026-12-11, offered a week, a month or a year): opens the
/// report window on the work order report of the period the dashboard
/// shows. There any period can be chosen, the report read, and Print
/// report opens it as a PDF in a new tab.
class DashboardReportButton extends ConsumerWidget {
  const DashboardReportButton({super.key});

  static const Key buttonKey = ValueKey('dashboard-report');

  @override
  Widget build(BuildContext context, WidgetRef ref) => BarButton(
    key: buttonKey,
    icon: ShellIcons.filePdf,
    label: 'View report',
    tooltip: 'View and print the work order report of any period',
    onPressed: () => showReportWindow(
      context,
      kinds: [workOrderReportKind],
      period: ref.read(dashboardPeriodProvider),
    ),
  );
}

/// Edit dashboard, and Done while editing: words alone, the page's one
/// outlined and one filled button.
class DashboardEditButton extends ConsumerWidget {
  const DashboardEditButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = ref.watch(dashboardEditingProvider);
    void toggle() =>
        ref.read(dashboardEditingProvider.notifier).set(editing: !editing);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
    );
    const padding = EdgeInsets.symmetric(
      horizontal: DashMetrics.controlPadding + 4,
    );
    const size = Size(0, DashMetrics.control);
    return editing
        ? FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.textOnDark,
              textStyle: DashText.button,
              padding: padding,
              minimumSize: size,
              shape: shape,
              elevation: 0,
            ),
            onPressed: toggle,
            child: const Text('Done'),
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              backgroundColor: DashColors.surface,
              side: BorderSide(color: AppColors.border),
              textStyle: DashText.button,
              padding: padding,
              minimumSize: size,
              shape: shape,
            ),
            onPressed: toggle,
            child: const Text('Edit dashboard'),
          );
  }
}

/// "● Updated 2 min ago", or "Reconnecting…" while the live connection
/// is down, and Refresh, which reads everything again through LiveSync.
class DashboardFreshness extends ConsumerStatefulWidget {
  const DashboardFreshness({super.key});

  @override
  ConsumerState<DashboardFreshness> createState() => _DashboardFreshnessState();
}

class _DashboardFreshnessState extends ConsumerState<DashboardFreshness> {
  Timer? _tick;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    final sync = ref.read(liveSyncProvider);
    ref.invalidate(recentActivityProvider);
    final ok = await sync.refreshWatched();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not refresh everything. Check the connection; the '
            'dashboard keeps trying on its own.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(liveSyncProvider);
    return ValueListenableBuilder<LiveSyncStatus>(
      valueListenable: sync.status,
      builder: (context, status, _) {
        final reconnecting = status.everConnected && !status.connected;
        final read = status.lastReadAt;
        final text = reconnecting
            ? 'Reconnecting…'
            : read == null
            ? 'Connecting…'
            : 'Updated ${updatedAgo(read, clock.now())}';
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: DashMetrics.liveDot,
                height: DashMetrics.liveDot,
                decoration: BoxDecoration(
                  color: reconnecting
                      ? DashColors.reconnecting
                      : DashColors.live,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: DashMetrics.controlGap),
            Flexible(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  text,
                  key: const ValueKey('dashboard-sync-status'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.caption.copyWith(
                    color: reconnecting
                        ? DashColors.reconnecting
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: DashMetrics.headerGap),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                textStyle: DashText.button,
                padding: const EdgeInsets.symmetric(
                  horizontal: DashMetrics.controlPadding,
                ),
                minimumSize: const Size(0, DashMetrics.control),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    DashMetrics.controlRadius,
                  ),
                ),
              ),
              onPressed: _refreshing ? null : _refresh,
              icon: _refreshing
                  ? const SizedBox.square(
                      dimension: DashMetrics.controlIcon - 2,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : ShellIcon(
                      ShellIcons.statusChange,
                      size: DashMetrics.controlIcon,
                      color: AppColors.textPrimary,
                    ),
              label: const Text('Refresh'),
            ),
          ],
        );
      },
    );
  }
}

/// "just now", "2 min ago", "at 3:05 PM", "on Nov 30, 3:05 PM".
String updatedAgo(DateTime at, DateTime now) {
  final elapsed = now.difference(at);
  if (elapsed.inMinutes < 1) return 'just now';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
  final local = at.toLocal();
  return DateUtils.isSameDay(local, now.toLocal())
      ? 'at ${DateFormat('h:mm a').format(local)}'
      : 'on ${DateFormat('MMM d, h:mm a').format(local)}';
}
