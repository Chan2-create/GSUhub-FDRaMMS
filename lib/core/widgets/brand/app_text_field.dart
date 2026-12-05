import 'package:material_ui/material_ui.dart';

import '../../constants/app_spacing.dart';
import '../../theme/app_type_scale.dart';
import '../../theme/brand_colors.dart';

/// A labelled text field for the sign-in and landing pages (2026-12-04).
///
/// The label sits above the field, always visible, rather than inside it
/// as a placeholder that disappears once typing starts. The field takes
/// its look from the theme's `inputDecorationTheme` (52 tall, navy focus
/// ring, errors in red beneath), so this widget only arranges the parts.
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.focusNode,
    this.prefixIcon,
    this.suffix,
    this.obscureText = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.validator,
    this.enabled = true,
    this.autofocus = false,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final FocusNode? focusNode;
  final IconData? prefixIcon;

  /// A trailing control, such as show / hide password.
  final Widget? suffix;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      // The field announces the label itself; read once, not twice.
      ExcludeSemantics(
        child: Text(
          label,
          style: AppTypeScale.labelMedium.copyWith(color: BrandColors.ink900),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Semantics(
        label: label,
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          obscureText: obscureText,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          validator: validator,
          enabled: enabled,
          autofocus: autofocus,
          style: AppTypeScale.bodyMedium.copyWith(
            color: BrandColors.ink900,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
            prefixIconConstraints: const BoxConstraints(
              minWidth: AppSpacing.xxxl,
              minHeight: AppSpacing.xxxl,
            ),
            suffixIcon: suffix,
            suffixIconConstraints: const BoxConstraints(
              minWidth: AppSpacing.xxxl,
              minHeight: AppSpacing.xxxl,
            ),
          ),
        ),
      ),
    ],
  );
}
