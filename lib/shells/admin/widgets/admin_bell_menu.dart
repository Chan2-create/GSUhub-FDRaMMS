import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/enums/notification_type.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/utils/result.dart';
import '../../../features/notifications/data/models/app_notification.dart';
import '../../../features/notifications/presentation/admin_notifications_screen.dart';
import '../../../features/notifications/presentation/notification_providers.dart';
import '../shell/bar_controls.dart';
import '../shell/shell_icon.dart';

/// The top bar's bell (restyled 2026-12-04): a quiet icon with the unread
/// count over its corner. Pressed, a panel of the latest notices, Today's
/// then Earlier, each with an icon for what it is about and a dot while
/// unread; Mark all as read at its head, and View all notifications,
/// which opens the Notifications page, at its foot.
class AdminBellMenu extends StatelessWidget {
  const AdminBellMenu({
    required this.unreadCount,
    this.edge = PopoverEdge.end,
    this.trigger = barIconTrigger,
    super.key,
  });

  final int unreadCount;

  /// Where the panel opens: under the top bar's bell by default.
  final PopoverEdge edge;

  /// What draws the bell.
  final PopoverTrigger trigger;

  /// How many notices the panel lists.
  static const int shown = 6;

  @override
  Widget build(BuildContext context) {
    final unread = unreadCount;
    return BarPopover(
      width: BarMetrics.bellPanelWidth,
      edge: edge,
      panel: (context, close) => _BellPanel(onDone: close, unread: unread),
      builder: (context, open, toggle) => trigger(
        context,
        icon: ShellIcons.bell,
        tooltip: unread == 0
            ? 'No unread notifications'
            : '$unread unread notification${unread == 1 ? '' : 's'}',
        badge: unread,
        open: open,
        onPressed: toggle,
      ),
    );
  }
}

class _BellPanel extends ConsumerWidget {
  const _BellPanel({required this.onDone, required this.unread});

  /// Closes the panel.
  final VoidCallback onDone;
  final int unread;

  Future<void> _markAllRead(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref.read(notificationActionsProvider).markAllRead();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.isFailure
              ? 'Could not mark them as read. Check the connection and try '
                    'again.'
              : 'All notifications marked as read.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = ref.watch(adminNotificationsProvider(AdminBellMenu.shown));
    final list = switch (notices) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final anyUnread = list?.any((notice) => !notice.isRead) ?? false;
    final router = GoRouter.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverHeader(
          title: 'Notifications',
          trailing: PopoverTextButton(
            label: 'Mark all as read',
            icon: ShellIcons.markAllRead,
            onPressed: anyUnread ? () => _markAllRead(context, ref) : null,
          ),
        ),
        Divider(height: 1, thickness: 1, color: BarColors.border),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxHeight: BarMetrics.bellListHeight,
          ),
          child: switch (notices) {
            AsyncData(value: Success(:final value)) when value.isEmpty =>
              const _Empty(),
            AsyncData(value: Success(:final value)) => _List(
              notices: value,
              onOpen: (notice) {
                onDone();
                openAdminNotice(router, ref, notice);
              },
            ),
            AsyncData(value: Error()) || AsyncError() => const _Note(
              'Could not load notifications. Check the connection and '
              'open the bell again.',
            ),
            _ => const Padding(
              padding: EdgeInsets.all(BarMetrics.emptyPadding),
              child: Center(
                child: SizedBox.square(
                  dimension: BarMetrics.icon,
                  child: CircularProgressIndicator(
                    strokeWidth: ShellMetrics.focusRingWidth,
                  ),
                ),
              ),
            ),
          },
        ),
        Divider(height: 1, thickness: 1, color: BarColors.border),
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: BarMetrics.popoverInset,
          ),
          child: PopoverRow(
            key: const Key('bell-view-all'),
            title: 'View all notifications',
            trailing: ShellIcon(
              ShellIcons.arrowRight,
              size: BarMetrics.iconSmall,
              color: BarColors.icon,
            ),
            onTap: () {
              onDone();
              router.go(RoutePaths.adminNotifications);
            },
          ),
        ),
      ],
    );
  }
}

/// The notices, under Today and Earlier.
class _List extends StatelessWidget {
  const _List({required this.notices, required this.onOpen});

  final List<AppNotification> notices;
  final ValueChanged<AppNotification> onOpen;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    bool today(AppNotification n) =>
        DateUtils.isSameDay(n.createdAt.toLocal(), now);
    final groups = [
      ('Today', notices.where(today).toList()),
      ('Earlier', notices.where((n) => !today(n)).toList()),
    ];
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.only(bottom: BarMetrics.popoverInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, items) in groups)
            if (items.isNotEmpty) ...[
              PopoverLabel(label),
              for (final (i, notice) in items.indexed)
                _BellRow(
                  notice: notice,
                  autofocus: i == 0 && label == groups.first.$1,
                  onTap: () => onOpen(notice),
                ),
            ],
        ],
      ),
    );
  }
}

class _BellRow extends StatelessWidget {
  const _BellRow({
    required this.notice,
    required this.onTap,
    this.autofocus = false,
  });

  final AppNotification notice;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final unread = !notice.isRead;
    final when = RelativeTime.ago(notice.createdAt);
    return PopoverRow(
      autofocus: autofocus && keyboardOpened(),
      title: notice.title,
      strong: unread,
      caption: notice.body,
      captionLines: 2,
      footnote: when,
      semanticLabel:
          '${unread ? 'Unread: ' : ''}${notice.title}. ${notice.body}. $when',
      leading: IconTile(iconForNotice(notice.type)),
      trailing: unread
          ? Container(
              width: BarMetrics.unreadDot,
              height: BarMetrics.unreadDot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BarColors.unreadDot,
              ),
            )
          : const SizedBox(width: BarMetrics.unreadDot),
      onTap: onTap,
    );
  }
}

/// What a notice is about, as one of the frame's icons.
String iconForNotice(NotificationType type) => switch (type) {
  NotificationType.reportSubmitted => ShellIcons.reportFiled,
  NotificationType.reportAcknowledged ||
  NotificationType.maintenanceCompleted => ShellIcons.done,
  NotificationType.workOrderAssigned => ShellIcons.workOrders,
  NotificationType.taskAssigned => ShellIcons.tasks,
  NotificationType.statusUpdate => ShellIcons.statusChange,
  NotificationType.workStarted => ShellIcons.workStarted,
  NotificationType.reviewRequested => ShellIcons.review,
  NotificationType.materialsRequested ||
  NotificationType.lowStockAlert => ShellIcons.inventory,
  NotificationType.accountRequested => ShellIcons.newAccount,
  NotificationType.toolReturnDue ||
  NotificationType.toolOverdue ||
  NotificationType.toolCheckoutPending => ShellIcons.overdue,
  NotificationType.toolRequestCancelled => ShellIcons.cancelled,
  // The repair workflow's notices (2026-12-05).
  NotificationType.workOnHold ||
  NotificationType.reworkRequested => ShellIcons.overdue,
  NotificationType.workResumed => ShellIcons.workStarted,
  NotificationType.repairConfirmed => ShellIcons.done,
  NotificationType.materialsReturned => ShellIcons.inventory,
  NotificationType.toolCheckoutRequested ||
  NotificationType.toolReturnRequested ||
  NotificationType.toolCheckoutConfirmed ||
  NotificationType.toolReturned => ShellIcons.tool,
};

/// No notices yet.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: BarMetrics.popoverPadding,
      vertical: BarMetrics.emptyPadding,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: BarMetrics.emptyIcon,
          height: BarMetrics.emptyIcon,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: BarColors.tile,
            shape: BoxShape.circle,
          ),
          child: ShellIcon(
            ShellIcons.noNotices,
            size: BarMetrics.icon,
            color: BarColors.icon,
          ),
        ),
        const SizedBox(height: BarMetrics.controlPadding),
        Text("You're all caught up", style: BarText.rowTitleStrong),
        const SizedBox(height: BarMetrics.iconGapTight),
        Text(
          'No notifications yet. New reports, work and requests will show '
          'here.',
          style: BarText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(BarMetrics.popoverPadding),
    child: Text(text, style: BarText.caption, textAlign: TextAlign.center),
  );
}
