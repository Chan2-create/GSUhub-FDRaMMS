import '../../facilities/data/models/facility.dart';
import '../../inventory/data/models/inventory_item.dart';
import '../../tools/data/models/tool.dart';

/// One printed sticker (Objective 6.C; §3.4 "QR code generation"): the
/// code the scanners read, and two lines saying what it is stuck on. Tools,
/// materials and rooms carry them.
class QrLabel {
  const QrLabel({required this.code, required this.title, this.subtitle});

  /// A material's label: its name, and category and size.
  factory QrLabel.material(InventoryItem item) => QrLabel(
    code: item.qrCode,
    title: item.name,
    subtitle: [item.category, ?item.specification].join(' · '),
  );

  factory QrLabel.tool(Tool tool) =>
      QrLabel(code: tool.qrCode, title: tool.name, subtitle: tool.toolCode);

  /// A room's label (back 2026-12-10, for the faculty app's Scan room QR):
  /// the room, and its building. Equipment labels went on 2026-12-09.
  factory QrLabel.facility(Facility facility) => QrLabel(
    code: facility.qrCode,
    title: facility.roomIdentifier ?? facility.name,
    subtitle: facility.buildingName,
  );

  /// What the QR code encodes, printed under it too.
  final String code;
  final String title;
  final String? subtitle;
}
