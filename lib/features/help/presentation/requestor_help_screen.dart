import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/routing/route_paths.dart';
import '../../../shells/mobile/mobile_title_row.dart';
import '../../../shells/requestor/requestor_shell.dart';
import 'widgets/help_parts.dart';

/// Help for faculty and staff (2026-11-26), opened from the question mark
/// in the header: how to send a report, what each status means, how to
/// scan a room's QR code (back 2026-12-10), and who to ask at GSU.
///
/// Plain text, kept here rather than in the database: it changes with the
/// app, not with the day's data. The wording follows what the app shows
/// (the form's fields, the chips, the timeline), so check it when those
/// change.
class RequestorHelpScreen extends StatelessWidget {
  const RequestorHelpScreen({super.key});

  void _leave(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(RoutePaths.staffHome);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MobileTitleRow(title: 'Help', onBack: () => _leave(context)),
      Expanded(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            14,
            16,
            14,
            requestorBottomInset(context),
          ),
          children: [
            const HelpSection(
              icon: Icons.add_circle_outline_rounded,
              title: 'Sending a damage report',
              children: [
                HelpStep(
                  number: 1,
                  text:
                      'Tap the gold + in the middle of the bar at the bottom. '
                      'The camera opens.',
                ),
                HelpStep(
                  number: 2,
                  text:
                      'Take a photo of the damage with the round button, or '
                      'pick one from the gallery with the button on the left. '
                      'Add up to 5, then tap the check on the right.',
                ),
                HelpStep(
                  number: 3,
                  text:
                      'Write the problem as on GSU\'s Work Order Form: a few '
                      'words, such as "Broken ceiling fan", then what is '
                      'wrong (what is broken, where exactly, and since when). '
                      'Add the date you need it fixed by if there is one.',
                ),
                HelpStep(
                  number: 4,
                  text:
                      'Under "Helps GSU sort it", pick the damage type and '
                      'how urgent it is. Not sure of the type? Choose "Not '
                      'sure" and GSU will decide. Tap Next.',
                ),
                HelpStep(
                  number: 5,
                  text:
                      'Choose the classroom or office: the building and the '
                      'room, or check the ones the QR code filled in. Switch '
                      'on the location if you want your GPS position sent '
                      'with the report.',
                ),
                HelpStep(
                  number: 6,
                  text:
                      'Tap Submit Report. You can follow it under Feed, and '
                      'you will get a notification at every step. Once it '
                      'is finished, it moves to History.',
                ),
              ],
            ),
            const SizedBox(height: 16),
            HelpSection(
              icon: Icons.flag_rounded,
              title: 'What each status means',
              children: [
                _Status(
                  name: 'Pending',
                  color: AppColors.statusSubmittedInk,
                  meaning:
                      'GSU has received your report and has not opened it '
                      'yet.',
                ),
                _Status(
                  name: 'Under Review',
                  color: AppColors.statusUnderReviewInk,
                  meaning:
                      'GSU is checking it: confirming the damage type and '
                      'how urgent it is.',
                ),
                _Status(
                  name: 'Approved',
                  color: AppColors.statusApprovedInk,
                  meaning:
                      'GSU has accepted it, and the repair is being '
                      'planned.',
                ),
                _Status(
                  name: 'Scheduled',
                  color: AppColors.statusApprovedInk,
                  meaning:
                      'GSU has set a date for the work. The report shows the '
                      'date and why.',
                ),
                _Status(
                  name: 'Assigned',
                  color: AppColors.statusAssignedInk,
                  meaning: 'Maintenance staff have been given the job.',
                ),
                _Status(
                  name: 'In Progress',
                  color: AppColors.statusWorkingInk,
                  meaning:
                      'The staff are working on it. When they finish, GSU '
                      'checks the work.',
                ),
                _Status(
                  name: 'Completed',
                  color: AppColors.statusCompletedInk,
                  meaning:
                      'The repair is done and checked. You can rate the '
                      'service on the report.',
                ),
                _Status(
                  name: 'Rejected',
                  color: AppColors.statusRejectedInk,
                  meaning:
                      'GSU did not accept the report, for example because '
                      'it was already reported. The report shows the '
                      'reason.',
                ),
                const SizedBox(height: 4),
                Text(
                  'In Feed, Approved and Assigned reports show '
                  'as In Progress. Open a report to see each step on its '
                  'timeline.',
                  style: AppTextStyles.signUpLabel,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const HelpSection(
              icon: Icons.qr_code_scanner_rounded,
              title: 'Scanning a room\x27s QR code',
              children: [
                HelpStep(
                  number: 1,
                  text:
                      'Rooms carry a GSUhub QR sticker by the door. Tap the '
                      'gold + to open the camera.',
                ),
                HelpStep(
                  number: 2,
                  text:
                      'Tap Scan room QR at the top, and point the camera at '
                      'the sticker.',
                ),
                HelpStep(
                  number: 3,
                  text:
                      'When the room shows with a check, the camera goes back '
                      'to Photo by itself. Take the photos of the damage.',
                ),
                HelpStep(
                  number: 4,
                  text:
                      'On the Location step the building and room are filled '
                      'in, marked From QR scan. Forgot to scan? Tap Scan room '
                      'QR there.',
                ),
              ],
            ),
            const SizedBox(height: 16),
            const HelpSection(
              icon: Icons.support_agent_rounded,
              title: 'Contacting GSU',
              children: [
                HelpParagraph(
                  'Reports are handled by the General Services Unit (GSU). '
                  'For a question about a report, about your account, or '
                  'about the app, go to the GSU Administrator\'s Office.',
                ),
                // The office, phone and email an administrator saved in
                // Settings (2026-12-02); nothing while none are.
                SupportContactDetails(),
                HelpParagraph(
                  'If the damage is dangerous right now, such as exposed '
                  'wires, a gas smell or flooding, keep people away and tell '
                  'the GSU office in person as well as sending a report.',
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

/// A status, its colour as on the chips, and what it means.
class _Status extends StatelessWidget {
  const _Status({
    required this.name,
    required this.color,
    required this.meaning,
  });

  final String name;
  final Color color;
  final String meaning;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$name. ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: meaning),
              ],
            ),
            style: AppTextStyles.trackingBody,
          ),
        ),
      ],
    ),
  );
}
