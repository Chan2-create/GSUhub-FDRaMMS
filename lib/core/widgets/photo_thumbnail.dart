import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';

/// A photo shown small, opened large (2026-12-01).
///
/// The image is decoded at the size it is drawn, not the camera's: a
/// 4000-pixel phone photo in a 160-pixel box would otherwise sit in memory
/// at full size, five to a report. A grey box holds its place while it
/// loads, so the page does not jump. Pressed, it opens at full size.
///
/// Flutter's [Image] already puts off loading while a list scrolls fast
/// (`ScrollAwareImageProvider`). The bytes are still the original file:
/// smaller ones need Supabase's image transformations, a paid feature
/// (docs/operations.md).
class PhotoThumbnail extends StatelessWidget {
  const PhotoThumbnail({
    required this.url,
    required this.width,
    required this.height,
    this.semanticLabel = 'Photo',
    super.key,
  });

  final String url;
  final double width;
  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    Widget placeholder(IconData? icon) => Container(
      width: width,
      height: height,
      color: AppColors.surfaceMuted,
      alignment: Alignment.center,
      child: icon == null ? null : Icon(icon, color: AppColors.textFaint),
    );

    return Tooltip(
      message: 'Open the full photo',
      child: Semantics(
        button: true,
        label: semanticLabel,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: AppRadius.medium,
          onTap: () => showFullPhoto(context, url, semanticLabel),
          child: ClipRRect(
            borderRadius: AppRadius.medium,
            child: Image.network(
              url,
              width: width,
              height: height,
              fit: BoxFit.cover,
              cacheWidth: (width * ratio).round(),
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : placeholder(null),
              // Storage can refuse or the file can be gone; a broken image
              // icon says more than a blank rectangle.
              errorBuilder: (context, error, stack) =>
                  placeholder(Icons.broken_image_outlined),
            ),
          ),
        ),
      ),
    );
  }
}

/// [url] at full size in a dialog, zoomable.
Future<void> showFullPhoto(BuildContext context, String url, String label) =>
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            InteractiveViewer(
              child: Image.network(
                url,
                semanticLabel: label,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const SizedBox.square(
                        dimension: 240,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                errorBuilder: (context, error, stack) => const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    'This photo could not be loaded. Close this and try '
                    'again in a moment.',
                  ),
                ),
              ),
            ),
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: IconButton.filledTonal(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
