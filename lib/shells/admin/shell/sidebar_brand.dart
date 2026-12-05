import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../core/theme/shell_tokens.dart';
import 'shell_icon.dart';

/// The sidebar's head (2026-12-05, third pass): the real GSUhub logo,
/// level with the top bar's row, and under it whose service this is, the
/// General Services Unit's, with its seal.
///
/// Folded, the logo's gear alone and the seal alone, each centred in the
/// rail, where they never move: open, the gear is the logo's own, with
/// the rest of the wordmark drawn beside it from the same artwork
/// (`gsuhub_wordmark.png`), so the two halves meet as they do in the
/// file. The fold itself is the round handle on the sidebar's edge
/// ([SidebarEdgeHandle]), not a button in here.
///
/// The logo follows the theme: its own colours on the light canvas; on
/// the navy, the on-dark cut, where the indigo is drawn white and the
/// gold stays gold (the gear from `gsuhub_gear_on_dark.png`, the word
/// through [_onDark]).
class SidebarBrand extends StatelessWidget {
  const SidebarBrand({
    required this.labelOpacity,
    this.showLabel = true,
    this.rail = false,
    super.key,
  });

  final Animation<double> labelOpacity;
  final bool showLabel;
  final bool rail;

  static const String markAsset = 'assets/images/gsuhub_gear_on_dark.png';
  static const String markAssetLight = 'assets/images/gsuhub_gear.png';
  static const String wordmarkAsset = 'assets/images/gsuhub_wordmark.png';
  static const String sealAsset = 'assets/images/gsu_unit_seal_256.png';

  /// What a screen reader hears for the logo.
  static const String logoLabel = 'GSUhub';

  static const double _px = 1 / ShellMetrics.consoleScale;

  /// The gear, 38 on screen, centred in the 72 rail.
  static const double _gear = 38 * _px;
  static const double _gearStart = (72 - 38) / 2 * _px;
  static const double _gearTop = (SidebarMetrics.headerRow - _gear) / 2;

  /// The wordmark's artwork, in its own pixels: 431 x 149, the gear at
  /// 4..144 both ways (the gear files are that crop, 141 square), the
  /// word from 158 on. The word is drawn from 148, the gap included.
  static const double _scale = _gear / 141;
  static const double _artWidth = 431;
  static const double _artHeight = 149;
  static const double _artGear = 4;
  static const double _wordFrom = 148;
  static const double _wordStart = _gearStart + (_wordFrom - _artGear) * _scale;
  static const double _wordWidth = (_artWidth - _wordFrom) * _scale;

  /// The logo's indigo (about #1C147C) turned white, its gold (#DEA404)
  /// kept: each channel gains what blue the pixel has, and the gold has
  /// almost none.
  static const ColorFilter _onDark = ColorFilter.matrix([
    1, 0, 1.83, 0, 0, //
    0, 1, 1.895, 0, 0, //
    0, 0, 2.056, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.brightness == Brightness.dark;
    Widget word = const Image(
      image: AssetImage(wordmarkAsset),
      width: _artWidth * _scale,
      height: _artHeight * _scale,
      fit: BoxFit.fill,
      semanticLabel: logoLabel,
    );
    if (dark) word = ColorFiltered(colorFilter: _onDark, child: word);

    return Padding(
      padding: const EdgeInsets.only(top: SidebarMetrics.headerTop),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: SidebarMetrics.headerRow,
            child: Stack(
              children: [
                PositionedDirectional(
                  start: _gearStart,
                  top: _gearTop,
                  width: _gear,
                  height: _gear,
                  child: Image(
                    image: AssetImage(dark ? markAsset : markAssetLight),
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
                if (showLabel)
                  PositionedDirectional(
                    start: _wordStart,
                    top: _gearTop - _artGear * _scale,
                    width: _wordWidth,
                    height: _artHeight * _scale,
                    child: FadeTransition(
                      opacity: labelOpacity,
                      // The artwork drawn whole, its gear cut away: the
                      // gear beside it is the one that stays folded.
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: AlignmentDirectional.centerEnd,
                          minWidth: _artWidth * _scale,
                          maxWidth: _artWidth * _scale,
                          child: word,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _ServiceOf(labelOpacity: labelOpacity, showLabel: showLabel),
        ],
      ),
    );
  }
}

/// "A service of the General Services Unit", on a card with the unit's
/// seal. Folded, the card closes round the seal, which stays put, centred
/// in the rail under the gear.
class _ServiceOf extends StatelessWidget {
  const _ServiceOf({required this.labelOpacity, required this.showLabel});

  final Animation<double> labelOpacity;
  final bool showLabel;

  static const double _px = SidebarBrand._px;

  /// The card's inset from the sidebar's edges, as an item's.
  static const double _inset = 12 * _px;

  /// The seal, 32 on screen, its centre on the rail's (36 in).
  static const double _seal = 32 * _px;
  static const double _sealStart = (36 - 12 - 16) * _px;
  static const double _gap = 10 * _px;
  static const double _height = 52 * _px;

  /// The words' width in the open sidebar.
  static const double _textWidth =
      ShellMetrics.sidebarWidth -
      2 * _inset -
      _sealStart -
      _seal -
      _gap -
      _sealStart;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        _inset,
        2 * _px,
        _inset,
        14 * _px,
      ),
      child: Container(
        height: _height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: SidebarColors.field,
          borderRadius: const BorderRadius.all(Radius.circular(12 * _px)),
          border: Border.all(color: SidebarColors.fieldBorder),
        ),
        child: Stack(
          children: [
            // A gold rule down the card's leading edge: the unit's colour.
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 3 * _px,
              child: ColoredBox(
                color: dark ? BrandColors.gold300 : BrandColors.gold500,
              ),
            ),
            PositionedDirectional(
              start: _sealStart,
              top: (_height - _seal) / 2 - 1,
              width: _seal,
              height: _seal,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: SidebarColors.fieldBorder,
                    width: 1.5 * _px,
                  ),
                ),
                child: const ClipOval(
                  child: Image(
                    image: AssetImage(SidebarBrand.sealAsset),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            if (showLabel)
              PositionedDirectional(
                start: _sealStart + _seal + _gap,
                end: 0,
                top: 0,
                bottom: 0,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SidebarReveal(
                    openWidth: _textWidth,
                    opacity: labelOpacity,
                    child: Semantics(
                      container: true,
                      label: 'A service of the General Services Unit',
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'A SERVICE OF',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: SidebarText.tag.copyWith(
                                fontSize: 10 * _px,
                                height: 14 / 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.3 * _px,
                              ),
                            ),
                            Text(
                              'General Services Unit',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: SidebarText.brandName.copyWith(
                                fontSize: 13.5 * _px,
                                height: 18 / 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
