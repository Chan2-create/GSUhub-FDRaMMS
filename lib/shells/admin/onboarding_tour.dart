import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/di/repository_providers.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/result.dart';
import '../../core/widgets/motion.dart';
import '../../features/preferences/data/models/admin_preferences.dart';
import '../../features/preferences/presentation/preferences_providers.dart';

/// What the tour points at (2026-12-02). Each is put on its widget where
/// that widget is drawn; a step whose target is not on screen (the
/// sidebar behind a phone's menu button) shows its card in the middle.
abstract final class TourTargets {
  static final GlobalKey sidebar = GlobalKey(debugLabel: 'tour sidebar');
  static final GlobalKey dashboardCards = GlobalKey(
    debugLabel: 'tour dashboard cards',
  );
  static final GlobalKey reportsNav = GlobalKey(debugLabel: 'tour reports');
  static final GlobalKey workOrdersNav = GlobalKey(
    debugLabel: 'tour work orders',
  );
  static final GlobalKey help = GlobalKey(debugLabel: 'tour help');

  /// The sidebar item's key for the tour, or null for items it skips.
  static GlobalKey? forNav(String path) => switch (path) {
    RoutePaths.adminReports => reportsNav,
    RoutePaths.adminWorkOrders => workOrdersNav,
    _ => null,
  };
}

/// One step: what it says, and what it points at.
class TourStep {
  const TourStep(this.title, this.body, [this.target]);

  final String title;
  final String body;
  final GlobalKey? target;
}

/// The first-time tour for a new administrator: six short steps.
final List<TourStep> tourSteps = [
  TourStep(
    'The sidebar',
    'Every part of the console is here, in three groups: Overview, '
        'Management and System.',
    TourTargets.sidebar,
  ),
  TourStep(
    'The dashboard\'s cards',
    'They count the reports filed in the period you choose. Press a card '
        'to see the reports behind its number.',
    TourTargets.dashboardCards,
  ),
  TourStep(
    'Work Order Reports',
    'Every report from faculty and staff, the most urgent first. Filter '
        'and search the list, and save the filters you use often.',
    TourTargets.reportsNav,
  ),
  const TourStep(
    'Review, then assign',
    'Open a report and follow its three steps: Start review, Confirm and '
        'approve (or Reject), then assign a Utility person or schedule a '
        'working day. Each step has a Back button until someone is '
        'assigned.',
  ),
  TourStep(
    'Work Order Management',
    'Follow the work once it is assigned: reschedule or reassign it, and '
        'sign off the finished job.',
    TourTargets.workOrdersNav,
  ),
  TourStep(
    'Help',
    'Short guides to all of this, and this tour again. Press Ctrl+K (⌘K '
        'on a Mac) any time to go anywhere.',
    TourTargets.help,
  ),
];

/// Which step of the tour is showing, or null when it is not.
class OnboardingTourController extends Notifier<int?> {
  @override
  int? build() => null;

  /// Offered on its own once per session, at most.
  bool _offered = false;

  /// Starts on its own for an administrator who has not seen it, once
  /// their preferences have been read (not while they load, and not if
  /// they cannot be: better no tour than one at every sign-in).
  void offer(AdminPreferences preferences) {
    if (_offered || state != null) return;
    _offered = true;
    if (preferences.tourSeenAt == null) state = 0;
  }

  /// From the start: the Help page's "Take the tour again".
  void start() {
    _offered = true;
    state = 0;
  }

  void next() {
    final step = state;
    if (step == null) return;
    if (step >= tourSteps.length - 1) {
      finish();
    } else {
      state = step + 1;
    }
  }

  void back() {
    final step = state;
    if (step != null && step > 0) state = step - 1;
  }

  /// Finished or skipped: not offered again, on any computer.
  void finish() {
    state = null;
    ref
        .read(adminPreferencesRepositoryProvider)
        .setPreference(
          AdminPreferences.tourSeenAtKey,
          clock.now().toUtc().toIso8601String(),
        );
  }
}

final onboardingTourProvider = NotifierProvider<OnboardingTourController, int?>(
  OnboardingTourController.new,
);

/// The tour over the console: the page dimmed, the step's target lit, and
/// a card with Skip, Back and Next.
class OnboardingTourOverlay extends ConsumerStatefulWidget {
  const OnboardingTourOverlay({super.key});

  static const Key cardKey = ValueKey('onboarding-tour-card');

  @override
  ConsumerState<OnboardingTourOverlay> createState() =>
      _OnboardingTourOverlayState();
}

class _OnboardingTourOverlayState extends ConsumerState<OnboardingTourOverlay> {
  final _next = FocusNode(debugLabel: 'tour next');

  @override
  void initState() {
    super.initState();
    ref.listenManual(adminPreferencesStreamProvider, (_, value) {
      if (value case AsyncData(value: Success(:final value))) {
        ref.read(onboardingTourProvider.notifier).offer(value);
      }
    }, fireImmediately: true);
    ref.listenManual(onboardingTourProvider, (previous, step) {
      if (previous == null && step != null && mounted) {
        // The cards are on the dashboard.
        GoRouter.of(context).go(RoutePaths.adminDashboard);
      }
      if (step != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {});
            _next.requestFocus();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _next.dispose();
    super.dispose();
  }

  /// [target]'s rectangle in this overlay, or null when it is not drawn.
  Rect? _rectOf(GlobalKey? target) {
    final box = target?.currentContext?.findRenderObject();
    final self = context.findRenderObject();
    if (box is! RenderBox || self is! RenderBox || !box.attached) return null;
    if (!box.hasSize || box.size.isEmpty) return null;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: self);
    return topLeft & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final step = ref.watch(onboardingTourProvider);
    if (step == null) return const SizedBox.shrink();
    final controller = ref.read(onboardingTourProvider.notifier);
    final current = tourSteps[step];
    final duration = motionDuration(context, const Duration(milliseconds: 180));

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final lit = _rectOf(current.target)?.inflate(6);
        const cardWidth = 340.0;
        const cardHeight = 230.0;
        final Offset at;
        if (lit == null) {
          at = Offset(
            (size.width - cardWidth) / 2,
            (size.height - cardHeight) / 2,
          );
        } else if (lit.right + 16 + cardWidth <= size.width &&
            lit.width < size.width / 2) {
          // Beside it: the sidebar and its items.
          at = Offset(lit.right + 16, lit.top);
        } else if (lit.bottom + 16 + cardHeight <= size.height) {
          at = Offset(lit.left, lit.bottom + 16);
        } else {
          at = Offset(lit.left, lit.top - 16 - cardHeight);
        }
        final left = at.dx.clamp(16.0, size.width - cardWidth - 16);
        final top = at.dy.clamp(16.0, size.height - cardHeight - 16);

        return Stack(
          children: [
            // The page dimmed around the lit target; a press outside the
            // card does nothing, so the tour is not lost by a stray click.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: CustomPaint(painter: _Dim(lit)),
              ),
            ),
            AnimatedPositioned(
              duration: duration,
              curve: Curves.easeOutCubic,
              left: left,
              top: top,
              width: cardWidth.clamp(0, size.width - 32),
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape):
                      controller.finish,
                  const SingleActivator(LogicalKeyboardKey.arrowRight):
                      controller.next,
                  const SingleActivator(LogicalKeyboardKey.arrowLeft):
                      controller.back,
                },
                child: FocusScope(
                  child: _Card(
                    key: OnboardingTourOverlay.cardKey,
                    step: step,
                    current: current,
                    nextFocus: _next,
                    onSkip: controller.finish,
                    onBack: step == 0 ? null : controller.back,
                    onNext: controller.next,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.step,
    required this.current,
    required this.nextFocus,
    required this.onSkip,
    required this.onBack,
    required this.onNext,
    super.key,
  });

  final int step;
  final TourStep current;
  final FocusNode nextFocus;
  final VoidCallback onSkip;
  final VoidCallback? onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final last = step == tourSteps.length - 1;
    return Material(
      color: AppColors.surface,
      elevation: 8,
      borderRadius: AppRadius.large,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Step ${step + 1} of ${tourSteps.length}',
                style: AppType.bodySmall,
              ),
              const SizedBox(height: 6),
              Semantics(
                header: true,
                child: Text(current.title, style: AppType.subtitle),
              ),
              const SizedBox(height: 8),
              Text(current.body, style: AppType.body),
              const SizedBox(height: 16),
              // Skip at the left, Back and Next at the right; one above the
              // other on a card too narrow for both.
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.end,
                overflowSpacing: 4,
                children: [
                  TextButton(onPressed: onSkip, child: const Text('Skip')),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onBack != null)
                        TextButton(
                          onPressed: onBack,
                          child: const Text('Back'),
                        ),
                      const SizedBox(width: 8),
                      FilledButton(
                        focusNode: nextFocus,
                        onPressed: onNext,
                        child: Text(last ? 'Finish' : 'Next'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page dimmed, with a clear rounded window over the target.
class _Dim extends CustomPainter {
  _Dim(this.lit);

  final Rect? lit;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Path()..addRect(Offset.zero & size);
    final hole = lit;
    final shade = hole == null
        ? page
        : Path.combine(
            PathOperation.difference,
            page,
            Path()..addRRect(
              RRect.fromRectAndRadius(
                hole,
                const Radius.circular(AppRadius.lg),
              ),
            ),
          );
    canvas.drawPath(shade, Paint()..color = const Color(0x8C000000));
    if (hole != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole, const Radius.circular(AppRadius.lg)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.accentGold,
      );
    }
  }

  @override
  bool shouldRepaint(_Dim old) => old.lit != lit;
}

/// Help's way back into the tour.
class ReplayTourSection extends ConsumerWidget {
  const ReplayTourSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
    color: AppColors.surface,
    borderRadius: AppRadius.large,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.tour_rounded, color: AppColors.accentGold),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'The six-step tour of the console, as a new administrator sees '
              'it on their first sign-in.',
              style: AppType.body,
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: () => ref.read(onboardingTourProvider.notifier).start(),
            icon: const Icon(Icons.replay_rounded, size: 18),
            label: const Text('Replay tour'),
          ),
        ],
      ),
    ),
  );
}

/// [child], the console, with the tour over it when it is showing.
class TourHost extends StatelessWidget {
  const TourHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      const Positioned.fill(child: OnboardingTourOverlay()),
    ],
  );
}
