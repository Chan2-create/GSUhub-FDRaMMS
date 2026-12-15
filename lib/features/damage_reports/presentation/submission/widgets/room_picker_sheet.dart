import 'package:flutter/material.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../core/constants/app_spacing.dart';
import '../../../../../core/constants/app_typography.dart';
import '../../../../facilities/data/models/facility.dart';
import '../../../../facilities/presentation/facility_directory.dart';
import '../../../../facilities/presentation/room_floor.dart';

/// Asks which of [rooms] in [building] the damage is in (2026-12-16; a
/// plain A to Z menu before, which the Library's nineteen rooms made
/// long): the rooms under their floors, with a search where there are
/// many. The room pressed; null when closed without one.
Future<Facility?> showRoomPicker(
  BuildContext context, {
  required String building,
  required List<Facility> rooms,
  Facility? selected,
}) {
  // A message still showing would sit over the sheet.
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  return showModalBottomSheet<Facility>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: RoomPickerSheet(
        building: building,
        rooms: rooms,
        selected: selected,
      ),
    ),
  );
}

class RoomPickerSheet extends StatefulWidget {
  const RoomPickerSheet({
    required this.building,
    required this.rooms,
    this.selected,
    super.key,
  });

  final String building;
  final List<Facility> rooms;
  final Facility? selected;

  static const Key searchKey = ValueKey('room-search');

  /// With fewer rooms than this, they all show and need no search.
  static const int searchFrom = 8;

  @override
  State<RoomPickerSheet> createState() => _RoomPickerSheetState();
}

class _RoomPickerSheetState extends State<RoomPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The rooms every word typed is found in: in the room's name or its
  /// floor, so "comfort 2nd" finds the 2nd floor's comfort room.
  List<Facility> get _found {
    final words = _search.text.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((word) => word.isEmpty);
    if (words.isEmpty) return widget.rooms;
    return [
      for (final room in widget.rooms)
        if ('${FacilityDirectory.roomLabelOf(room)} '
                    '${RoomFloor.of(room.floor).label} ${room.floor ?? ''}'
                .toLowerCase()
            case final text when words.every(text.contains))
          room,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final searchable = widget.rooms.length >= RoomPickerSheet.searchFrom;
    final floors = RoomFloor.group(_found);
    // One floor, or none on record, needs no heading.
    final headed = RoomFloor.group(widget.rooms).length > 1;

    final list = ListView(
      shrinkWrap: !searchable,
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final (floor, rooms) in floors) ...[
          if (headed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Semantics(
                header: true,
                child: Text(
                  floor.label,
                  style: AppType.label.copyWith(color: AppColors.textMuted),
                ),
              ),
            ),
          for (final room in rooms)
            ListTile(
              key: ValueKey('room-${room.id}'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(FacilityDirectory.roomLabelOf(room)),
              selected: room == widget.selected,
              trailing: room == widget.selected
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(context).pop(room),
            ),
        ],
        if (floors.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Text(
              'No room here matches “${_search.text.trim()}”. Try fewer '
              'letters, or the floor.',
              style: AppType.body,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );

    final contents = Column(
      mainAxisSize: searchable ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Semantics(
            header: true,
            child: Text('Which room?', style: AppType.title),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
          child: Text(widget.building, style: AppType.bodySmall),
        ),
        if (searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: TextField(
              key: RoomPickerSheet.searchKey,
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search a room or floor',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear the search',
                        onPressed: () => setState(_search.clear),
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
        Flexible(fit: searchable ? FlexFit.tight : FlexFit.loose, child: list),
      ],
    );
    // A long list keeps one height, so the sheet does not jump as the
    // search narrows it; a short one is as tall as its rooms.
    return searchable
        ? FractionallySizedBox(heightFactor: 0.9, child: contents)
        : contents;
  }
}
