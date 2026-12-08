import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/enums/account_status.dart';
import '../../../../core/enums/personnel_availability.dart';
import '../../../../core/enums/user_role.dart';
import '../../../../core/theme/mobile_theme_choice.dart';
import '../../../../core/utils/initials.dart';
import '../../../../core/widgets/feedback_states.dart';
import '../../data/models/app_user.dart';

/// A person's own profile, drawn the same on the phone and in the console
/// (2026-11-13): a header with their initials, name and role, then what
/// the account holds, in sections.
///
/// Only what `users` keeps is shown. There is no photo, no assigned
/// building or room and no self-editing in the system (the manuscript
/// gives account management to the GSU administrator, §1.5), so the
/// avatar is the person's initials and the page ends with who to ask for
/// a change rather than an Edit button.

/// The top of a profile: a band in the brand's indigo, the person's
/// initials on gold, their name, email, role and whether the account is
/// active.
class ProfileHeaderCard extends StatelessWidget {
  const ProfileHeaderCard({required this.person, super.key});

  final AppUser person;

  static const double _band = 84;
  static const double _avatar = 88;

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      children: [
        SizedBox(
          height: _band + _avatar / 2,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _band,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.sidebarBackground, AppColors.primary],
                    ),
                    border: const Border(
                      bottom: BorderSide(color: AppColors.accentGold, width: 3),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: _band - _avatar / 2,
                child: Semantics(
                  label: 'Initials of ${person.fullName}',
                  excludeSemantics: true,
                  child: Container(
                    width: _avatar,
                    height: _avatar,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.accentGold,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.surface, width: 4),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      initialsOf(person.fullName),
                      style: AppTextStyles.avatarInitials.copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppColors.sidebarBackground,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  person.fullName,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.pageTitle.copyWith(fontSize: 22),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                person.email,
                textAlign: TextAlign.center,
                style: AppType.bodySmall,
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(
                    icon: Icons.badge_rounded,
                    label: person.role.profileLabel,
                    background: AppColors.surfaceSunken,
                    foreground: AppColors.primary,
                  ),
                  _statusPill(person.accountStatus),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  static Widget _statusPill(AccountStatus status) => switch (status) {
    AccountStatus.active => _Pill(
      icon: Icons.check_circle_outline_rounded,
      label: 'Active account',
      background: AppColors.statusResolvedBackground,
      foreground: AppColors.statusResolvedForeground,
    ),
    AccountStatus.pending => _Pill(
      icon: Icons.hourglass_empty_rounded,
      label: 'Awaiting approval',
      background: AppColors.surfaceSunken,
      foreground: AppColors.textSecondary,
    ),
    AccountStatus.inactive => _Pill(
      icon: Icons.block_rounded,
      label: 'Inactive account',
      background: AppColors.statusPendingBackground,
      foreground: AppColors.statusPendingForeground,
    ),
  };
}

/// What the account holds, in sections: how to reach the person, the
/// account itself, and for maintenance personnel their work.
class ProfileSections extends ConsumerWidget {
  const ProfileSections({
    required this.person,
    super.key,
    this.showThemeChoice = false,
  });

  final AppUser person;

  /// The phone apps' Light / Dark / System picker (2026-12-07): on the
  /// phones only. The console has its own, in the account menu.
  final bool showThemeChoice;

  static final _joined = DateFormat('MMMM d, y');

  static const String _none = 'Not on file';

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      _Section(
        title: 'Contact',
        rows: [
          _Row(Icons.mail_outline_rounded, 'Email', person.email),
          _Row(
            Icons.phone_rounded,
            'Contact number',
            person.contactNumber ?? _none,
            faint: person.contactNumber == null,
          ),
          _Row(
            Icons.apartment_rounded,
            'Department',
            person.department ?? _none,
            faint: person.department == null,
          ),
        ],
      ),
      if (person.role == UserRole.maintenancePersonnel) ...[
        const SizedBox(height: 12),
        _Section(
          title: 'Work',
          rows: [
            _Row(
              Icons.handyman_rounded,
              'Specialization',
              person.specialization?.label ?? 'Not set',
              faint: person.specialization == null,
            ),
            _Row(
              Icons.event_available_rounded,
              'Availability',
              switch (person.availability) {
                PersonnelAvailability.available => 'Available',
                PersonnelAvailability.busy => 'Busy',
                PersonnelAvailability.onLeave => 'On leave',
                null => 'Not set',
              },
              faint: person.availability == null,
            ),
            // The count is of open work orders, whatever the field is
            // called (docs/data_dictionary.md).
            _Row(
              Icons.assignment_rounded,
              'Open work orders',
              person.activeTaskCount == 1
                  ? '1 work order'
                  : '${person.activeTaskCount} work orders',
            ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      _Section(
        title: 'Account',
        rows: [
          _Row(Icons.badge_rounded, 'Role', person.role.profileLabel),
          _Row(
            Icons.verified_user_rounded,
            'Status',
            switch (person.accountStatus) {
              AccountStatus.active => 'Active',
              AccountStatus.pending => 'Awaiting approval',
              AccountStatus.inactive => 'Inactive',
            },
          ),
          _Row(
            Icons.event_rounded,
            'Member since',
            _joined.format(person.createdAt.toLocal()),
          ),
        ],
      ),
      if (showThemeChoice) ...[
        const SizedBox(height: 12),
        const PhoneThemeCard(),
      ],
      const SizedBox(height: 12),
      // Nobody edits their own account here. An administrator is the one
      // who can change it, so theirs says where rather than who to ask.
      _Note(
        person.role == UserRole.admin
            ? 'Account details are kept in User Accounts, where an '
                  'administrator changes a name, department or contact '
                  'number.'
            : 'Your account is kept by the General Services Unit. To '
                  'change your name, department or contact number, ask '
                  'the GSU office.',
      ),
    ],
  );
}

/// One line of a section: what it is, and its value.
class _Row {
  const _Row(this.icon, this.label, this.value, {this.faint = false});

  final IconData icon;
  final String label;
  final String value;

  /// Drawn lighter: the account does not hold this.
  final bool faint;
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<_Row> rows;

  @override
  Widget build(BuildContext context) => _Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(title, style: AppType.subtitle)),
          const SizedBox(height: 6),
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) Divider(height: 1, color: AppColors.borderSubtle),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSunken,
                      borderRadius: AppRadius.large,
                    ),
                    child: Icon(row.icon, size: 20, color: AppColors.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row.label.toUpperCase(), style: AppType.caps),
                        const SizedBox(height: 2),
                        Text(
                          row.value,
                          style: row.faint
                              ? AppTextStyles.fieldValue.copyWith(
                                  color: AppColors.textMuted,
                                )
                              : AppTextStyles.fieldValue,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      InlineNotice(message: text, tone: NoticeTone.neutral);
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
    decoration: BoxDecoration(color: background, borderRadius: AppRadius.pill),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: foreground),
        const SizedBox(width: 6),
        // May wrap inside the pill on a narrow phone rather than run past
        // its edge (the larger text of 2026-11-25).
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            style: AppType.bodySmall.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The profile's white card: a hairline border and a soft shadow.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: AppRadius.xLarge,
      border: Border.all(color: AppColors.border),
      boxShadow: AppShadows.resting,
    ),
    child: child,
  );
}

/// The phone apps' theme: Light, Dark or System (Objective 7, Phase 1).
/// On the Utility app's Profile, and the faculty app's Settings
/// (2026-12-08), titled [title].
class PhoneThemeCard extends ConsumerWidget {
  const PhoneThemeCard({super.key, this.title = 'Settings'});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeChoice = ref.watch(mobileThemeChoiceProvider);

    return _Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: AppType.subtitle),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSunken,
                      borderRadius: AppRadius.large,
                    ),
                    child: Icon(
                      Icons.palette_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('THEME', style: AppType.caps),
                        const SizedBox(height: 8),
                        SegmentedButton<MobileThemeChoice>(
                          segments: [
                            ButtonSegment(
                              value: MobileThemeChoice.light,
                              icon: Icon(
                                MobileThemeChoice.light.icon,
                                size: 16,
                              ),
                              label: Text(MobileThemeChoice.light.label),
                            ),
                            ButtonSegment(
                              value: MobileThemeChoice.dark,
                              icon: Icon(MobileThemeChoice.dark.icon, size: 16),
                              label: Text(MobileThemeChoice.dark.label),
                            ),
                            ButtonSegment(
                              value: MobileThemeChoice.system,
                              icon: Icon(
                                MobileThemeChoice.system.icon,
                                size: 16,
                              ),
                              label: Text(MobileThemeChoice.system.label),
                            ),
                          ],
                          selected: {themeChoice},
                          onSelectionChanged: (selected) {
                            if (selected.isNotEmpty) {
                              ref
                                  .read(mobileThemeChoiceProvider.notifier)
                                  .choose(selected.first);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
