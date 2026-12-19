import 'package:flutter/material.dart';

import '../../../core/constants/breakpoints.dart';
import '../../../core/widgets/page_header.dart';
import 'widgets/help_parts.dart';

/// Help for administrators (2026-12-02), from the header's account menu:
/// the console's everyday jobs, step by step, in the words its buttons
/// use. Plain text kept here, like the faculty app's Help: it changes
/// with the console, so check it when a button's name changes.
class AdminHelpScreen extends StatelessWidget {
  const AdminHelpScreen({super.key, this.extra = const []});

  /// More sections under the guides, such as the tour's replay.
  final List<Widget> extra;

  static const double _maxWidth = 820;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.all(Breakpoints.gutter(context)),
    child: Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeader(
              title: 'Help',
              subtitle: 'Short guides to the jobs you do most in the console.',
            ),
            const SizedBox(height: PageHeader.gapBelow),
            ..._guides,
            for (final section in extra) ...[
              const SizedBox(height: 16),
              section,
            ],
            const SizedBox(height: 16),
            const HelpSection(
              icon: Icons.support_agent_rounded,
              title: 'Getting help',
              children: [
                HelpParagraph(
                  'Something not working as described here? Note the '
                  'report or work order number and what you pressed, and '
                  'tell the support contact below.',
                ),
                SupportContactDetails(),
                HelpParagraph(
                  'No contact shown? Add one in Settings, on the Support '
                  'contact tab.',
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  static const List<Widget> _guides = [
    HelpSection(
      icon: Icons.history_rounded,
      title: 'Looking back at a day, week, month, quarter or year',
      children: [
        HelpStep(
          number: 1,
          text:
              'On the Dashboard, choose Daily, Weekly, Monthly, Quarterly, '
              'Yearly or Custom under the title. Every number and chart on '
              'the page counts that period.',
        ),
        HelpStep(
          number: 2,
          text:
              'Press ‹ beside it for the one before, and › to come forward '
              'again. Press the dates between them to pick another day, '
              'week, month, quarter or year.',
        ),
        HelpStep(
          number: 3,
          text:
              'The Report log, further down, lists what was submitted, '
              'reviewed and completed in that period, newest first. Press '
              'an entry to open its report or work order.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.fact_check_rounded,
      title: 'Reviewing and approving a report',
      children: [
        HelpStep(
          number: 1,
          text:
              'Open Work Order Reports. New Pending reports are at the top, the '
              'newest first, whatever their priority. Press one, or its '
              'View button. Once its review starts it moves to its place '
              'by priority.',
        ),
        HelpStep(
          number: 2,
          text: 'Step 1: press Start review. The report becomes Under Review.',
        ),
        HelpStep(
          number: 3,
          text:
              'Step 2: check the damage type and priority GSUhub suggested, '
              'change them if needed, and press Confirm and approve. With '
              'nothing to change, press it anyway: it approves the report '
              'as shown. Or press Reject and pick a reason. A report that '
              'repeats an earlier one can be merged into it instead.',
        ),
        HelpStep(
          number: 4,
          text:
              'Step 3: assign the work or schedule it (below). Changed your '
              'mind? Back to step 2 undoes the approval so you can change the '
              'type or priority; Back to step 1 returns a report to Pending. '
              'Once someone is assigned, there is no going back.',
        ),
        HelpParagraph(
          'The three steps at the top of the report page show which one is '
          'next.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.assignment_ind_rounded,
      title: 'Assigning or scheduling the work',
      children: [
        HelpStep(
          number: 1,
          text:
              'On an approved report, press Assign or schedule at the top, '
              'or go to the assignment section under it. From Work '
              'Order Reports, the row menu\'s Assign or schedule opens it '
              'directly.',
        ),
        HelpStep(
          number: 2,
          text:
              'To start now, pick a Utility person and press Assign. A work '
              'order is made and they are told.',
        ),
        HelpStep(
          number: 3,
          text:
              'To do it later, press Schedule and pick a working day. '
              'Saturdays, Sundays and the holidays in Settings cannot be '
              'picked.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.event_repeat_rounded,
      title: 'Rescheduling or reassigning a work order',
      children: [
        HelpStep(
          number: 1,
          text: 'Open Work Order Management and press the work order.',
        ),
        HelpStep(
          number: 2,
          text:
              'Press Reschedule to move it to another working day, or '
              'Reassign staff to give it to someone else.',
        ),
        HelpStep(
          number: 3,
          text:
              'When the work is done, read the accomplishment report, then '
              'press Approve and sign off, or Send back for rework.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.pause_circle_rounded,
      title: 'Putting work on hold, and resuming it',
      children: [
        HelpStep(
          number: 1,
          text:
              'On the Work Order Management board, drag an In progress card '
              'onto On hold. Or press its ⋮ and Put on hold, or open the '
              'work order and press Put on hold.',
        ),
        HelpStep(
          number: 2,
          text:
              'Pick what the work is waiting for: parts, equipment, access, '
              'or Other with a few words. The technician is told to stop, '
              'and the requestor sees the reason on their report.',
        ),
        HelpStep(
          number: 3,
          text:
              'To carry on, drag the card back onto In progress, or press '
              'Resume work. The technician is told to carry on.',
        ),
        HelpParagraph(
          'Only work in progress can go on hold. GSU can hold it before '
          'the technician has recorded a diagnosis; a technician records '
          'one first.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.inventory_2_rounded,
      title: 'Managing materials and tools',
      children: [
        HelpStep(
          number: 1,
          text:
              'Open Inventory Management. Materials, Requests and Tools '
              'each have a tab.',
        ),
        HelpStep(
          number: 2,
          text:
              'On Materials, press Add material for a new item, or Record '
              'delivery when stock arrives. Items at or below their alert '
              'level are marked low.',
        ),
        HelpStep(
          number: 3,
          text:
              'On Requests, approve or decline what Utility personnel asked '
              'for.',
        ),
        HelpStep(
          number: 4,
          text:
              'On Tools, press Add new tool. Each tool gets a QR label to '
              'print; staff scan it to borrow and return the tool.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.apartment_rounded,
      title: 'Adding buildings and rooms',
      children: [
        HelpStep(number: 1, text: 'Open Facilities.'),
        HelpStep(
          number: 2,
          text:
              'Press Add building first, then Add room for each room in it. '
              'Faculty choose from these when they file a report.',
        ),
        HelpStep(
          number: 3,
          text:
              'Print the rooms\x27 QR stickers: Print QR labels on the Rooms '
              'card, or the print button on a building\x27s row for its rooms '
              'only. Stick each one by its room\x27s door. Faculty scan it to '
              'fill in the building and room of a report.',
        ),
      ],
    ),
    SizedBox(height: 16),
    HelpSection(
      icon: Icons.download_rounded,
      title: 'Exporting reports',
      children: [
        HelpStep(
          number: 1,
          text:
              'For one report, open the ⋯ menu on its row in Work Order Reports, '
              'or open the report, and press Export work order. It saves '
              "GSU's Work Order Form as a PDF, filled with what has been done.",
        ),
        HelpStep(
          number: 2,
          text:
              'A report that is not completed or closed asks first: its form '
              'has only the steps done so far, and the rest stays blank.',
        ),
        HelpStep(
          number: 3,
          text:
              'For a whole period, open Analytics, choose the period, press '
              'Export data and pick CSV, Excel or PDF.',
        ),
      ],
    ),
  ];
}
