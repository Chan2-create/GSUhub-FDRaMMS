import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/skeleton.dart';
import 'dashboard_row.dart';

/// One part of the dashboard while its data is on the way (2026-12-04):
/// a skeleton the shape of what comes, then the part, or a line saying
/// why it could not be read with Try again, or a one-line empty note.
class DashboardAsync<T> extends StatelessWidget {
  const DashboardAsync({
    required this.value,
    required this.data,
    required this.onRetry,
    super.key,
    this.loading,
    this.isEmpty,
    this.emptyMessage = 'Nothing to show yet.',
  });

  final AsyncValue<Result<T>> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;

  /// The skeleton; three lines by default.
  final Widget? loading;

  final bool Function(T data)? isEmpty;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => value.when(
    loading: () =>
        loading ??
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DashMetrics.cardPadding,
            vertical: DashMetrics.bodyGap,
          ),
          child: Skeleton.lines(),
        ),
    error: (error, _) => DashboardInlineError(onRetry: onRetry),
    data: (result) => result.fold(
      (value) => isEmpty?.call(value) ?? false
          ? DashboardNote(emptyMessage)
          : data(value),
      (failure) =>
          DashboardInlineError(message: failure.message, onRetry: onRetry),
    ),
  );
}

/// Why [value] failed, when it did: the failure's own words.
String? failureOf<T>(AsyncValue<Result<T>> value) =>
    value.value?.fold((_) => null, (failure) => failure.message);
