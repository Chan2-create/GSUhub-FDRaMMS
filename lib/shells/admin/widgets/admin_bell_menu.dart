import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/themed_svg.dart';
import '../../../features/notifications/data/models/app_notification.dart';
import '../../../features/notifications/presentation/admin_notifications_screen.dart';
import '../../../features/notifications/presentation/notification_providers.dart';

/// The header's bell (2026-12-01): its numbered badge as before, and
/// pressed, a menu of the latest notifications, Mark all as read, and
/// View all, which opens the Notifications page.
class AdminBellMenu extends StatefulWidget {
  const AdminBellMenu({required this.unreadCount, super.key});

  final int unreadCount;

  /// How many notices the menu lists.
  static const int shown = 6;

  @override
  State<AdminBellMenu> createState() => _AdminBellMenuState();
}

class _AdminBellMenuState extends State<AdminBellMenu> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final unread = widget.unreadCount;
    return MenuAnchor(
      controller: _menu,
      alignmentOffset: const Offset(-320, 6),
      style: MenuStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        backgroundColor: WidgetStatePropertyAll(AppColors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(8),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            side: BorderSide(color: AppColors.border),
          ),
        ),
      ),
      menuChildren: [_BellPanel(onDone: _menu.close)],
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          IconButton(
            tooltip: unread == 0
                ? 'No unread notifications'
                : '$unread unread notification${unread == 1 ? '' : 's'}',
            onPressed: () => _menu.isOpen ? _menu.close() : _menu.open(),
            icon: SvgPicture.asset(
              colorMapper: themedSvgColors,
              'assets/icons/topbar_bell.svg',
              width: 16,
              height: 20,
              colorFilter: ColorFilter.mode(
                AppColors.textMuted,
                BlendMode.srcIn,
              ),
            ),
          ),
          // A number since 2026-11-26, as on the sidebar's items.
          if (unread > 0)
            Positioned(
              top: 2,
              right: 0,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.notificationBadge,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppColors.surface),
                  ),
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.badgeText.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BellPanel extends ConsumerWidget {
  const _BellPanel({required this.onDone});

  /// Closes the menu.
  final VoidCallback onDone;

  Future<void> _markAllRead(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(notificationActionsProvider).markAllRead();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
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

    return SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Notifications',
                    style: AppTextStyles.sectionTitle,
                  ),
                ),
                TextButton(
                  onPressed: anyUnread
                      ? () => _markAllRead(context, ref)
                      : null,
                  child: const Text('Mark all as read'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          switch (notices) {
            AsyncData(value: Success(:final value)) when value.isEmpty =>
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No notifications yet. New reports, work and requests will '
                  'show here.',
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            AsyncData(value: Success(:final value)) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final notice in value)
                  _BellRow(
                    notice: notice,
                    onTap: () {
                      onDone();
                      openAdminNotice(router, ref, notice);
                    },
                  ),
              ],
            ),
            AsyncData(value: Error()) || AsyncError() => Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load notifications. Check the connection and '
                'open the bell again.',
                style: AppTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          },
          const Divider(height: 1),
          TextButton(
            key: const Key('bell-view-all'),
            onPressed: () {
              onDone();
              router.go(RoutePaths.adminNotifications);
            },
            child: const Text('View all'),
          ),
        ],
      ),
    );
  }
}

class _BellRow extends StatelessWidget {
  const _BellRow({required this.notice, required this.onTap});

  final AppNotification notice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !notice.isRead;
    return Semantics(
      button: true,
      label:
          '${unread ? 'Unread: ' : ''}${notice.title}. ${notice.body}. '
          '${RelativeTime.ago(notice.createdAt)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: unread
                        ? AppColors.notificationAccent
                        : Colors.transparent,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.title,
                      style: AppTextStyles.tableCellStrong.copyWith(
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      notice.body,
                      style: AppTextStyles.tableCellCaption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      RelativeTime.ago(notice.createdAt),
                      style: AppTextStyles.tableCellCaption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
