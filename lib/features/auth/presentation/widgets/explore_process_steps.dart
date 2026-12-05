import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_type_scale.dart';
import '../../../../core/theme/brand_colors.dart';

/// The four steps a report goes through (2026-12-04): a horizontal stepper
/// when [horizontal], a vertical timeline otherwise.
///
/// In both, each connector is laid out in the same row or column as the
/// marker it leaves from, so it starts and ends at the markers' edges at
/// any width instead of being positioned by arithmetic.
class ExploreProcessSteps extends StatelessWidget {
  const ExploreProcessSteps({required this.horizontal, super.key});

  final bool horizontal;

  static const double _markerSize = 48;

  static const _steps = [
    (
      'Report',
      'Faculty and staff report the problem from the mobile app, with the '
          'location and a photo.',
      Icons.add_a_photo_outlined,
    ),
    (
      'Review',
      'The GSU checks the details, confirms the issue and sets its priority.',
      Icons.fact_check_outlined,
    ),
    (
      'Assign',
      'An administrator turns it into a work order for the right '
          'maintenance team.',
      Icons.assignment_ind_outlined,
    ),
    (
      'Resolve',
      'Personnel record the work as done, and the reporter sees the outcome.',
      Icons.task_alt_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) =>
      horizontal ? _buildHorizontal() : _buildVertical();

  Widget _buildHorizontal() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var index = 0; index < _steps.length; index++)
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Marker(index: index, icon: _steps[index].$3),
                  if (index < _steps.length - 1)
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: _Connector(axis: Axis.horizontal),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Padding(
                padding: EdgeInsets.only(
                  right: index < _steps.length - 1 ? AppSpacing.xl : 0,
                ),
                child: _StepCopy(index: index, step: _steps[index]),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _buildVertical() => Column(
    children: [
      for (var index = 0; index < _steps.length; index++)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: _markerSize,
                child: Column(
                  children: [
                    _Marker(index: index, icon: _steps[index].$3),
                    if (index < _steps.length - 1)
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                          ),
                          child: _Connector(axis: Axis.vertical),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: index < _steps.length - 1 ? AppSpacing.xxl : 0,
                  ),
                  child: _StepCopy(index: index, step: _steps[index]),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Marker extends StatelessWidget {
  const _Marker({required this.index, required this.icon});

  final int index;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: ExploreProcessSteps._markerSize,
      height: ExploreProcessSteps._markerSize,
      decoration: const BoxDecoration(
        color: BrandColors.navy800,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 22, color: BrandColors.white),
    ),
  );
}

class _Connector extends StatelessWidget {
  const _Connector({required this.axis});

  final Axis axis;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: axis == Axis.horizontal ? double.infinity : 2,
      height: axis == Axis.horizontal ? 2 : double.infinity,
      decoration: const BoxDecoration(
        color: BrandColors.navy200,
        borderRadius: BorderRadius.all(Radius.circular(1)),
      ),
    ),
  );
}

class _StepCopy extends StatelessWidget {
  const _StepCopy({required this.index, required this.step});

  final int index;
  final (String, String, IconData) step;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Step ${index + 1} of 4: ${step.$1}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Text(
            'STEP ${index + 1}',
            style: AppTypeScale.labelSmall.copyWith(color: BrandColors.ink600),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ExcludeSemantics(
          child: Text(
            step.$1,
            style: AppTypeScale.titleMedium.copyWith(
              color: BrandColors.ink900,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          step.$2,
          style: AppTypeScale.bodyMedium.copyWith(color: BrandColors.ink600),
        ),
      ],
    ),
  );
}
