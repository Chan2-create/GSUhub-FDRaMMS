import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/table_names.dart';
import '../../../core/enums/notification_type.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../shells/mobile/mobile_title_row.dart';
import '../../../shells/requestor/requestor_shell.dart';
import '../data/models/app_notification.dart';
import 'notification_providers.dart';

/// The Alerts tab of both phone apps: the signed-in person's
/// notifications, live, grouped Today and Earlier (Figma `169:1459`,
/// Objective 3.B; the personnel app's since Objective 5). Replaces 3.A's
/// placeholder.
///
/// Unread notices are pale gold with a gold edge, read ones white, as
/// drawn. Tapping one marks it read and opens its report. Not in the
/// design, and flagged: "Mark all as read", the empty state, and the
/// prompt to allow notifications on the phone — which this list never
/// depends on, since it reads the notifications table, not the push.
class MobileAlertsScreen extends ConsumerStatefulWidget {
  const MobileAlertsScreen({
    super.key,
    this.homePath = RoutePaths.staffHome,
    this.emptyMessage =
        'No notifications yet. You will be told here when a report you '
        'filed moves along.',
  });

  /// Where back leads: the app's home. The personnel app (Objective 5)
  /// shows the same list, opened from its header's bell.
  final String homePath;

  final String emptyMessage;

  @override
  ConsumerState<MobileAlertsScreen> createState() => _MobileAlertsScreenState();
}

class _MobileAlertsScreenState extends ConsumerState<MobileAlertsScreen> {
  // Coming back from the phone's settings may have changed the permission.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () => ref.read(pushPermissionProvider.notifier).refresh(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _markAllRead() async {
    final result = await ref.read(notificationActionsProvider).markAllRead();
    if (!mounted) return;
    if (result case Error(:final failure)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(myNotificationsProvider);
    final hasUnread = notifications.value?.fold(
      (list) => list.any((notice) => !notice.isRead),
      (_) => false,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileTitleRow(
          title: 'Notifications',
          // Opened from the header's bell over a page (2026-12-08), Back
          // returns to that page; opened directly, it goes home.
          onBack: () =>
              context.canPop() ? context.pop() : context.go(widget.homePath),
          trailing: hasUnread ?? false
              ? TextButton(
                  onPressed: _markAllRead,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.trackingAccentText,
                    minimumSize: const Size(48, 48),
                  ),
                  child: const Text('Mark all as read'),
                )
              : null,
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              requestorBottomInset(context),
            ),
            children: [
              const _PermissionPrompt(),
              AsyncValueView<List<AppNotification>>(
                value: notifications,
                isEmpty: (list) => list.isEmpty,
                emptyIcon: Icons.notifications_none_rounded,
                emptyMessage: widget.emptyMessage,
                onRetry: () => ref.invalidate(myNotificationsProvider),
                loading: Skeleton.cards(count: 4, height: 88, gap: 10),
                data: (list) => _Grouped(notifications: list),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Today first, then Earlier, each newest first.
class _Grouped extends StatelessWidget {
  const _Grouped({required this.notifications});

  final List<AppNotification> notifications;

  @override
  Widget build(BuildContext context) {
    // Through package:clock, so a test can say what time it is.
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final todays = <AppNotification>[];
    final earlier = <AppNotification>[];
    for (final notice in notifications) {
      (notice.createdAt.toLocal().isBefore(today) ? earlier : todays).add(
        notice,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (todays.isNotEmpty) ..._section('Today', todays),
        if (earlier.isNotEmpty) ..._section('Earlier', earlier),
      ],
    );
  }

  static List<Widget> _section(String title, List<AppNotification> notices) => [
    Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: Text(title, style: AppTextStyles.alertsSection),
    ),
    for (final notice in notices)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _AlertCard(notice: notice),
      ),
  ];
}

class _AlertCard extends ConsumerWidget {
  const _AlertCard({required this.notice});

  final AppNotification notice;

  (IconData, Color) get _icon {
    final unread = !notice.isRead;
    return switch (notice.type) {
      NotificationType.maintenanceCompleted => (
        Icons.check_circle_outline_rounded,
        AppColors.alertCompleted,
      ),
      NotificationType.workOrderAssigned || NotificationType.taskAssigned => (
        Icons.person_outline_rounded,
        unread ? AppColors.linkIndigo : AppColors.warmMuted,
      ),
      // GSU asking the technician to collect or return a tool (2026-11-16);
      // late ones in red.
      NotificationType.toolCheckoutRequested ||
      NotificationType.toolReturnRequested ||
      NotificationType.toolReturnDue ||
      NotificationType.toolRequestCancelled => (
        Icons.handyman_rounded,
        unread ? AppColors.linkIndigo : AppColors.warmMuted,
      ),
      NotificationType.toolOverdue => (
        Icons.warning_amber_rounded,
        unread ? AppColors.error : AppColors.warmMuted,
      ),
      // The administrator's types never reach a phone; listed so the
      // switch stays exhaustive.
      NotificationType.reportAcknowledged ||
      NotificationType.statusUpdate ||
      NotificationType.lowStockAlert ||
      NotificationType.reportSubmitted ||
      NotificationType.workStarted ||
      NotificationType.reviewRequested ||
      NotificationType.materialsRequested ||
      NotificationType.accountRequested ||
      NotificationType.toolCheckoutConfirmed ||
      NotificationType.toolReturned ||
      NotificationType.toolCheckoutPending ||
      NotificationType.workOnHold ||
      NotificationType.workResumed ||
      NotificationType.repairConfirmed ||
      NotificationType.reworkRequested ||
      NotificationType.materialsReturned => (
        Icons.notifications_none_rounded,
        unread ? AppColors.trackingAccentText : AppColors.warmMuted,
      ),
    };
  }

  void _open(BuildContext context, WidgetRef ref) {
    if (!notice.isRead) {
      ref.read(notificationActionsProvider).markRead(notice.id);
    }
    final id = notice.relatedEntityId;
    if (id == null) return;
    // A requestor's notice is about their report; a technician's, about
    // their work order (Objective 5).
    switch (notice.relatedEntityType) {
      case TableNames.damageReports:
        context.push(RoutePaths.staffReportDetailFor(id));
      case TableNames.workOrders:
        context.push(RoutePaths.personnelWorkOrderFor(id));
      // GSU's tool requests wait on the Materials & Tools tab.
      case TableNames.toolRequests:
        context.go(RoutePaths.personnelMaterials);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = !notice.isRead;
    final (icon, color) = _icon;
    final when = RelativeTime.ago(notice.createdAt);

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notice.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: unread
                      ? AppTextStyles.alertsUnread
                      : AppTextStyles.alertsRead,
                ),
                const SizedBox(height: 4),
                Text(when, style: AppTextStyles.alertsTime),
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label:
          '${unread ? 'Unread. ' : ''}${_sentence(notice.title)} '
          '${_sentence(notice.body)} $when',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.large,
          boxShadow: AppShadows.resting,
        ),
        child: ClipRRect(
          borderRadius: AppRadius.large,
          child: Material(
            color: unread ? AppColors.trackingNoteFill : AppColors.surface,
            child: InkWell(
              onTap: () => _open(context, ref),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: unread
                      ? const Border(
                          left: BorderSide(
                            color: AppColors.accentGold,
                            width: 4,
                          ),
                        )
                      : null,
                ),
                child: Padding(
                  padding: EdgeInsets.only(left: unread ? 0 : 4),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for notification permission when the phone has not given it, and
/// says the list here still works either way (conflict 4 of the 3.B brief:
/// a refusal must not break in-app notifications). Not in the design.
class _PermissionPrompt extends ConsumerWidget {
  const _PermissionPrompt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The faculty app ships on Android. In a browser it is a development
    // view with web push off (no VAPID key), so there is nothing to allow.
    if (kIsWeb) return const SizedBox.shrink();
    final permission = ref.watch(pushPermissionProvider).value;
    if (permission == null || permission == PushPermission.granted) {
      return const SizedBox.shrink();
    }
    final controller = ref.read(pushPermissionProvider.notifier);
    final forGood = permission == PushPermission.permanentlyDenied;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.large,
          border: Border.all(color: AppColors.trackingRail),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_off_rounded,
                    size: 22,
                    color: AppColors.warmMuted,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      forGood
                          ? 'Notifications are turned off for GSUhub in your '
                                "phone's settings. Updates still appear here."
                          : 'Allow notifications to hear when your reports '
                                'move, even with GSUhub in the background. '
                                'Updates appear here either way.',
                      style: AppTextStyles.alertsRead,
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: forGood
                      ? controller.openSettings
                      : controller.request,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.trackingAccentText,
                    minimumSize: const Size(48, 48),
                  ),
                  child: Text(forGood ? 'Open settings' : 'Allow'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [text] as a sentence: with its own full stop, or one added.
String _sentence(String text) {
  final trimmed = text.trimRight();
  return _endsSentence.hasMatch(trimmed) ? trimmed : '$trimmed.';
}

/// A full stop, question or exclamation mark, maybe inside a closing quote.
final RegExp _endsSentence = RegExp('[.!?][\'"\u201d]?\$');
