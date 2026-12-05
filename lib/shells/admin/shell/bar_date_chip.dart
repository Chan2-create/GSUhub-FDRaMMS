import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/shell_tokens.dart';
import '../../../core/widgets/motion.dart';
import 'bar_controls.dart';
import 'shell_icon.dart';

/// Today's date (2026-12-04): quiet, a calendar icon and "Thu, Dec 4" with
/// no edge until the pointer is over it. Pressed, a month calendar opens
/// under it, today marked, to look up a day of the week; it changes
/// nothing. Where the bar is short of room, the icon alone, with the
/// whole date in its tooltip.
class BarDateChip extends StatelessWidget {
  const BarDateChip({this.iconOnly = false, this.today, super.key});

  final bool iconOnly;

  /// For tests; the clock's day otherwise.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final now = today ?? DateTime.now();
    final whole = DateFormat('EEEE, MMMM d, y').format(now);
    return BarPopover(
      width: BarMetrics.calendarPanelWidth,
      edge: PopoverEdge.start,
      panel: (context, close) => _CalendarPanel(today: now),
      builder: (context, open, toggle) => iconOnly
          ? BarIconButton(
              icon: ShellIcons.calendar,
              tooltip: 'Today is $whole',
              open: open,
              onPressed: toggle,
            )
          : Tooltip(
              message: 'Show the calendar',
              child: Semantics(
                button: true,
                expanded: open,
                label: 'Today is $whole',
                // Excluding the chip's text excludes its InkWell's action
                // too (2026-12-04).
                onTap: toggle,
                excludeSemantics: true,
                child: BarPressable(
                  onPressed: toggle,
                  builder: (context, hovered, focused) => AnimatedContainer(
                    duration: motionDuration(
                      context,
                      ShellMetrics.stateDuration,
                    ),
                    height: BarMetrics.control,
                    padding: const EdgeInsets.symmetric(
                      horizontal: BarMetrics.controlPadding,
                    ),
                    decoration: BoxDecoration(
                      color: open
                          ? BarColors.pressed
                          : hovered
                          ? BarColors.hover
                          : Colors.transparent,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(BarMetrics.controlRadius),
                      ),
                    ),
                    foregroundDecoration: focusRing(
                      focused: focused,
                      radius: BarMetrics.controlRadius,
                      color: BarColors.focusRing,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ShellIcon(
                          ShellIcons.calendar,
                          size: barControlIcon(context),
                          color: hovered || open
                              ? BarColors.iconActive
                              : BarColors.icon,
                        ),
                        const SizedBox(width: BarMetrics.iconGap),
                        Text(
                          DateFormat('EEE, MMM d').format(now),
                          style: BarText.hint.copyWith(
                            color: hovered || open
                                ? BarColors.iconActive
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// A month at a time: its name and arrows to the months either side,
/// the days of the week, and the days, today filled.
class _CalendarPanel extends StatefulWidget {
  const _CalendarPanel({required this.today});

  final DateTime today;

  @override
  State<_CalendarPanel> createState() => _CalendarPanelState();
}

class _CalendarPanelState extends State<_CalendarPanel> {
  late DateTime _month = DateTime(widget.today.year, widget.today.month);

  bool get _onToday =>
      _month.year == widget.today.year && _month.month == widget.today.month;

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final first = _month;
    // Weeks start on Sunday.
    final lead = first.weekday % DateTime.daysPerWeek;
    final start = first.subtract(Duration(days: lead));
    final weeks =
        ((lead + DateUtils.getDaysInMonth(first.year, first.month)) /
                DateTime.daysPerWeek)
            .ceil();
    final weekdays = [
      for (var i = 0; i < DateTime.daysPerWeek; i++)
        DateFormat('EEEEE').format(start.add(Duration(days: i))),
    ];

    return Padding(
      padding: const EdgeInsets.all(BarMetrics.popoverPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    DateFormat('MMMM y').format(first),
                    style: BarText.panelTitle,
                  ),
                ),
              ),
              BarIconButton(
                icon: ShellIcons.chevronLeft,
                tooltip: 'Previous month',
                onPressed: () => _shift(-1),
              ),
              BarIconButton(
                icon: ShellIcons.expand,
                tooltip: 'Next month',
                onPressed: () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: BarMetrics.gap),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final day in weekdays)
                  Expanded(
                    child: SizedBox(
                      height: BarMetrics.row - BarMetrics.gap,
                      child: Center(child: Text(day, style: BarText.group)),
                    ),
                  ),
              ],
            ),
          ),
          for (var week = 0; week < weeks; week++)
            Row(
              children: [
                for (var i = 0; i < DateTime.daysPerWeek; i++)
                  Expanded(
                    child: _Day(
                      date: start.add(
                        Duration(days: week * DateTime.daysPerWeek + i),
                      ),
                      month: first.month,
                      today: today,
                    ),
                  ),
              ],
            ),
          const PopoverDivider(),
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('EEEE, MMMM d').format(today),
                  style: BarText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              PopoverTextButton(
                label: 'Today',
                onPressed: _onToday
                    ? null
                    : () => setState(
                        () => _month = DateTime(today.year, today.month),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.date, required this.month, required this.today});

  final DateTime date;
  final int month;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(date, today);
    final inMonth = date.month == month;
    final style = BarText.control.copyWith(
      fontSize: BarText.caption.fontSize,
      fontWeight: isToday ? FontWeight.w600 : null,
      color: isToday
          ? BarColors.accentInk
          : inMonth
          ? null
          : BarText.footnote.color,
    );
    return Semantics(
      label: DateFormat('EEEE, MMMM d').format(date),
      selected: isToday,
      excludeSemantics: true,
      child: SizedBox(
        height: BarMetrics.day,
        child: Center(
          child: Container(
            width: BarMetrics.day - BarMetrics.iconGapTight,
            height: BarMetrics.day - BarMetrics.iconGapTight,
            alignment: Alignment.center,
            decoration: isToday
                ? BoxDecoration(
                    color: BarColors.accentFill,
                    shape: BoxShape.circle,
                  )
                : null,
            child: Text('${date.day}', style: style),
          ),
        ),
      ),
    );
  }
}
