import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/breakpoints.dart';
import '../../../core/data/geo_coordinates.dart';
import '../../../core/di/repository_providers.dart';
import '../../../core/enums/item_condition.dart';
import '../../../core/errors/failures.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/confirm_delete_dialog.dart';
import '../../../shells/admin/dashboard/dashboard_card.dart';
import '../../../shells/admin/dashboard/kpi_tile.dart';
import '../../../shells/admin/dashboard/status_chip.dart';
import '../../../shells/admin/shell/bar_controls.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_reveal.dart';
import '../../damage_reports/presentation/desktop/reports_desktop_tokens.dart';
import '../../inventory/presentation/desktop/inventory_desk_parts.dart';
import '../../inventory/presentation/inventory_controller.dart';
import '../../inventory/presentation/widgets/inventory_widgets.dart';
import '../../map_view/presentation/widgets/geo_tag_map.dart';
import '../../qr_codes/presentation/qr_label.dart';
import '../../qr_codes/presentation/qr_label_actions.dart';
import '../data/models/asset.dart';
import '../data/models/building.dart';
import '../data/models/facility.dart';
import '../data/models/facility_draft.dart';
import 'facility_directory.dart';
import 'maintenance_history.dart';

const double _px = 1 / ShellMetrics.consoleScale;

/// Every room, inactive ones included, by building then room.
final facilitiesProvider = StreamProvider.autoDispose<Result<List<Facility>>>(
  (ref) => ref.watch(facilityRepositoryProvider).watchFacilities(),
);

/// Every piece of equipment, inactive included.
final assetsProvider = StreamProvider.autoDispose<Result<List<Asset>>>(
  (ref) => ref.watch(facilityRepositoryProvider).watchAssets(),
);

/// Facilities & Equipment (Objective 6.C, Chris's decision 2026-10-13):
/// the rooms reports are filed against and the equipment in them, each
/// with the code on its sticker, and those stickers printed.
///
/// **2026-11-26:** the buildings are kept here too, each with its pin on
/// the map; a room is added to one, on a floor, with a pin of its own if
/// wanted. The report form lists them as entered here, and the Damage
/// Reports map draws the buildings' pins. Nothing is entered for the
/// administrator: the campus's buildings and rooms are theirs to add.
///
/// **Redesigned 2026-12-05** in the Dashboard's and Damage Reports' look:
/// the header with Print all labels, four key numbers as a strip, then
/// the buildings, the rooms and the equipment, each a Dashboard card with
/// the console's table; the rooms and the equipment can be searched,
/// narrowed and paged. The dialogs, the stickers and every action are
/// unchanged.
class FacilitiesScreen extends ConsumerWidget {
  const FacilitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facilities = ref.watch(facilitiesProvider);
    final assets = ref.watch(assetsProvider);
    final buildingsValue = ref.watch(buildingsProvider);
    final buildings = switch (buildingsValue) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Building>[],
    };
    // The live database without the buildings migration (2026-11-26):
    // said plainly, and nothing offered that would fail the same way.
    final notUpdated = switch (buildingsValue) {
      AsyncData(value: Error(failure: DatabaseUpdateFailure())) => true,
      _ => false,
    };
    final rooms = switch (facilities) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Facility>[],
    };
    final equipment = switch (assets) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Asset>[],
    };

    return SingleChildScrollView(
      padding: EdgeInsets.all(Breakpoints.gutter(context)),
      child: TooltipTheme(
        data: TooltipTheme.of(context).copyWith(
          textStyle: DashText.caption.copyWith(color: AppColors.textOnDark),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The sections come in one after another on a desktop, as on
            // Damage Reports; on a phone, as they are.
            final animate = constraints.maxWidth >= Breakpoints.compact;
            Widget reveal(int index, Widget child) => animate
                ? ReportsDesktopReveal(staggerIndex: index, child: child)
                : child;
            const gap = SizedBox(height: DashMetrics.gutter);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                reveal(0, _Header(rooms: rooms, equipment: equipment)),
                gap,
                reveal(
                  1,
                  _Kpis(
                    buildings: buildingsValue,
                    rooms: facilities,
                    equipment: assets,
                  ),
                ),
                const SizedBox(height: DashMetrics.gutter + 8 * _px),
                reveal(
                  2,
                  _BuildingsCard(
                    value: buildingsValue,
                    notUpdated: notUpdated,
                    rooms: rooms,
                  ),
                ),
                gap,
                reveal(
                  3,
                  _RoomsCard(
                    value: facilities,
                    buildings: buildings,
                    equipment: equipment,
                  ),
                ),
                gap,
                reveal(4, _EquipmentCard(value: assets, rooms: rooms)),
              ],
            );
          },
        ),
      ),
    );
  }
}

// --- header and key numbers -----------------------------------------------

class _Header extends ConsumerWidget {
  const _Header({required this.rooms, required this.equipment});

  final List<Facility> rooms;
  final List<Asset> equipment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomsById = {for (final room in rooms) room.id: room};
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: ReportsDeskMetrics.sectionGap,
      runSpacing: ReportsDeskMetrics.toolbarGap * 2,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Facilities & Equipment',
                  style: DashText.pageTitle,
                ),
              ),
              const SizedBox(height: DashMetrics.headerGap),
              Text(
                'The buildings and rooms reports are filed against, the '
                'equipment in them, and the codes on their stickers.',
                style: DashText.body,
              ),
            ],
          ),
        ),
        Tooltip(
          message:
              'One sheet with the sticker of every active room and '
              'piece of equipment',
          waitDuration: const Duration(milliseconds: 500),
          child: OutlinedButton.icon(
            onPressed: () => downloadQrLabels(
              context,
              ref,
              labels: [
                for (final room in rooms)
                  if (room.isActive) QrLabel.facility(room),
                for (final asset in equipment)
                  if (asset.isActive)
                    QrLabel.asset(asset, room: roomsById[asset.facilityId]),
              ],
              fileName: 'gsuhub-room-and-equipment-labels.pdf',
            ),
            style: reportsDeskToolbarButtonStyle(),
            icon: Icon(
              Icons.print_outlined,
              size: 18,
              color: AppColors.textPrimary,
            ),
            label: const Text('Print all labels'),
          ),
        ),
      ],
    );
  }
}

/// How many buildings, rooms and pieces of equipment, and how much of the
/// equipment is worn.
class _Kpis extends StatelessWidget {
  const _Kpis({
    required this.buildings,
    required this.rooms,
    required this.equipment,
  });

  final AsyncValue<Result<List<Building>>> buildings;
  final AsyncValue<Result<List<Facility>>> rooms;
  final AsyncValue<Result<List<Asset>>> equipment;

  static List<T>? _listOf<T>(AsyncValue<Result<List<T>>> value) =>
      value.value?.fold((list) => list, (_) => null);

  static bool _loading<T>(AsyncValue<Result<List<T>>> value) =>
      value.isLoading && value.value == null;

  static bool _failed<T>(AsyncValue<Result<List<T>>> value) =>
      value.hasError || (value.value?.isFailure ?? false);

  @override
  Widget build(BuildContext context) {
    final buildingList = _listOf(buildings);
    final roomList = _listOf(rooms);
    final equipmentList = _listOf(equipment);

    final pinned = buildingList?.where((b) => b.coordinates != null).length;
    final activeRooms = roomList?.where((r) => r.isActive).length;
    final activeEquipment = equipmentList?.where((a) => a.isActive).toList();
    final fair = activeEquipment
        ?.where((a) => a.condition == ItemCondition.fair)
        .length;
    final poor = activeEquipment
        ?.where((a) => a.condition == ItemCondition.poor)
        .length;
    final worn = fair == null || poor == null ? null : fair + poor;

    final tiles = [
      KpiTile(
        label: 'Buildings',
        value: buildingList?.length,
        definition:
            'The campus buildings. Each one with a pin shows on the Damage '
            'Reports map.',
        footer: buildingList == null || buildingList.isEmpty
            ? null
            : KpiNote('$pinned of ${buildingList.length} pinned on the map'),
        isLoading: _loading(buildings),
        hasError: _failed(buildings),
      ),
      KpiTile(
        label: 'Rooms',
        value: roomList?.length,
        definition:
            'Every room a report can be filed against. An inactive room is '
            'left off the report form.',
        footer: roomList == null
            ? null
            : KpiNote(
                '$activeRooms active · '
                '${roomList.length - (activeRooms ?? 0)} inactive',
              ),
        alert: roomList != null && activeRooms == 0
            ? 'No active room: no report can be filed'
            : null,
        isLoading: _loading(rooms),
        hasError: _failed(rooms),
      ),
      KpiTile(
        label: 'Equipment',
        value: equipmentList?.length,
        definition:
            'Installed equipment a report can name by its sticker: aircon '
            'units, projectors, fans.',
        footer: equipmentList == null
            ? null
            : KpiNote('${activeEquipment?.length} active'),
        isLoading: _loading(equipment),
        hasError: _failed(equipment),
      ),
      KpiTile(
        label: 'Needs attention',
        value: worn,
        definition:
            'Active equipment recorded in fair or poor condition: worth a '
            'look before it is reported.',
        alert: (poor ?? 0) > 0 ? '$poor in poor condition' : null,
        footer: worn == null
            ? null
            : worn == 0
            ? const KpiNote('All in good condition')
            : (poor ?? 0) == 0
            ? KpiNote('$fair in fair condition')
            : null,
        isLoading: _loading(equipment),
        hasError: _failed(equipment),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 1280 || width < 560) return KpiStrip(children: tiles);
        final cell = (width - DashMetrics.kpiPaddingX) / 2;
        return Wrap(
          spacing: DashMetrics.kpiPaddingX,
          runSpacing: DashMetrics.kpiPaddingY * 3,
          children: [
            for (final tile in tiles) SizedBox(width: cell, child: tile),
          ],
        );
      },
    );
  }
}

// --- shared pieces ---------------------------------------------------------

/// The rows shown on one page of the rooms and equipment tables.
const int _pageSize = 10;

/// A failure as the page says it: a lost connection named as such.
String _messageOf(Object failure) => switch (failure) {
  final NetworkFailure network =>
    '${network.message} This screen needs a connection.',
  final Failure other => other.message,
  _ => UnknownFailure.defaultMessage,
};

/// What a table shows in place of its rows while its feed loads or after
/// it fails; null once there is data.
Widget? _feedState<T>(
  AsyncValue<Result<T>> value, {
  required VoidCallback onRetry,
}) {
  final failure = switch (value) {
    AsyncError(:final error) => _messageOf(error),
    AsyncData(value: Error(:final failure)) => _messageOf(failure),
    _ => null,
  };
  if (failure != null) {
    return InventoryTableState(
      message: failure,
      icon: ShellIcons.cancelled,
      danger: true,
      action: OutlinedButton(
        onPressed: onRetry,
        style: reportsDeskToolbarButtonStyle(),
        child: const Text('Try again'),
      ),
    );
  }
  return switch (value) {
    AsyncData(value: Success()) => null,
    _ => const InventorySkeletonRows(count: 3),
  };
}

/// "Science Building, Laboratory 1": a room as its actions and dialogs
/// name it.
String _roomName(Facility room) =>
    [room.buildingName, ?room.roomIdentifier].join(', ');

DashTone _conditionTone(ItemCondition condition) => switch (condition) {
  ItemCondition.excellent || ItemCondition.good => DashTone.done,
  ItemCondition.fair => DashTone.waiting,
  ItemCondition.poor => DashTone.danger,
};

/// Room for "Inactive" in its chip, never cut short.
const double _statusWidth = 112 * _px;

Widget _statusChip(bool active) => ToneChip(
  label: active ? 'Active' : 'Inactive',
  tone: active ? DashTone.done : DashTone.ended,
);

/// The code on a sticker, in the typewriter face: the whole code in its
/// tooltip when the column cuts it short, copied with a click.
class _StickerCode extends StatelessWidget {
  const _StickerCode(this.code);

  final String code;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: '$code · Click to copy',
    waitDuration: const Duration(milliseconds: 400),
    child: Material(
      color: DashColors.track,
      borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: code));
          if (!context.mounted) return;
          ScaffoldMessenger.maybeOf(context)
            ?..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('Copied $code.')));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            code,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.monoIdentifier,
          ),
        ),
      ),
    ),
  );
}

/// A figure in a table, in even-width digits.
Widget _figure(int value) => Text(
  '$value',
  style: DashText.body.copyWith(
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
  ),
);

/// A card's add button: navy, compact; disabled with [disabledReason] as
/// its tooltip.
Widget _addButton({
  required String label,
  required VoidCallback? onPressed,
  String? disabledReason,
  Key? key,
}) {
  final button = FilledButton.icon(
    key: key,
    onPressed: onPressed,
    style: inventoryPrimaryButtonStyle(compact: true),
    icon: const Icon(Icons.add, size: 18),
    label: Text(label),
  );
  return onPressed == null && disabledReason != null
      ? Tooltip(message: disabledReason, child: button)
      : button;
}

/// The search and the narrowing pills above a table, wrapping on a narrow
/// card.
class _FilterStrip extends StatelessWidget {
  const _FilterStrip({required this.filters, required this.search, super.key});

  final List<Widget> filters;
  final Widget search;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      DashMetrics.cardPadding,
      DashMetrics.bodyGap,
      DashMetrics.cardPadding,
      DashMetrics.bodyGap,
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: DashMetrics.controlGap,
      runSpacing: DashMetrics.controlGap,
      children: [
        Wrap(
          spacing: DashMetrics.controlGap,
          runSpacing: DashMetrics.controlGap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: filters,
        ),
        search,
      ],
    ),
  );
}

/// A search field no wider than its card.
Widget _searchBox(
  TextEditingController controller,
  String hint,
  ValueChanged<String> onChanged,
) => LayoutBuilder(
  builder: (context, constraints) => InventorySearchField(
    controller: controller,
    hint: hint,
    width: math.min(ReportsDeskMetrics.searchWidth, constraints.maxWidth),
    onChanged: onChanged,
  ),
);

/// The rows of [rows] on [page], the page kept in range as rows go.
(List<T>, int) _paged<T>(List<T> rows, int page) {
  final pages = math.max(1, (rows.length / _pageSize).ceil());
  final shown = page.clamp(0, pages - 1);
  return (
    rows.skip(shown * _pageSize).take(_pageSize).toList(growable: false),
    shown,
  );
}

/// The maintenance history, edit, the sticker, deactivate or reactivate,
/// and delete, each named for the row it acts on.
class _RowActions extends StatelessWidget {
  const _RowActions({
    required this.name,
    required this.active,
    required this.onHistory,
    required this.onEdit,
    required this.onLabel,
    required this.onActive,
    required this.onDelete,
  });

  /// The width of the column the five buttons sit in.
  static const double width = 224 * _px;

  final String name;
  final bool active;

  /// Its maintenance history (2026-12-01).
  final VoidCallback onHistory;
  final VoidCallback onEdit;
  final VoidCallback onLabel;
  final Future<Result<void>> Function(bool active) onActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      InventoryRowIconButton(
        tooltip: 'Maintenance history of $name',
        icon: Icons.history_rounded,
        onPressed: onHistory,
      ),
      InventoryRowIconButton(
        tooltip: 'Edit $name',
        icon: Icons.edit_outlined,
        onPressed: onEdit,
      ),
      InventoryRowIconButton(
        tooltip: 'QR label for $name',
        icon: Icons.qr_code_2_outlined,
        onPressed: onLabel,
      ),
      InventoryRowIconButton(
        tooltip: active ? 'Deactivate $name' : 'Reactivate $name',
        icon: active
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined,
        onPressed: () async {
          final result = await onActive(!active);
          if (context.mounted) {
            showInventoryOutcome(
              context,
              result,
              active ? 'Deactivated $name.' : 'Reactivated $name.',
            );
          }
        },
      ),
      InventoryRowIconButton(
        tooltip: 'Delete $name',
        icon: Icons.delete_outline,
        danger: true,
        onPressed: onDelete,
      ),
    ],
  );
}

/// Asks before deleting a room or piece of equipment named [name], and
/// deletes it with [delete]. Refusals (open reports, equipment still in
/// the room) show in the dialog.
Future<bool> _confirmDelete(
  BuildContext context, {
  required String name,
  required String kind,
  required Future<Result<void>> Function() delete,
  String? warning,
}) => showConfirmDeleteDialog(
  context: context,
  title: 'Delete $name?',
  message:
      'It leaves the $kind list, the report form and the scanner. Reports '
      'about it keep its name, and its code can go on another $kind.'
      '${warning == null ? '' : '\n\n$warning'}',
  doneMessage: 'Deleted $name.',
  onConfirm: delete,
);

// --- buildings -------------------------------------------------------------

/// The buildings, with how many rooms each has and its pin (2026-11-26).
class _BuildingsCard extends ConsumerWidget {
  const _BuildingsCard({
    required this.value,
    required this.notUpdated,
    required this.rooms,
  });

  final AsyncValue<Result<List<Building>>> value;
  final bool notUpdated;
  final List<Facility> rooms;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Building', flex: 36),
    InventoryColumn('Rooms', alignment: AlignmentDirectional.centerEnd),
    InventoryColumn('Map pin', flex: 24),
    InventoryColumn(
      '',
      width: 160 * _px,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final buildings = switch (value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    void retry() => ref.invalidate(buildingsProvider);

    return DashboardCard(
      title: 'Buildings',
      subtitle:
          'The campus buildings, each with its pin on the Damage Reports '
          'map. Rooms are added to one.',
      contentPadding: EdgeInsets.zero,
      dividerUnderHeader: true,
      trailing: _addButton(
        key: const ValueKey('add-building'),
        label: 'Add building',
        onPressed: notUpdated
            ? null
            : () => showBuildingFormDialog(
                context,
                buildings: buildings ?? const <Building>[],
              ),
      ),
      child: notUpdated
          ? _DatabaseUpdateNotice(onRetry: retry)
          : InventoryTable(
              columns: _columns,
              minWidth: 640,
              children: [
                if (_feedState(value, onRetry: retry) case final state?)
                  state
                else if (buildings == null || buildings.isEmpty)
                  const InventoryTableState(
                    icon: ShellIcons.facilities,
                    message:
                        'No buildings yet. Add the campus’s buildings here, '
                        'then their rooms.',
                  )
                else
                  for (final building in buildings)
                    _buildingRow(context, ref, building, buildings),
              ],
            ),
    );
  }

  Widget _buildingRow(
    BuildContext context,
    WidgetRef ref,
    Building building,
    List<Building> buildings,
  ) {
    final roomCount = rooms
        .where((room) => room.buildingId == building.id)
        .length;
    final point = building.coordinates;
    final muted = DashColors.toneInk(DashTone.ended);
    void edit() => showBuildingFormDialog(
      context,
      buildings: buildings,
      building: building,
    );
    return InventoryTableRow(
      columns: _columns,
      onTap: edit,
      cells: [
        Row(
          children: [
            const _LeadIcon(ShellIcons.facilities),
            const SizedBox(width: 12),
            Expanded(
              child: InventoryTwoLine(
                title: building.name,
                subtitle: building.description,
              ),
            ),
          ],
        ),
        _figure(roomCount),
        if (point == null)
          Text('No pin', style: DashText.body.copyWith(color: muted))
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.place_outlined, size: 16, color: DashColors.focusRing),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${point.latitude.toStringAsFixed(5)}, '
                  '${point.longitude.toStringAsFixed(5)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashText.body.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            InventoryRowIconButton(
              tooltip: 'Maintenance history of ${building.name}',
              icon: Icons.history_rounded,
              onPressed: () => showMaintenanceHistory(
                context,
                scope: HistoryScope.building,
                id: building.id,
                name: building.name,
              ),
            ),
            InventoryRowIconButton(
              tooltip: 'Edit ${building.name}',
              icon: Icons.edit_outlined,
              onPressed: edit,
            ),
            InventoryRowIconButton(
              tooltip: 'Delete ${building.name}',
              icon: Icons.delete_outline,
              danger: true,
              onPressed: () => showConfirmDeleteDialog(
                context: context,
                title: 'Delete ${building.name}?',
                message:
                    'It leaves the building list, the report form and the '
                    'map. A building is deleted once its rooms are: '
                    'delete them, or move them to another building, first. '
                    'Reports about it keep its name.',
                doneMessage: 'Deleted ${building.name}.',
                onConfirm: () => ref
                    .read(inventoryControllerProvider)
                    .deleteBuilding(building.id),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A row's leading glyph on the track's fill.
class _LeadIcon extends StatelessWidget {
  const _LeadIcon(this.icon);

  final String icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 32 * _px,
      height: 32 * _px,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DashColors.filterSelected,
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
      ),
      child: ShellIcon(icon, size: 16, color: DashColors.focusRing),
    ),
  );
}

/// In place of the buildings when the database has not had the update
/// that adds them (2026-11-26): what is wrong and who fixes it, not
/// PostgREST's "schema cache" wording.
class _DatabaseUpdateNotice extends StatelessWidget {
  const _DatabaseUpdateNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('buildings-need-update'),
    padding: const EdgeInsets.all(DashMetrics.cardPadding),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DashColors.toneFill(DashTone.waiting),
        borderRadius: BorderRadius.circular(DashMetrics.controlRadius + 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.system_update_alt,
            size: 20,
            color: DashColors.toneInk(DashTone.waiting),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Buildings are not set up on this system yet',
                  style: DashText.body.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'They need the latest database update, which has not been '
                  'applied here. Until it is, buildings cannot be listed or '
                  'added, and rooms cannot be added to them. The system '
                  'administrator applies it with "npx supabase db push".',
                  style: DashText.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onRetry,
                  style: reportsDeskToolbarButtonStyle(),
                  child: const Text('Check again'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// --- rooms -----------------------------------------------------------------

class _RoomsCard extends ConsumerStatefulWidget {
  const _RoomsCard({
    required this.value,
    required this.buildings,
    required this.equipment,
  });

  final AsyncValue<Result<List<Facility>>> value;
  final List<Building> buildings;
  final List<Asset> equipment;

  @override
  ConsumerState<_RoomsCard> createState() => _RoomsCardState();
}

class _RoomsCardState extends ConsumerState<_RoomsCard> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// Active only, inactive only, or both (null).
  bool? _active;

  /// The building the list is narrowed to, by name; null for all.
  String? _building;
  int _page = 0;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Room', flex: 30),
    InventoryColumn('Floor', flex: 12),
    InventoryColumn(
      'Equipment',
      flex: 11,
      alignment: AlignmentDirectional.centerEnd,
    ),
    InventoryColumn('Sticker code', flex: 24),
    InventoryColumn('Status', width: _statusWidth),
    InventoryColumn(
      '',
      width: _RowActions.width,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Facility room) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    return [
      room.buildingName,
      room.roomIdentifier,
      room.floor,
      room.qrCode,
      room.locationDescription,
    ].any((field) => field?.toLowerCase().contains(query) ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final rooms = switch (widget.value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final buildings = widget.buildings;
    // The pills count what the search and the building leave.
    final pool = rooms
        ?.where(_matches)
        .where((room) => _building == null || room.buildingName == _building)
        .toList(growable: false);
    int? countOf(bool? active) =>
        pool?.where((room) => active == null || room.isActive == active).length;
    final shown = pool
        ?.where((room) => _active == null || room.isActive == _active)
        .toList(growable: false);
    final buildingNames = {
      for (final room in rooms ?? const <Facility>[]) room.buildingName,
    }.toList()..sort();
    final active = rooms?.where((room) => room.isActive).length;

    void narrow(VoidCallback change) => setState(() {
      change();
      _page = 0;
    });

    return DashboardCard(
      title: 'Rooms',
      subtitle: rooms == null
          ? 'Faculty and staff pick these on the report form, or scan '
                'their stickers.'
          : '${rooms.length} room${rooms.length == 1 ? '' : 's'} · '
                '$active on the report form. Faculty and staff pick these '
                'by building and room, or scan their stickers.',
      contentPadding: EdgeInsets.zero,
      // A room goes into a building, so the buildings come first.
      trailing: _addButton(
        key: const ValueKey('add-room'),
        label: 'Add room',
        disabledReason: 'Add a building first.',
        onPressed: buildings.isEmpty
            ? null
            : () => showFacilityFormDialog(context, buildings: buildings),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FilterStrip(
            key: const ValueKey('rooms-filter-strip'),
            filters: [
              InventoryFilterPill(
                label: 'All rooms',
                count: countOf(null),
                selected: _active == null,
                onPressed: () => narrow(() => _active = null),
              ),
              InventoryFilterPill(
                label: 'Active',
                count: countOf(true),
                selected: _active == true,
                tone: DashTone.done,
                onPressed: () =>
                    narrow(() => _active = _active == true ? null : true),
              ),
              InventoryFilterPill(
                label: 'Inactive',
                count: countOf(false),
                selected: _active == false,
                tone: DashTone.ended,
                onPressed: () =>
                    narrow(() => _active = _active == false ? null : false),
              ),
              if (buildingNames.length > 1)
                _ChoiceMenu<String?>(
                  tooltip: 'Show the rooms of one building',
                  label: 'Building: ${_building ?? 'All'}',
                  selected: _building,
                  options: [
                    (null, 'All buildings'),
                    for (final name in buildingNames) (name, name),
                  ],
                  onSelected: (name) => narrow(() => _building = name),
                ),
            ],
            search: _searchBox(
              _search,
              'Search rooms, floors or codes',
              (text) => narrow(() => _query = text),
            ),
          ),
          _table(context, rooms, shown),
        ],
      ),
    );
  }

  Widget _table(
    BuildContext context,
    List<Facility>? rooms,
    List<Facility>? shown,
  ) {
    final state = _feedState(
      widget.value,
      onRetry: () => ref.invalidate(facilitiesProvider),
    );
    final (page, current) = _paged(shown ?? const <Facility>[], _page);
    final filtered = _query.isNotEmpty || _active != null || _building != null;
    return InventoryTable(
      columns: _columns,
      minWidth: 1040,
      footer: shown == null || shown.isEmpty
          ? null
          : InventoryPager(
              page: current,
              pageSize: _pageSize,
              total: shown.length,
              noun: 'room',
              onPage: (page) => setState(() => _page = page),
            ),
      children: [
        if (state != null)
          state
        else if (rooms == null || rooms.isEmpty)
          const InventoryTableState(
            icon: ShellIcons.facilities,
            message: 'No rooms yet. Add the campus’s rooms here.',
          )
        else if (page.isEmpty)
          InventoryTableState(
            message: 'No rooms match these filters.',
            action: filtered
                ? TextButton(
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                      _active = null;
                      _building = null;
                      _page = 0;
                    }),
                    style: inventoryQuietButtonStyle(),
                    child: const Text('Clear filters'),
                  )
                : null,
          )
        else
          for (final room in page) _row(context, room, rooms),
      ],
    );
  }

  Widget _row(BuildContext context, Facility room, List<Facility> rooms) {
    final name = _roomName(room);
    final equipmentCount = widget.equipment
        .where((asset) => asset.facilityId == room.id)
        .length;
    final muted = DashColors.toneInk(DashTone.ended);
    void edit() => showFacilityFormDialog(
      context,
      room: room,
      buildings: widget.buildings,
    );
    return Opacity(
      opacity: room.isActive ? 1 : 0.72,
      child: InventoryTableRow(
        columns: _columns,
        onTap: edit,
        cells: [
          Row(
            children: [
              const _LeadIcon(ShellIcons.facilities),
              const SizedBox(width: 12),
              Expanded(
                child: room.roomIdentifier == null
                    ? InventoryTwoLine(title: room.buildingName)
                    : InventoryTwoLine(
                        title: room.roomIdentifier!,
                        subtitle: room.buildingName,
                      ),
              ),
            ],
          ),
          Text(
            room.floor ?? '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: room.floor == null
                ? DashText.body.copyWith(color: muted)
                : DashText.body,
          ),
          _figure(equipmentCount),
          _StickerCode(room.qrCode),
          _statusChip(room.isActive),
          _RowActions(
            name: name,
            active: room.isActive,
            onHistory: () => showMaintenanceHistory(
              context,
              scope: HistoryScope.room,
              id: room.id,
              name: name,
            ),
            onEdit: edit,
            onLabel: () => showQrLabelDialog(context, QrLabel.facility(room)),
            onActive: (active) => ref
                .read(inventoryControllerProvider)
                .setFacilityActive(room.id, active: active),
            onDelete: () => _confirmDelete(
              context,
              name: name,
              kind: 'room',
              // A report needs a registered room: with the last one gone
              // the report form has nothing to choose, and no report can
              // be filed (it happened on the live system, 2026-11-13).
              warning:
                  room.isActive &&
                      rooms.where((other) => other.isActive).length == 1
                  ? 'This is the only active room. Until another is added, '
                        'faculty and staff cannot file a report.'
                  : null,
              delete: () =>
                  ref.read(inventoryControllerProvider).deleteFacility(room.id),
            ),
          ),
        ],
      ),
    );
  }
}

// --- equipment -------------------------------------------------------------

class _EquipmentCard extends ConsumerStatefulWidget {
  const _EquipmentCard({required this.value, required this.rooms});

  final AsyncValue<Result<List<Asset>>> value;
  final List<Facility> rooms;

  @override
  ConsumerState<_EquipmentCard> createState() => _EquipmentCardState();
}

class _EquipmentCardState extends ConsumerState<_EquipmentCard> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// The condition the list is narrowed to; null for any.
  ItemCondition? _condition;
  int _page = 0;

  static const List<InventoryColumn> _columns = [
    InventoryColumn('Equipment', flex: 26),
    InventoryColumn('Room', flex: 24),
    InventoryColumn('Condition', width: 128 * _px),
    InventoryColumn('Sticker code', flex: 24),
    InventoryColumn('Status', width: _statusWidth),
    InventoryColumn(
      '',
      width: _RowActions.width,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assets = switch (widget.value) {
      AsyncData(value: Success(:final value)) => value,
      _ => null,
    };
    final rooms = widget.rooms;
    final roomsById = {for (final room in rooms) room.id: room};
    String roomName(String id) => switch (roomsById[id]) {
      final room? => _roomName(room),
      null => 'Unknown room',
    };
    bool matches(Asset asset) {
      final query = _query.trim().toLowerCase();
      if (query.isEmpty) return true;
      return [
        asset.name,
        asset.qrCode,
        asset.category,
        asset.serialNumber,
        roomName(asset.facilityId),
      ].any((field) => field?.toLowerCase().contains(query) ?? false);
    }

    final pool = assets?.where(matches).toList(growable: false);
    int? countOf(ItemCondition? condition) => pool
        ?.where((asset) => condition == null || asset.condition == condition)
        .length;
    final shown = pool
        ?.where((asset) => _condition == null || asset.condition == _condition)
        .toList(growable: false);

    void narrow(VoidCallback change) => setState(() {
      change();
      _page = 0;
    });

    return DashboardCard(
      title: 'Equipment',
      subtitle:
          'Installed equipment a report can name by its sticker: aircon '
          'units, projectors, fans.',
      contentPadding: EdgeInsets.zero,
      trailing: _addButton(
        label: 'Add equipment',
        disabledReason: 'Add a room first.',
        onPressed: rooms.isEmpty
            ? null
            : () => showAssetFormDialog(context, rooms: rooms),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FilterStrip(
            key: const ValueKey('equipment-filter-strip'),
            filters: [
              InventoryFilterPill(
                label: 'All equipment',
                count: countOf(null),
                selected: _condition == null,
                onPressed: () => narrow(() => _condition = null),
              ),
              for (final condition in ItemCondition.values)
                InventoryFilterPill(
                  label: condition.label,
                  count: countOf(condition),
                  selected: _condition == condition,
                  tone: _conditionTone(condition),
                  onPressed: () => narrow(
                    () =>
                        _condition = _condition == condition ? null : condition,
                  ),
                ),
            ],
            search: _searchBox(
              _search,
              'Search equipment, rooms or codes',
              (text) => narrow(() => _query = text),
            ),
          ),
          _table(context, assets, shown, roomName, roomsById),
        ],
      ),
    );
  }

  Widget _table(
    BuildContext context,
    List<Asset>? assets,
    List<Asset>? shown,
    String Function(String id) roomName,
    Map<String, Facility> roomsById,
  ) {
    final state = _feedState(
      widget.value,
      onRetry: () => ref.invalidate(assetsProvider),
    );
    final (page, current) = _paged(shown ?? const <Asset>[], _page);
    final filtered = _query.isNotEmpty || _condition != null;
    return InventoryTable(
      columns: _columns,
      minWidth: 1100,
      footer: shown == null || shown.isEmpty
          ? null
          : InventoryPager(
              page: current,
              pageSize: _pageSize,
              total: shown.length,
              noun: 'item',
              onPage: (page) => setState(() => _page = page),
            ),
      children: [
        if (state != null)
          state
        else if (assets == null || assets.isEmpty)
          const InventoryTableState(
            icon: ShellIcons.tool,
            message: 'No equipment registered yet.',
          )
        else if (page.isEmpty)
          InventoryTableState(
            message: 'No equipment matches these filters.',
            action: filtered
                ? TextButton(
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                      _condition = null;
                      _page = 0;
                    }),
                    style: inventoryQuietButtonStyle(),
                    child: const Text('Clear filters'),
                  )
                : null,
          )
        else
          for (final asset in page) _row(context, asset, roomName, roomsById),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    Asset asset,
    String Function(String id) roomName,
    Map<String, Facility> roomsById,
  ) {
    final room = roomName(asset.facilityId);
    final details = [
      ?asset.category,
      if (asset.serialNumber case final serial? when serial.isNotEmpty)
        'SN $serial',
    ].join(' · ');
    void edit() =>
        showAssetFormDialog(context, rooms: widget.rooms, asset: asset);
    return Opacity(
      opacity: asset.isActive ? 1 : 0.72,
      child: InventoryTableRow(
        columns: _columns,
        onTap: edit,
        highlight: asset.isActive && asset.condition == ItemCondition.poor
            ? DashColors.toneDot(DashTone.danger)
            : null,
        cells: [
          Row(
            children: [
              const _LeadIcon(ShellIcons.tool),
              const SizedBox(width: 12),
              Expanded(
                child: InventoryTwoLine(title: asset.name, subtitle: details),
              ),
            ],
          ),
          Tooltip(
            message: room,
            waitDuration: const Duration(milliseconds: 500),
            child: Text(
              room,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DashText.body,
            ),
          ),
          ToneChip(
            label: asset.condition.label,
            tone: _conditionTone(asset.condition),
          ),
          _StickerCode(asset.qrCode),
          _statusChip(asset.isActive),
          _RowActions(
            name: asset.name,
            active: asset.isActive,
            onHistory: () => showMaintenanceHistory(
              context,
              scope: HistoryScope.asset,
              id: asset.id,
              name: asset.name,
            ),
            onEdit: edit,
            onLabel: () => showQrLabelDialog(
              context,
              QrLabel.asset(asset, room: roomsById[asset.facilityId]),
            ),
            onActive: (active) => ref
                .read(inventoryControllerProvider)
                .setAssetActive(asset.id, active: active),
            onDelete: () => _confirmDelete(
              context,
              name: asset.name,
              kind: 'equipment',
              delete: () =>
                  ref.read(inventoryControllerProvider).deleteAsset(asset.id),
            ),
          ),
        ],
      ),
    );
  }
}

/// A filter that picks one of a few: "Building: All", its choices in the
/// console's popover, the chosen one ticked.
class _ChoiceMenu<T> extends StatelessWidget {
  const _ChoiceMenu({
    required this.tooltip,
    required this.label,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  final String tooltip;
  final String label;
  final T selected;
  final List<(T, String)> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    style: barPopoverStyle(),
    alignmentOffset: const Offset(0, 4),
    menuChildren: [
      Padding(
        padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (value, text) in options)
              MenuItemButton(
                style: reportsDeskMenuItemStyle(),
                trailingIcon: value == selected
                    ? ShellIcon(
                        ShellIcons.done,
                        size: 16,
                        color: DashColors.focusRing,
                      )
                    : const SizedBox(width: 16),
                onPressed: () => onSelected(value),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 160),
                  child: Text(text),
                ),
              ),
          ],
        ),
      ),
    ],
    builder: (context, controller, _) => Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: OutlinedButton(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        style: reportsDeskToolbarButtonStyle(selected: selected != null),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 6),
            ShellIcon(
              ShellIcons.chevronDown,
              size: 14,
              color: DashColors.toneInk(DashTone.ended),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Latitude and longitude fields with a "Pick on map" button, for a
/// building's or a room's pin. [start] is where the map opens.
class _PinFields extends ConsumerWidget {
  const _PinFields({
    required this.latitude,
    required this.longitude,
    required this.start,
    required this.enabled,
    required this.onPicked,
  });

  final TextEditingController latitude;
  final TextEditingController longitude;
  final GeoCoordinates Function() start;
  final bool enabled;
  final VoidCallback onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget field(TextEditingController controller, String label) => TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))],
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: field(latitude, 'Latitude (optional)')),
            const SizedBox(width: 12),
            Expanded(child: field(longitude, 'Longitude (optional)')),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('pick-on-map'),
            onPressed: enabled
                ? () async {
                    final point = await ref.read(mapPinLauncherProvider)(
                      context,
                      start(),
                    );
                    if (point == null) return;
                    latitude.text = point.latitude.toStringAsFixed(6);
                    longitude.text = point.longitude.toStringAsFixed(6);
                    onPicked();
                  }
                : null,
            icon: const Icon(Icons.place_outlined, size: 18),
            label: const Text('Pick on map'),
          ),
        ),
      ],
    );
  }
}

/// The numbers in a pin's two fields, or why they cannot be read.
({double? latitude, double? longitude, String? problem}) _readPin(
  TextEditingController latitude,
  TextEditingController longitude,
) {
  double? number(TextEditingController controller) =>
      double.tryParse(controller.text.trim());
  if ((latitude.text.trim().isNotEmpty && number(latitude) == null) ||
      (longitude.text.trim().isNotEmpty && number(longitude) == null)) {
    return (
      latitude: null,
      longitude: null,
      problem: 'Enter the coordinates as numbers.',
    );
  }
  return (
    latitude: number(latitude),
    longitude: number(longitude),
    problem: null,
  );
}

/// Adds a building, or edits [building] (2026-11-26).
Future<void> showBuildingFormDialog(
  BuildContext context, {
  required List<Building> buildings,
  Building? building,
}) => showDialog<void>(
  context: context,
  builder: (_) => _BuildingFormDialog(buildings: buildings, building: building),
);

class _BuildingFormDialog extends ConsumerStatefulWidget {
  const _BuildingFormDialog({required this.buildings, this.building});

  final List<Building> buildings;
  final Building? building;

  @override
  ConsumerState<_BuildingFormDialog> createState() =>
      _BuildingFormDialogState();
}

class _BuildingFormDialogState extends ConsumerState<_BuildingFormDialog> {
  late final _name = TextEditingController(text: widget.building?.name);
  late final _description = TextEditingController(
    text: widget.building?.description,
  );
  late final _latitude = TextEditingController(
    text: widget.building?.coordinates?.latitude.toString(),
  );
  late final _longitude = TextEditingController(
    text: widget.building?.coordinates?.longitude.toString(),
  );
  String? _error;
  bool _busy = false;

  bool get _editing => widget.building != null;

  @override
  void dispose() {
    for (final controller in [_name, _description, _latitude, _longitude]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final pin = _readPin(_latitude, _longitude);
    if (pin.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }
    final draft = BuildingDraft(
      name: _name.text,
      description: _description.text,
      latitude: pin.latitude,
      longitude: pin.longitude,
    );
    if (draft.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(inventoryControllerProvider);
    final result = _editing
        ? await controller.updateBuilding(widget.building!.id, draft)
        : await controller.createBuilding(draft);
    if (!mounted) return;
    switch (result) {
      case Success():
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${_editing ? 'Saved' : 'Added'} ${draft.normalized().name}.',
            ),
          ),
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_editing ? 'Edit building' : 'Add building'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('building-name'),
              controller: _name,
              enabled: !_busy,
              autofocus: !_editing,
              maxLength: BuildingDraft.nameLimit,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Engineering Building',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: !_busy,
              maxLength: BuildingDraft.descriptionLimit,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'e.g. Beside the gymnasium',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            _PinFields(
              latitude: _latitude,
              longitude: _longitude,
              enabled: !_busy,
              onPicked: () => setState(() => _error = null),
              start: () {
                final pin = _readPin(_latitude, _longitude);
                return pinPickerStart(
                  current: pin.latitude == null || pin.longitude == null
                      ? null
                      : GeoCoordinates(
                          latitude: pin.latitude!,
                          longitude: pin.longitude!,
                        ),
                  buildings: widget.buildings,
                );
              },
            ),
            if (_error case final message?) ...[
              const SizedBox(height: 12),
              Text(
                message,
                style: AppTextStyles.inventoryStatNote.copyWith(
                  color: AppColors.error,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const ValueKey('save-building'),
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Saving…' : (_editing ? 'Save' : 'Add building')),
      ),
    ],
  );
}

/// Adds a room to one of [buildings], or edits [room].
Future<void> showFacilityFormDialog(
  BuildContext context, {
  required List<Building> buildings,
  Facility? room,
}) => showDialog<void>(
  context: context,
  builder: (_) => _FacilityFormDialog(room: room, buildings: buildings),
);

class _FacilityFormDialog extends ConsumerStatefulWidget {
  const _FacilityFormDialog({required this.buildings, this.room});

  final Facility? room;
  final List<Building> buildings;

  @override
  ConsumerState<_FacilityFormDialog> createState() =>
      _FacilityFormDialogState();
}

class _FacilityFormDialogState extends ConsumerState<_FacilityFormDialog> {
  /// The building chosen, by id. A room from before buildings were kept
  /// finds its building by name.
  late String? _buildingId =
      widget.room?.buildingId ??
      widget.buildings
          .where(
            (b) =>
                b.name.toLowerCase() == widget.room?.buildingName.toLowerCase(),
          )
          .firstOrNull
          ?.id;
  late final _floor = TextEditingController(text: widget.room?.floor);
  late final _room = TextEditingController(text: widget.room?.roomIdentifier);
  late final _description = TextEditingController(
    text: widget.room?.locationDescription,
  );
  late final _latitude = TextEditingController(
    text: widget.room?.coordinates?.latitude.toString(),
  );
  late final _longitude = TextEditingController(
    text: widget.room?.coordinates?.longitude.toString(),
  );
  late final _code = TextEditingController(text: widget.room?.qrCode);
  String? _error;
  bool _busy = false;

  bool get _editing => widget.room != null;

  @override
  void dispose() {
    for (final controller in [
      _floor,
      _room,
      _description,
      _latitude,
      _longitude,
      _code,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Building? get _building =>
      widget.buildings.where((b) => b.id == _buildingId).firstOrNull;

  Future<void> _save() async {
    final pin = _readPin(_latitude, _longitude);
    if (pin.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }
    final building = _building;
    if (building == null) {
      setState(() => _error = 'Choose the building.');
      return;
    }
    final draft = FacilityDraft(
      buildingName: building.name,
      buildingId: building.id,
      floor: _floor.text,
      roomIdentifier: _room.text,
      locationDescription: _description.text,
      latitude: pin.latitude,
      longitude: pin.longitude,
      qrCode: _code.text,
    );
    if (draft.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(inventoryControllerProvider);
    final result = _editing
        ? await controller.updateFacility(widget.room!.id, draft)
        : await controller.createFacility(draft);
    if (!mounted) return;
    switch (result) {
      case Success():
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        final clean = draft.normalized();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${_editing ? 'Saved' : 'Added'} '
              '${[clean.buildingName, ?clean.roomIdentifier].join(', ')}.',
            ),
          ),
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      TextEditingController controller,
      String label, {
      String? hint,
      bool numeric = false,
      int? maxLength,
    }) => TextField(
      controller: controller,
      enabled: !_busy,
      maxLength: maxLength,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : null,
      inputFormatters: numeric
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))]
          : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        border: const OutlineInputBorder(),
      ),
    );

    return AlertDialog(
      title: Text(_editing ? 'Edit room' : 'Add room'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                key: const ValueKey('room-building'),
                initialValue: _buildingId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Building',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final building in widget.buildings)
                    DropdownMenuItem(
                      value: building.id,
                      child: Text(
                        building.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (id) => setState(() {
                        _buildingId = id;
                        _error = null;
                      }),
              ),
              const SizedBox(height: 12),
              field(
                _room,
                'Room (optional)',
                hint: 'e.g. Room 203, Computer Laboratory 2',
                maxLength: FacilityDraft.nameLimit,
              ),
              const SizedBox(height: 12),
              field(
                _floor,
                'Floor (optional)',
                hint: 'e.g. 2nd floor',
                maxLength: FacilityDraft.floorLimit,
              ),
              const SizedBox(height: 12),
              field(
                _description,
                'Where it is (optional)',
                hint: 'Building and room if empty',
                maxLength: FacilityDraft.descriptionLimit,
              ),
              const SizedBox(height: 12),
              _PinFields(
                latitude: _latitude,
                longitude: _longitude,
                enabled: !_busy,
                onPicked: () => setState(() => _error = null),
                start: () {
                  final pin = _readPin(_latitude, _longitude);
                  return pinPickerStart(
                    current: pin.latitude == null || pin.longitude == null
                        ? null
                        : GeoCoordinates(
                            latitude: pin.latitude!,
                            longitude: pin.longitude!,
                          ),
                    near: [_building?.coordinates],
                    buildings: widget.buildings,
                  );
                },
              ),
              const SizedBox(height: 12),
              field(
                _code,
                _editing
                    ? 'Code on its sticker'
                    : 'Code on its sticker (optional)',
                hint: _editing ? null : 'Made from its record if empty',
                maxLength: FacilityDraft.qrCodeLimit,
              ),
              if (_error case final message?) ...[
                const SizedBox(height: 12),
                Text(
                  message,
                  style: AppTextStyles.inventoryStatNote.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : (_editing ? 'Save' : 'Add room')),
        ),
      ],
    );
  }
}

/// Adds equipment to one of [rooms], or edits [asset].
Future<void> showAssetFormDialog(
  BuildContext context, {
  required List<Facility> rooms,
  Asset? asset,
}) => showDialog<void>(
  context: context,
  builder: (_) => _AssetFormDialog(rooms: rooms, asset: asset),
);

class _AssetFormDialog extends ConsumerStatefulWidget {
  const _AssetFormDialog({required this.rooms, this.asset});

  final List<Facility> rooms;
  final Asset? asset;

  @override
  ConsumerState<_AssetFormDialog> createState() => _AssetFormDialogState();
}

class _AssetFormDialogState extends ConsumerState<_AssetFormDialog> {
  late final _name = TextEditingController(text: widget.asset?.name);
  late final _category = TextEditingController(text: widget.asset?.category);
  late final _serial = TextEditingController(text: widget.asset?.serialNumber);
  late final _code = TextEditingController(text: widget.asset?.qrCode);
  late String? _roomId = widget.asset?.facilityId;
  late ItemCondition _condition = widget.asset?.condition ?? ItemCondition.good;
  String? _error;
  bool _busy = false;

  bool get _editing => widget.asset != null;

  @override
  void dispose() {
    for (final controller in [_name, _category, _serial, _code]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final draft = AssetDraft(
      name: _name.text,
      facilityId: _roomId ?? '',
      condition: _condition,
      category: _category.text,
      serialNumber: _serial.text,
      qrCode: _code.text,
    );
    if (draft.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(inventoryControllerProvider);
    final result = _editing
        ? await controller.updateAsset(widget.asset!.id, draft)
        : await controller.createAsset(draft);
    if (!mounted) return;
    switch (result) {
      case Success():
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${_editing ? 'Saved' : 'Added'} ${draft.normalized().name}.',
            ),
          ),
        );
      case Error(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = [
      for (final room in widget.rooms)
        if (room.isActive || room.id == _roomId) room,
    ];
    return AlertDialog(
      title: Text(_editing ? 'Edit equipment' : 'Add equipment'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                enabled: !_busy,
                maxLength: AssetDraft.nameLimit,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Split-Type Aircon Unit',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _roomId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Room',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final room in rooms)
                    DropdownMenuItem(
                      value: room.id,
                      child: Text(
                        [room.buildingName, ?room.roomIdentifier].join(', '),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _busy ? null : (id) => setState(() => _roomId = id),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _category,
                      enabled: !_busy,
                      maxLength: AssetDraft.shortLimit,
                      decoration: const InputDecoration(
                        labelText: 'Type (optional)',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _serial,
                      enabled: !_busy,
                      maxLength: AssetDraft.shortLimit,
                      decoration: const InputDecoration(
                        labelText: 'Serial number (optional)',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ItemCondition>(
                isExpanded: true,
                initialValue: _condition,
                decoration: const InputDecoration(
                  labelText: 'Condition',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final condition in ItemCondition.values)
                    DropdownMenuItem(
                      value: condition,
                      child: Text(condition.label),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _condition = value!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                enabled: !_busy,
                maxLength: FacilityDraft.qrCodeLimit,
                decoration: InputDecoration(
                  labelText: _editing
                      ? 'Code on its sticker'
                      : 'Code on its sticker (optional)',
                  hintText: _editing ? null : 'Made from its record if empty',
                  counterText: '',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_error case final message?) ...[
                const SizedBox(height: 12),
                Text(
                  message,
                  style: AppTextStyles.inventoryStatNote.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(
            _busy ? 'Saving…' : (_editing ? 'Save' : 'Add equipment'),
          ),
        ),
      ],
    );
  }
}
