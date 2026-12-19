import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/geo/dorsu_campus.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/brand_colors.dart';
import '../../../../core/theme/dashboard_tokens.dart';
import '../../../../core/theme/shell_tokens.dart';
import '../../../../core/utils/display_id.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/photo_thumbnail.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shells/admin/dashboard/status_chip.dart';
import '../../../../shells/admin/shell/shell_icon.dart';
import '../../../facilities/data/models/building.dart';
import '../../../facilities/presentation/facility_directory.dart';
import '../../../map_view/presentation/report_map.dart';
import '../../../map_view/presentation/report_map_providers.dart';
import '../../../map_view/presentation/widgets/campus_boundary_layer.dart';
import '../../../map_view/presentation/widgets/geo_tag_map.dart';
import '../../../map_view/presentation/widgets/map_key_card.dart';
import '../../../map_view/presentation/widgets/priority_pin.dart';
import '../../../map_view/presentation/widgets/report_pin_popup.dart';
import '../../data/models/damage_report.dart';
import '../report_providers.dart';
import 'reports_desktop_tokens.dart';

class ReportsDesktopMapPanel extends ConsumerWidget {
  const ReportsDesktopMapPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final includeFinished = ref.watch(mapIncludesFinishedProvider);
    final buildings = switch (ref.watch(buildingsProvider)) {
      AsyncData(value: Success(:final value)) => value,
      _ => const <Building>[],
    };
    final map = ref.watch(reportMapProvider);

    return Column(
      key: const ValueKey('report-map-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ReportsDeskMetrics.toolbarGap,
          runSpacing: ReportsDeskMetrics.toolbarGap,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Campus map', style: DashText.sectionTitle),
                  const SizedBox(height: DashMetrics.headerGap),
                  Text(
                    'Explore geo-tagged reports alongside pinned campus '
                    'buildings.',
                    style: DashText.caption,
                  ),
                ],
              ),
            ),
            Semantics(
              toggled: includeFinished,
              child: Tooltip(
                message: includeFinished
                    ? 'Show open reports only'
                    : 'Also show completed, closed and rejected reports',
                child: OutlinedButton(
                  onPressed: () => ref
                      .read(mapIncludesFinishedProvider.notifier)
                      .set(!includeFinished),
                  style: reportsDeskToolbarButtonStyle(
                    selected: includeFinished,
                  ),
                  child: Text('Finished reports', style: DashText.button),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: ReportsDeskMetrics.toolbarGap * 2),
        map.when(
          loading: () => const _MapLoadingState(),
          error: (error, _) => _MapErrorState(
            message: error is Failure
                ? error.message
                : UnknownFailure.defaultMessage,
            onRetry: () => ref.invalidate(reportsStreamProvider),
          ),
          data: (result) => result.fold(
            (data) => _DesktopMapContent(
              data: data,
              buildings: buildings,
              includeFinished: includeFinished,
            ),
            (failure) => _MapErrorState(
              message: failure.message,
              onRetry: () => ref.invalidate(reportsStreamProvider),
            ),
          ),
        ),
      ],
    );
  }
}

class _DesktopMapContent extends ConsumerWidget {
  const _DesktopMapContent({
    required this.data,
    required this.buildings,
    required this.includeFinished,
  });

  final ReportMapData data;
  final List<Building> buildings;
  final bool includeFinished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinnedBuildings = [
      for (final building in buildings)
        if (building.coordinates != null) building,
    ];
    final selectedId = ref.watch(selectedMapReportProvider);
    final selectedReport = data.located
        .where((report) => report.id == selectedId)
        .firstOrNull;
    final selection = ref.read(selectedMapReportProvider.notifier);

    if (data.located.isEmpty && pinnedBuildings.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MapFrame(
            child: SizedBox(
              height: ReportsDeskMetrics.mapHeightCompact,
              child: _MapEmptyState(includeFinished: includeFinished),
            ),
          ),
          const SizedBox(height: ReportsDeskMetrics.toolbarGap * 2),
          _MapAccuracyNote(data: data, includeFinished: includeFinished),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide =
                constraints.maxWidth >= ReportsDeskMetrics.mapSideBySideFrom;
            final mapHeight = sideBySide
                ? ReportsDeskMetrics.mapHeight
                : ReportsDeskMetrics.mapHeightCompact;
            final map = _ReportsDesktopMapCanvas(
              reports: data.located,
              buildings: pinnedBuildings,
              selectedId: selectedReport?.id,
              onSelect: (report) => selection.select(report.id),
              onOpenFullscreen: () => _showFullscreenMap(
                context,
                reports: data.located,
                buildings: pinnedBuildings,
                onSelect: (report) => selection.select(report.id),
              ),
            );
            final sidePanel = data.located.isEmpty
                ? null
                : selectedReport == null
                ? _ReportsMapList(
                    reports: data.located,
                    onSelect: (report) => selection.select(report.id),
                  )
                : _SelectedReportDetails(
                    report: selectedReport,
                    onBack: () => selection.select(null),
                  );

            return _MapFrame(
              child: sidePanel == null
                  ? SizedBox(height: mapHeight, child: map)
                  : sideBySide
                  ? SizedBox(
                      height: mapHeight,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: map),
                          SizedBox(
                            width: ReportsDeskMetrics.mapSideWidth,
                            child: sidePanel,
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        SizedBox(height: mapHeight, child: map),
                        SizedBox(
                          height: ReportsDeskMetrics.mapSideCompactHeight,
                          child: sidePanel,
                        ),
                      ],
                    ),
            );
          },
        ),
        const SizedBox(height: ReportsDeskMetrics.toolbarGap * 2),
        _MapAccuracyNote(data: data, includeFinished: includeFinished),
      ],
    );
  }
}

class _MapFrame extends StatelessWidget {
  const _MapFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: DashColors.surface,
      borderRadius: BorderRadius.circular(DashMetrics.panelRadius),
      border: Border.all(color: DashColors.outline),
      boxShadow: DashShadows.rest,
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(DashMetrics.panelRadius),
      child: child,
    ),
  );
}

class _ReportsMapList extends StatelessWidget {
  const _ReportsMapList({required this.reports, required this.onSelect});

  final List<DamageReport> reports;
  final ValueChanged<DamageReport> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Text('Reports on the map', style: DashText.sectionTitle),
            ),
            Semantics(
              label:
                  '${reports.length} geo-tagged report'
                  '${reports.length == 1 ? '' : 's'}',
              child: Text(
                '${reports.length}',
                style: DashText.meta.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
      Divider(height: 1, color: DashColors.divider),
      Expanded(
        child: ListView.separated(
          itemCount: reports.length,
          itemBuilder: (context, index) => _MapReportRow(
            report: reports[index],
            onSelect: () => onSelect(reports[index]),
          ),
          separatorBuilder: (_, _) => Divider(
            height: 1,
            indent: 12,
            endIndent: 12,
            color: DashColors.divider,
          ),
        ),
      ),
    ],
  );
}

class _MapReportRow extends StatefulWidget {
  const _MapReportRow({required this.report, required this.onSelect});

  final DamageReport report;
  final VoidCallback onSelect;

  @override
  State<_MapReportRow> createState() => _MapReportRowState();
}

class _MapReportRowState extends State<_MapReportRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final thumbnail = report.photoUrls.isEmpty
        ? Container(
            width: ReportsDeskMetrics.thumbnailSize,
            height: ReportsDeskMetrics.thumbnailSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DashColors.track,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: DashColors.divider),
            ),
            child: ShellIcon(
              ShellIcons.reports,
              color: AppColors.textSecondary,
              size: 18,
            ),
          )
        : PhotoThumbnail(
            url: report.photoUrls.first,
            width: ReportsDeskMetrics.thumbnailSize,
            height: ReportsDeskMetrics.thumbnailSize,
            semanticLabel: 'Photo for ${report.title}',
          );

    return Tooltip(
      message: 'Show ${report.title} on the map',
      child: Semantics(
        button: true,
        label: 'Show ${report.title} on the map',
        child: InkWell(
          onTap: widget.onSelect,
          onFocusChange: (focused) {
            if (_focused != focused) setState(() => _focused = focused);
          },
          mouseCursor: SystemMouseCursors.click,
          hoverColor: DashColors.hoverFill,
          focusColor: DashColors.focusRing.withValues(alpha: 0.08),
          child: Container(
            foregroundDecoration: _focused
                ? BoxDecoration(
                    border: Border.all(
                      color: DashColors.focusRing,
                      width: ReportsDeskMetrics.focusWidth,
                    ),
                  )
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: thumbnail,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashText.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        placeOf(report),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashText.caption,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DashboardStatusChip(report.status),
                          PriorityIndicator(
                            level: report.effectivePriority,
                            confirmed: report.isPriorityConfirmed,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedReportDetails extends StatelessWidget {
  const _SelectedReportDetails({required this.report, required this.onBack});

  final DamageReport report;
  final VoidCallback onBack;

  static final _filed = DateFormat('MMM d, y · h:mm a');

  @override
  Widget build(BuildContext context) {
    final coordinates = report.coordinates!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text('Selected report', style: DashText.sectionTitle),
              ),
              TextButton(
                onPressed: onBack,
                style: reportsDeskToolbarButtonStyle(),
                child: const Text('All reports'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: DashColors.divider),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DisplayId.report(report.id), style: DashText.caption),
                const SizedBox(height: 4),
                Text(report.title, style: DashText.sectionTitle),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DashboardStatusChip(report.status),
                    PriorityIndicator(
                      level: report.effectivePriority,
                      confirmed: report.isPriorityConfirmed,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _MapDetailField(
                  label: 'Facility',
                  value: report.facilityName ?? 'Not given',
                ),
                const SizedBox(height: 12),
                _MapDetailField(
                  label: 'Location description',
                  value: report.locationDescription ?? 'Not given',
                ),
                const SizedBox(height: 12),
                _MapDetailField(
                  label: 'Geo-tag',
                  value:
                      '${coordinates.latitude.toStringAsFixed(5)}, '
                      '${coordinates.longitude.toStringAsFixed(5)}',
                ),
                const SizedBox(height: 12),
                _MapDetailField(
                  label: 'Reported',
                  value:
                      '${report.reporterName} · '
                      '${_filed.format(report.submittedAt.toLocal())}',
                ),
                const SizedBox(height: 16),
                Text('Photo evidence', style: DashText.meta),
                const SizedBox(height: 8),
                if (report.photoUrls.isEmpty)
                  Text('No photos were attached.', style: DashText.caption)
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final url in report.photoUrls.take(2))
                        PhotoThumbnail(
                          url: url,
                          width: 112,
                          height: 84,
                          semanticLabel: 'Photo evidence for ${report.title}',
                        ),
                    ],
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: ReportsDeskMetrics.mainActionHeight,
                  child: FilledButton(
                    onPressed: () =>
                        context.go(RoutePaths.adminReportDetailFor(report.id)),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryFill,
                      foregroundColor: AppColors.textOnDark,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          ReportsDeskMetrics.controlRadius,
                        ),
                      ),
                    ),
                    child: Text('Open report', style: DashText.button),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MapDetailField extends StatelessWidget {
  const _MapDetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: DashText.meta),
      const SizedBox(height: 2),
      Text(value, style: DashText.body),
    ],
  );
}

class _MapAccuracyNote extends StatelessWidget {
  const _MapAccuracyNote({required this.data, required this.includeFinished});

  final ReportMapData data;
  final bool includeFinished;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Tooltip(
        message:
            'A report pin marks the phone location when submitted. It may '
            'be inaccurate indoors or where the signal is weak.',
        child: Semantics(
          label:
              'Map accuracy: report pins mark the phone location when '
              'submitted and may be inaccurate indoors or where the signal '
              'is weak.',
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShellIcon(ShellIcons.help, color: AppColors.textMuted, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pins can be imprecise indoors. Verify with the facility '
                  'and report details.',
                  style: DashText.caption,
                ),
              ),
            ],
          ),
        ),
      ),
      if (data.withoutGeoTag > 0) ...[
        const SizedBox(height: 4),
        Text(
          '${data.withoutGeoTag} '
          '${includeFinished ? '' : 'open '}'
          'report${data.withoutGeoTag == 1 ? ' has' : 's have'} no geo-tag.',
          style: DashText.caption,
        ),
      ],
    ],
  );
}

class _MapEmptyState extends StatelessWidget {
  const _MapEmptyState({required this.includeFinished});

  final bool includeFinished;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(DashMetrics.cardPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShellIcon(ShellIcons.noResults, color: AppColors.textMuted, size: 28),
          const SizedBox(height: 12),
          Text(
            includeFinished
                ? 'No reports have a geo-tag to show.'
                : 'No open reports have a geo-tag to show.',
            style: DashText.body,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _MapLoadingState extends StatelessWidget {
  const _MapLoadingState();

  @override
  Widget build(BuildContext context) => Skeleton(
    child: _MapFrame(
      child: Row(
        children: [
          const Expanded(
            flex: 2,
            child: SkeletonBox(height: ReportsDeskMetrics.mapHeight, radius: 0),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Skeleton.lines(lines: 5, gap: 16),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MapErrorState extends StatelessWidget {
  const _MapErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _MapFrame(
    child: SizedBox(
      height: ReportsDeskMetrics.mapStateHeight,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(DashMetrics.cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, style: DashText.body, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRetry,
                style: reportsDeskToolbarButtonStyle(),
                child: Text('Try again', style: DashText.button),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ReportsDesktopMapCanvas extends ConsumerStatefulWidget {
  const _ReportsDesktopMapCanvas({
    required this.reports,
    required this.buildings,
    required this.selectedId,
    required this.onSelect,
    this.onOpenFullscreen,
    this.onOpenReport,
  });

  final List<DamageReport> reports;
  final List<Building> buildings;
  final String? selectedId;
  final ValueChanged<DamageReport> onSelect;
  final VoidCallback? onOpenFullscreen;

  /// What a popup's Open report does; by default, goes to the report.
  final ValueChanged<DamageReport>? onOpenReport;

  @override
  ConsumerState<_ReportsDesktopMapCanvas> createState() =>
      _ReportsDesktopMapCanvasState();
}

class _ReportsDesktopMapCanvasState
    extends ConsumerState<_ReportsDesktopMapCanvas> {
  final _controller = MapController();

  /// The report whose popup is open; null when none is.
  String? _popupId;

  static const _closeZoom = 17.0;

  List<LatLng> get _points => [
    for (final report in widget.reports)
      LatLng(report.coordinates!.latitude, report.coordinates!.longitude),
    for (final building in widget.buildings)
      if (building.coordinates case final point?)
        LatLng(point.latitude, point.longitude),
  ];

  /// The whole campus, and every pin the map can be moved to: the camera
  /// cannot leave the campus (2026-12-08), so a pin far off it is not
  /// fitted.
  CameraFit get _fitAll => CameraFit.coordinates(
    coordinates: [
      ...dorsuMainCampusBoundary,
      for (final point in _points)
        if (campusCameraBounds.contains(point)) point,
    ],
    padding: MapKeyCard.fitPadding(
      _controller.camera.size,
      keyOpen: MapKeyCard.isOpen(
        ref.read(mapPinFilterProvider),
        _controller.camera.size,
      ),
    ),
    maxZoom: _closeZoom,
  );

  @override
  void didUpdateWidget(_ReportsDesktopMapCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedId == null ||
        widget.selectedId == oldWidget.selectedId) {
      return;
    }
    for (final report in widget.reports) {
      if (report.id != widget.selectedId) continue;
      _controller.move(
        LatLng(report.coordinates!.latitude, report.coordinates!.longitude),
        math.max(_controller.camera.zoom, _closeZoom),
      );
      return;
    }
  }

  void _zoomBy(double step) {
    final camera = _controller.camera;
    _controller.move(
      camera.center,
      (camera.zoom + step).clamp(campusMinZoom, campusMaxZoom),
    );
  }

  void _showAll() => _controller.fitCamera(_fitAll);

  void _pressed(DamageReport report) {
    widget.onSelect(report);
    setState(() => _popupId = report.id);
  }

  void _closePopup() {
    if (_popupId != null) setState(() => _popupId = null);
  }

  void _openReport(DamageReport report) {
    final open = widget.onOpenReport;
    if (open != null) {
      open(report);
    } else {
      context.go(RoutePaths.adminReportDetailFor(report.id));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(mapPinFilterProvider);
    final selectedId = widget.selectedId;
    final shown = [
      for (final report in widget.reports)
        if (filter.shows(report)) report,
    ];
    final orderedReports = [
      for (final report in shown)
        if (report.id != selectedId) report,
      for (final report in shown)
        if (report.id == selectedId) report,
    ];
    final popup = shown.where((report) => report.id == _popupId).firstOrNull;
    final outsideCampus = widget.reports
        .where(
          (report) => !isInsideDorsuCampus(
            LatLng(report.coordinates!.latitude, report.coordinates!.longitude),
          ),
        )
        .length;
    // Fullscreen is the one without a way to open fullscreen.
    final wheelZooms = widget.onOpenFullscreen == null;

    return Semantics(
      container: true,
      label:
          'Interactive campus map with ${widget.reports.length} '
          'geo-tagged reports and ${widget.buildings.length} pinned buildings',
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: dorsuCampusCenter,
                initialZoom: _closeZoom,
                // On the campus outline, and kept on it (2026-12-08).
                initialCameraFit: campusCameraFit(
                  padding: MapKeyCard.fitPadding(
                    constraints.biggest,
                    keyOpen: MapKeyCard.isOpen(filter, constraints.biggest),
                  ),
                ),
                minZoom: campusMinZoom,
                maxZoom: campusMaxZoom,
                cameraConstraint: campusCameraConstraint,
                // In the page, no zoom by the mouse wheel (2026-12-19): the
                // page scrolls, and the wheel over the map zoomed it instead
                // of moving on down the page. Zoom in and Zoom out are on
                // the map, and a drag or a double click still work. The
                // fullscreen map, with no page behind it, keeps the wheel.
                interactionOptions: InteractionOptions(
                  flags: wheelZooms
                      ? InteractiveFlag.all & ~InteractiveFlag.rotate
                      : InteractiveFlag.all &
                            ~InteractiveFlag.rotate &
                            ~InteractiveFlag.scrollWheelZoom,
                ),
                onTap: (_, _) => _closePopup(),
              ),
              children: [
                ref.watch(mapTileLayerProvider),
                const CampusBoundaryLayer(),
                MarkerLayer(
                  markers: [
                    if (filter.buildings)
                      for (final building in widget.buildings)
                        if (building.coordinates case final point?)
                          Marker(
                            point: LatLng(point.latitude, point.longitude),
                            width: _DesktopBuildingMarker.size,
                            height: _DesktopBuildingMarker.size,
                            child: _DesktopBuildingMarker(building: building),
                          ),
                    for (final report in orderedReports)
                      Marker(
                        point: LatLng(
                          report.coordinates!.latitude,
                          report.coordinates!.longitude,
                        ),
                        width: ReportMapPin.width,
                        height: ReportMapPin.height,
                        // The whole marker above its point, so the pin's
                        // tip marks the spot (bottomCenter put it below).
                        alignment: Alignment.topCenter,
                        child: ReportMapPin(
                          report: report,
                          selected: report.id == selectedId,
                          onTap: () => _pressed(report),
                        ),
                      ),
                  ],
                ),
                if (popup != null)
                  ReportPinPopupLayer(
                    report: popup,
                    pinHeight: ReportMapPin.height,
                    onClose: _closePopup,
                    onOpen: () => _openReport(popup),
                  ),
                const Align(
                  alignment: Alignment.bottomRight,
                  child: _DesktopMapAttribution(),
                ),
              ],
            ),
            // Top-left since 2026-12-08: the key has the top-right corner.
            Positioned(
              top: 12,
              left: 12,
              child: _DesktopMapControls(
                onZoomIn: () => _zoomBy(1),
                onZoomOut: () => _zoomBy(-1),
                onShowAll: _showAll,
                onOpenFullscreen: widget.onOpenFullscreen,
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: MapKeyCard(
                buildingMarker: const _DesktopBuildingGlyph(),
                outsideCampus: outsideCampus,
                openByDefault: MapKeyCard.opensOn(constraints.biggest),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopMapControls extends StatelessWidget {
  const _DesktopMapControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onShowAll,
    this.onOpenFullscreen,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onShowAll;
  final VoidCallback? onOpenFullscreen;

  @override
  Widget build(BuildContext context) {
    final controls = <Widget>[
      _MapControlButton(label: 'Zoom in', onPressed: onZoomIn),
      _MapControlButton(label: 'Zoom out', onPressed: onZoomOut),
      _MapControlButton(
        label: 'Show all',
        tooltip: 'Show every report and building marker',
        onPressed: onShowAll,
      ),
      if (onOpenFullscreen != null)
        _MapControlButton(
          label: 'Fullscreen',
          tooltip: 'Open fullscreen map',
          onPressed: onOpenFullscreen!,
        ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(ReportsDeskMetrics.controlRadius),
        boxShadow: DashShadows.overlay,
      ),
      child: Padding(
        padding: const EdgeInsets.all(ReportsDeskMetrics.popoverPadding),
        child: Wrap(
          spacing: ReportsDeskMetrics.toolbarGap,
          runSpacing: ReportsDeskMetrics.toolbarGap,
          children: controls,
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final String label;
  final String? tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? label,
    child: OutlinedButton(
      onPressed: onPressed,
      style: reportsDeskToolbarButtonStyle(),
      child: Text(label, maxLines: 1, softWrap: false, style: DashText.button),
    ),
  );
}

class _DesktopMapAttribution extends StatelessWidget {
  const _DesktopMapAttribution();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: DashColors.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Text(
        '© OpenStreetMap contributors',
        style: DashText.caption.copyWith(color: AppColors.textPrimary),
      ),
    ),
  );
}

class _DesktopBuildingMarker extends StatelessWidget {
  const _DesktopBuildingMarker({required this.building});

  final Building building;

  static const double size = 28;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: building.name,
    child: Semantics(
      label: 'Pinned building: ${building.name}',
      image: true,
      child: const _DesktopBuildingGlyph(),
    ),
  );
}

/// How a building's pin is drawn; the map's key shows it too.
class _DesktopBuildingGlyph extends StatelessWidget {
  const _DesktopBuildingGlyph();

  @override
  Widget build(BuildContext context) => Container(
    width: _DesktopBuildingMarker.size,
    height: _DesktopBuildingMarker.size,
    decoration: BoxDecoration(
      color: BrandColors.white,
      shape: BoxShape.circle,
      border: Border.all(color: BrandColors.navy800, width: 2),
    ),
    alignment: Alignment.center,
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: BrandColors.navy800,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

void _showFullscreenMap(
  BuildContext context, {
  required List<DamageReport> reports,
  required List<Building> buildings,
  required ValueChanged<DamageReport> onSelect,
}) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: _FullscreenMapDialog(
        reports: reports,
        buildings: buildings,
        onSelect: onSelect,
      ),
    ),
  );
}

class _FullscreenMapDialog extends ConsumerWidget {
  const _FullscreenMapDialog({
    required this.reports,
    required this.buildings,
    required this.onSelect,
  });

  final List<DamageReport> reports;
  final List<Building> buildings;
  final ValueChanged<DamageReport> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: AppColors.pageBackground,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(DashMetrics.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Campus map', style: DashText.pageTitle)),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: reportsDeskToolbarButtonStyle(),
                  child: Text('Close map', style: DashText.button),
                ),
              ],
            ),
            const SizedBox(height: DashMetrics.bodyGap),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(DashMetrics.panelRadius),
                child: _ReportsDesktopMapCanvas(
                  reports: reports,
                  buildings: buildings,
                  selectedId: ref.watch(selectedMapReportProvider),
                  onSelect: onSelect,
                  // Out of the dialog first, then to the report.
                  onOpenReport: (report) {
                    final router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    router.go(RoutePaths.adminReportDetailFor(report.id));
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
