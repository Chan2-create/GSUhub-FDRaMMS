import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../../inventory/presentation/desktop/inventory_desk_parts.dart';

/// The pieces every Settings tab is built from (2026-11-14), so the tabs
/// read as one page: the same save bar in the same place, the same
/// groups, the same notes.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// each tab's settings sit in a [SettingsCard], the Dashboard's card with
/// its whole explanation; the save bar, the groups and the notes use the
/// Dashboard's type and tones; and [SettingsFormTheme] gives the fields,
/// switches and chips inside the console's controls. What each piece says
/// and does is unchanged.

const double _px = 1 / ShellMetrics.consoleScale;

/// Where a tab's settings stand against what is saved.
enum SettingsSaveState {
  /// Edits on the page that are not saved.
  unsaved,

  /// The page shows what is saved.
  saved,

  /// Nothing has been saved yet: the built-in defaults are in use.
  defaults,
}

/// One Settings card: the Dashboard's card, its title and the whole of
/// its explanation (a rule's description is not cut short), an optional
/// glyph before them and one thing at the right, then the settings.
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    required this.title,
    required this.child,
    super.key,
    this.subtitle,
    this.trailing,
    this.leading,
    this.dividerUnderHeader = true,
    this.contentPadding,
  });

  final String title;
  final String? subtitle;

  /// The header's one thing at the right: when it was saved.
  final Widget? trailing;

  /// A glyph before the title ([SettingsCardIcon]).
  final Widget? leading;
  final bool dividerUnderHeader;
  final EdgeInsetsGeometry? contentPadding;
  final Widget child;

  static const double _pad = DashMetrics.cardPadding;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final leading = this.leading;
    final trailing = this.trailing;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: DashText.sectionTitle),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: DashMetrics.headerGap),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            // Secondary, not muted: these explain rules, and are read.
            child: Text(
              subtitle,
              style: DashText.caption.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ],
    );
    final titled = leading == null
        ? heading
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              leading,
              const SizedBox(width: 12),
              Flexible(child: heading),
            ],
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius),
        border: Border.all(color: DashColors.outline),
        boxShadow: DashShadows.rest,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DashMetrics.cardRadius - 1),
        // The tiles inside paint on a Material of their own.
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  _pad,
                  _pad,
                  _pad,
                  dividerUnderHeader ? _pad - DashMetrics.headerGap : 0,
                ),
                child: trailing == null
                    ? Align(alignment: Alignment.centerLeft, child: titled)
                    : LayoutBuilder(
                        // The trailing thing beside the title while the
                        // card is wide; under it on a narrow one.
                        builder: (context, constraints) =>
                            constraints.maxWidth >= 560
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: titled,
                                    ),
                                  ),
                                  const SizedBox(width: DashMetrics.bodyGap),
                                  trailing,
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  titled,
                                  const SizedBox(
                                    height: DashMetrics.headerGap * 2,
                                  ),
                                  trailing,
                                ],
                              ),
                      ),
              ),
              if (dividerUnderHeader)
                Divider(height: 1, thickness: 1, color: DashColors.divider),
              Padding(
                padding:
                    contentPadding ??
                    EdgeInsets.fromLTRB(
                      _pad,
                      dividerUnderHeader ? _pad : DashMetrics.bodyGap,
                      _pad,
                      _pad,
                    ),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card's glyph: navy on navy's lightest step, as the Dashboard marks a
/// row.
class SettingsCardIcon extends StatelessWidget {
  const SettingsCardIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 36 * _px,
      height: 36 * _px,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DashColors.filterSelected,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
      ),
      child: Icon(icon, size: 18 * _px, color: AppColors.primary),
    ),
  );
}

/// "Last saved 3 Dec 2026, 4:10 PM": when a card's settings were saved, at
/// its right.
class SettingsSavedLine extends StatelessWidget {
  const SettingsSavedLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: DashText.meta.copyWith(color: DashColors.toneInk(DashTone.ended)),
  );
}

/// The foot of a Settings tab: where the settings stand, then Discard
/// changes and Save changes, the same on every tab. Each tab used to end
/// with its own wording and its own button name.
class SettingsSaveBar extends StatelessWidget {
  const SettingsSaveBar({
    required this.state,
    required this.canDiscard,
    required this.onDiscard,
    required this.canSave,
    required this.onSave,
    required this.saving,
    super.key,
    this.unsavedNote,
  });

  final SettingsSaveState state;

  /// What the unsaved edits do not yet affect, after "Unsaved changes."
  final String? unsavedNote;

  final bool canDiscard;
  final VoidCallback onDiscard;
  final bool canSave;
  final VoidCallback onSave;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final (icon, tone, text) = switch (state) {
      SettingsSaveState.unsaved => (
        Icons.edit_outlined,
        DashTone.waiting,
        ['Unsaved changes.', ?unsavedNote].join(' '),
      ),
      SettingsSaveState.saved => (
        Icons.check_circle_outline,
        DashTone.done,
        'All changes saved.',
      ),
      SettingsSaveState.defaults => (
        Icons.info_outline,
        DashTone.ended,
        'The defaults are in use until you save.',
      ),
    };
    final ink = DashColors.toneInk(tone);

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: state == SettingsSaveState.unsaved
              ? DashColors.toneFill(DashTone.waiting)
              : DashColors.track,
          borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 10,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: ink),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    style: DashText.caption.copyWith(
                      color: state == SettingsSaveState.unsaved
                          ? ink
                          : AppColors.textSecondary,
                      fontWeight: state == SettingsSaveState.unsaved
                          ? FontWeight.w600
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            // A Wrap, so the two buttons stack in a narrow window.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: canDiscard ? onDiscard : null,
                  style: reportsDeskToolbarButtonStyle(),
                  child: const Text('Discard changes'),
                ),
                FilledButton(
                  onPressed: canSave ? onSave : null,
                  style: inventoryPrimaryButtonStyle(),
                  child: Text(saving ? 'Saving…' : 'Save changes'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A named group of controls inside a tab, with a line saying what they
/// are for.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    required this.title,
    required this.child,
    super.key,
    this.description,
  });

  final String title;
  final String? description;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: DashText.body.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      if (description case final text?) ...[
        const SizedBox(height: 2),
        Text(
          text,
          style: DashText.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
      const SizedBox(height: 12),
      child,
    ],
  );
}

/// A tinted note inside a tab.
class SettingsNotice extends StatelessWidget {
  const SettingsNotice(
    this.message, {
    super.key,
    this.messageStyle,
    this.tone = DashTone.active,
  });

  final String message;
  final TextStyle? messageStyle;

  /// Navy for a note; amber for something that does not work yet.
  final DashTone tone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: DashColors.toneFill(tone),
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: DashColors.toneInk(tone)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style:
                  messageStyle ??
                  DashText.caption.copyWith(color: DashColors.toneInk(tone)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The console's controls for what is inside the Settings tabs: filled
/// fields with the Damage Reports search's corners and focus ring, navy
/// switches, ticks, radios and sliders, and quiet chips. A theme, so every
/// tab's fields change together without each being restyled.
class SettingsFormTheme extends StatelessWidget {
  const SettingsFormTheme({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(ReportsDeskMetrics.controlRadius);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: color, width: width),
        );
    final danger = DashColors.toneInk(DashTone.danger);
    WidgetStateProperty<Color?> navyWhen(Set<WidgetState> on) =>
        WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? null
              : states.any(on.contains)
              ? AppColors.primaryFill
              : null,
        );

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: DashColors.surface,
          labelStyle: DashText.body.copyWith(color: AppColors.textSecondary),
          floatingLabelStyle: DashText.caption.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
          ),
          hintStyle: DashText.body.copyWith(
            color: DashColors.toneInk(DashTone.ended),
          ),
          helperStyle: DashText.meta.copyWith(
            color: DashColors.toneInk(DashTone.ended),
          ),
          border: border(DashColors.outline),
          enabledBorder: border(DashColors.outline),
          disabledBorder: border(DashColors.divider),
          focusedBorder: border(DashColors.focusRing, 1.5),
          errorBorder: border(danger),
          focusedErrorBorder: border(danger, 1.5),
        ),
        switchTheme: SwitchThemeData(
          trackColor: navyWhen({WidgetState.selected}),
          trackOutlineColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.transparent
                : null,
          ),
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: navyWhen({WidgetState.selected}),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        radioTheme: RadioThemeData(fillColor: navyWhen({WidgetState.selected})),
        sliderTheme: theme.sliderTheme.copyWith(
          activeTrackColor: AppColors.primaryFill,
          thumbColor: AppColors.primaryFill,
          inactiveTrackColor: DashColors.trackEmpty,
          valueIndicatorColor: AppColors.primaryFill,
        ),
        chipTheme: theme.chipTheme.copyWith(
          backgroundColor: DashColors.track,
          side: BorderSide(color: DashColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          labelStyle: DashText.body.copyWith(color: AppColors.textPrimary),
          deleteIconColor: DashColors.toneInk(DashTone.ended),
          iconTheme: IconThemeData(color: AppColors.primary, size: 18),
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          titleTextStyle: DashText.body.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
          subtitleTextStyle: DashText.caption,
        ),
        textButtonTheme: TextButtonThemeData(
          style: inventoryQuietButtonStyle(),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: reportsDeskToolbarButtonStyle(),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: inventoryPrimaryButtonStyle(),
        ),
      ),
      child: child,
    );
  }
}

/// Tells a tab's owner, once the frame is done, whether the tab has
/// unsaved edits: the Settings page marks that tab with a dot.
mixin ReportsUnsaved<T extends StatefulWidget> on State<T> {
  bool? _reported;

  /// Called from `build` with whether there are unsaved edits now.
  void reportUnsaved(ValueChanged<bool>? listener, {required bool unsaved}) {
    if (listener == null || _reported == unsaved) return;
    _reported = unsaved;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) listener(unsaved);
    });
  }
}
