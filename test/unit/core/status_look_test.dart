import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/core/enums/report_status.dart';
import 'package:gsuhub/core/enums/work_order_status.dart';
import 'package:gsuhub/core/widgets/status_chip.dart';
import 'package:material_ui/material_ui.dart';

/// Every status its own colour and icon, readable (2026-12-01).
void main() {
  // WCAG 2.x relative luminance and contrast ratio.
  double luminance(Color c) {
    double channel(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(c.r) +
        0.7152 * channel(c.g) +
        0.0722 * channel(c.b);
  }

  double contrast(Color a, Color b) {
    final (la, lb) = (luminance(a), luminance(b));
    final (hi, lo) = la > lb ? (la, lb) : (lb, la);
    return (hi + 0.05) / (lo + 0.05);
  }

  final looks = <String, StatusLook>{
    for (final status in ReportStatus.values)
      'report ${status.name}': StatusLook.of(status),
    for (final status in WorkOrderStatus.values)
      'work order ${status.name}': StatusLook.ofWorkOrder(status),
    'scheduled': StatusLook.ofRequestor(
      ReportStatus.approved,
      rescheduled: true,
    ),
  };

  test('ink on its fill passes WCAG AA (4.5:1) for every status', () {
    for (final MapEntry(key: name, value: look) in looks.entries) {
      expect(
        contrast(look.ink, look.fill),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
    }
  });

  test('white on the ink passes too: the faculty app\'s status pill', () {
    for (final MapEntry(key: name, value: look) in looks.entries) {
      expect(
        contrast(Colors.white, look.ink),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
    }
  });

  test('each status in the lifecycle has its own colour and icon', () {
    const lifecycle = [
      ReportStatus.submitted,
      ReportStatus.underReview,
      ReportStatus.approved,
      ReportStatus.assigned,
      ReportStatus.inProgress,
      ReportStatus.forReview,
      ReportStatus.completed,
      ReportStatus.closed,
      ReportStatus.rejected,
    ];
    final inks = {for (final s in lifecycle) StatusLook.of(s).ink};
    final icons = {for (final s in ReportStatus.values) StatusLook.of(s).icon};
    expect(inks, hasLength(lifecycle.length));
    expect(icons, hasLength(ReportStatus.values.length));
  });

  test('the same word is the same colour in every app', () {
    // The faculty app's "In Progress" is IN PROGRESS's amber, whichever
    // of the four working statuses it stands for.
    for (final status in [
      ReportStatus.approved,
      ReportStatus.assigned,
      ReportStatus.inProgress,
      ReportStatus.forReview,
    ]) {
      expect(
        StatusLook.ofRequestor(status).ink,
        StatusLook.of(ReportStatus.inProgress).ink,
      );
    }
    expect(
      StatusLook.ofWorkOrder(WorkOrderStatus.forReview).ink,
      StatusLook.of(ReportStatus.forReview).ink,
    );
    expect(
      StatusLook.ofRequestor(ReportStatus.underReview).ink,
      StatusLook.of(ReportStatus.underReview).ink,
    );
  });

  testWidgets('a chip shows its status in words and an icon', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              StatusChip.report(ReportStatus.forReview),
              StatusChip.workOrder(WorkOrderStatus.pending),
              StatusChip.requestor(ReportStatus.approved, rescheduled: true),
            ],
          ),
        ),
      ),
    );

    expect(find.text('FOR REVIEW'), findsOneWidget);
    expect(find.byIcon(Icons.fact_check_outlined), findsOneWidget);
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.byIcon(Icons.event_outlined), findsOneWidget);
    final label = tester.widget<Text>(find.text('FOR REVIEW'));
    expect(label.style?.color, StatusLook.of(ReportStatus.forReview).ink);
  });
}
