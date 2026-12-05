import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';

/// The one search field (2026-12-05; merging six): a rounded field with a
/// search icon, a clear button once something is typed, and the theme's
/// focus ring.
class SearchField extends StatefulWidget {
  const SearchField({
    required this.hint,
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.width,
    this.autofocus = false,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// A fixed width; null fills the space given.
  final double? width;

  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _own = TextEditingController();
  TextEditingController get _text => widget.controller ?? _own;

  @override
  void initState() {
    super.initState();
    _text.addListener(_changed);
  }

  @override
  void dispose() {
    _text.removeListener(_changed);
    _own.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: _text,
      autofocus: widget.autofocus,
      // The keyboard's action key reads Search.
      textInputAction: TextInputAction.search,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      style: AppType.body.copyWith(color: AppColors.textPrimary),
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hint,
        fillColor: AppColors.surface,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear the search',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _text.clear();
                  widget.onChanged?.call('');
                },
              ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
      ),
    );
    return widget.width == null
        ? field
        : SizedBox(width: widget.width, child: field);
  }
}
