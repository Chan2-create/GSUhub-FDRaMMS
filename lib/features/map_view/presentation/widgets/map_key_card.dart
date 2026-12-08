import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/enums/priority_level.dart';
import '../../../../core/theme/brand_colors.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/widgets/motion.dart';
import '../report_map_providers.dart';
import 'priority_pin.dart';

/// The campus map's key (2026-12-08), floating in the map's top-right
/// corner: one row per priority with its colour, letter and name, and a
/// Building row, each with a checkbox that shows or hides those pins at
/// once; what a hollow pin means; and how many reports fall outside the
/// campus map, where the map cannot be moved to show them.
///
/// The checkboxes filter the map's pins only — not the Damage Reports
/// filters, and not the list beside the map. The choice lasts for the
/// session ([mapPinFilterProvider]).
///
/// A press anywhere on the card stays on the card: it neither moves the
/// map nor changes which pin is selected.
class MapKeyCard extends ConsumerWidget {
  const MapKeyCard({
    required this.buildingMarker,
    required this.outsideCampus,
    required this.openByDefault,
    super.key,
  });

  /// The map's own building pin, drawn small beside "Building".
  final Widget buildingMarker;

  /// Reports with a geo-tag outside the campus outline.
  final int outsideCampus;

  /// Whether the key starts open, until the administrator opens or closes
  /// it: closed where the map is short and the key would cover it.
  final bool openByDefault;

  static const double width = 224;

  /// Each row's height: the 48 px a control needs to be easy to press, as
  /// drawn on the console's nine-tenths scale.
  static const double rowHeight = 48 / ShellMetrics.consoleScale;

  static const List<PriorityLevel> _order = [
    PriorityLevel.critical,
    PriorityLevel.high,
    PriorityLevel.medium,
    PriorityLevel.low,
  ];

  /// From this map height the key starts open; on a shorter map it would
  /// cover most of it, so it starts closed.
  static const double openFromHeight = 400;

  /// Whether the key starts open on a map of [mapSize].
  static bool opensOn(Size mapSize) => mapSize.height >= openFromHeight;

  /// Whether the key is open on a map of [mapSize], given [filter].
  static bool isOpen(MapPinFilter filter, Size mapSize) =>
      filter.keyOpen ?? opensOn(mapSize);

  /// Padding for fitting the campus into a map of [mapSize]: clear of the
  /// zoom controls along the top and, while it is open and the map is
  /// wide enough to spare the room, of the key on the right.
  static EdgeInsets fitPadding(Size mapSize, {required bool keyOpen}) {
    const edge = 40.0;
    final clearKey = keyOpen && mapSize.width >= 640;
    return EdgeInsets.fromLTRB(edge, 76, clearKey ? width + 36 : edge, edge);
  }

  /// "1 report is outside the campus map", "3 reports are …".
  static String outsideNote(int count) => count == 1
      ? '1 report is outside the campus map'
      : '$count reports are outside the campus map';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(mapPinFilterProvider);
    final controller = ref.read(mapPinFilterProvider.notifier);
    final open = filter.keyOpen ?? openByDefault;

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KeyHeader(open: open, onToggle: () => controller.setKeyOpen(!open)),
        AnimatedSize(
          duration: motionDuration(context, AppMotion.base),
          curve: AppMotion.move,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Divider(height: 1, color: AppColors.borderSubtle),
                    for (final level in _order)
                      _KeyCheckRow(
                        key: ValueKey('map-key-${level.name}'),
                        marker: PriorityPinDot(level: level),
                        label: level.title,
                        checked: filter.priorities.contains(level),
                        onChanged: () => controller.togglePriority(level),
                      ),
                    _KeyCheckRow(
                      key: const ValueKey('map-key-building'),
                      marker: SizedBox.square(
                        dimension: 22,
                        child: FittedBox(child: buildingMarker),
                      ),
                      label: 'Building',
                      checked: filter.buildings,
                      onChanged: controller.toggleBuildings,
                    ),
                    Divider(height: 1, color: AppColors.borderSubtle),
                    const _HollowNote(),
                    if (outsideCampus > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 12, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                outsideNote(outsideCampus),
                                style: AppType.label.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );

    // Opaque to the pointer: a click, drag or wheel turn on the card never
    // reaches the map below it.
    return Listener(
      behavior: HitTestBehavior.opaque,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        onPanStart: (_) {},
        child: Semantics(
          container: true,
          label: 'Map key',
          explicitChildNodes: true,
          // The console's floating surface: a hairline and its overlay
          // shadow, as the zoom controls beside it.
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: DashShadows.overlay,
            ),
            child: Material(
              key: const ValueKey('map-key'),
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(width: width, child: body),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyHeader extends StatelessWidget {
  const _KeyHeader({required this.open, required this.onToggle});

  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final action = open ? 'Hide the map key' : 'Show the map key';
    return Tooltip(
      message: action,
      child: Semantics(
        button: true,
        expanded: open,
        label: 'Map key. $action',
        excludeSemantics: true,
        child: InkWell(
          onTap: onToggle,
          child: SizedBox(
            height: MapKeyCard.rowHeight,
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.layers_outlined,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Map key',
                      style: AppType.label.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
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

/// A row of the key: checkbox, marker, name. The whole row toggles; the
/// checkbox alone takes keyboard focus, so Tab stops once per row.
class _KeyCheckRow extends StatelessWidget {
  const _KeyCheckRow({
    required this.marker,
    required this.label,
    required this.checked,
    required this.onChanged,
    super.key,
  });

  final Widget marker;
  final String label;
  final bool checked;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onChanged,
      canRequestFocus: false,
      child: SizedBox(
        height: MapKeyCard.rowHeight,
        child: Row(
          children: [
            const SizedBox(width: 2),
            Checkbox(
              value: checked,
              onChanged: (_) => onChanged(),
              activeColor: BrandColors.navy800,
              checkColor: BrandColors.white,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              semanticLabel: 'Show $label pins',
            ),
            marker,
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AppType.bodySmall.copyWith(color: AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// What a hollow pin means. Not a filter: it says how a pin is drawn.
class _HollowNote extends StatelessWidget {
  const _HollowNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
    child: Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: BrandColors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.textSecondary, width: 2.5),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Unconfirmed priority (hollow pin)',
            style: AppType.label.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    ),
  );
}
