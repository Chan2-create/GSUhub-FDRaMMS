import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/theme/app_type_scale.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/external_link.dart';
import '../../../core/widgets/brand/app_button.dart';
import '../../settings/data/models/support_contact.dart';
import 'widgets/explore_dashboard_preview.dart';
import 'widgets/explore_process_steps.dart';

const String _gsuFacebookUrl =
    'https://www.facebook.com/profile.php?id=61563150137342';

/// The public pages' sticky header (2026-12-04): the one GSUhub logo on
/// the page, in a floating frosted panel over the hero.
///
/// **2026-12-05:** the hero runs up behind it (the page's Scaffold extends
/// its body behind the bar), so the panel floats on the photograph itself
/// rather than on a strip of its own; the logo a size up, top left, for
/// the brand. The logo alone: the form is the page's way to sign in, and
/// the closing section below leads back to it.
class ExploreTopBar extends StatelessWidget implements PreferredSizeWidget {
  const ExploreTopBar({
    required this.backgroundPhoto,
    super.key,
    this.compact = false,
    this.onExplore,
  });

  /// "Explore the system" (2026-12-05): takes the page past the sign-in to
  /// what GSUhub is. No button without it.
  final VoidCallback? onExplore;

  /// A laptop's window (2026-12-05): a slimmer bar and a smaller logo, so
  /// the sign-in fits a short screen without scrolling.
  final bool compact;

  /// The hero's photograph. Kept for callers; the photograph now shows
  /// through round the panel by itself.
  final String backgroundPhoto;

  /// The bar's height: the panel, and the air above and below it.
  static const double height = 92;

  /// The bar's height on a laptop.
  static const double compactHeight = 72;

  /// The space between the window's top and the panel.
  static const double _panelInset = 14;
  static const double _panelInsetCompact = 10;

  /// The logo cropped to the wordmark: the original PNG is a square with
  /// two thirds of it transparent padding.
  static const String wordmarkAsset = 'assets/images/gsuhub_wordmark.png';

  /// The wordmark's height, on a phone and on anything wider.
  static const double _logoHeightMobile = 34;
  static const double _logoHeight = 42;
  static const double _logoHeightCompact = 32;

  @override
  Size get preferredSize => Size.fromHeight(compact ? compactHeight : height);

  @override
  Widget build(BuildContext context) {
    final size = ScreenSize.of(MediaQuery.sizeOf(context).width);
    final inner = size.isMobile ? 16.0 : 28.0;
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: compact ? compactHeight : height,
      titleSpacing: size.gutter + inner,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: Padding(
        padding: EdgeInsets.fromLTRB(
          size.gutter,
          compact ? _panelInsetCompact : _panelInset,
          size.gutter,
          compact ? _panelInsetCompact : _panelInset,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: BrandColors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: BrandColors.white),
            boxShadow: [
              BoxShadow(
                color: BrandColors.navy950.withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          // A box with nothing in it has no size: this one fills the bar.
          child: const SizedBox.expand(),
        ),
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // On a narrow phone, a little smaller rather than overflowing.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                label: 'GSUhub',
                image: true,
                child: ExcludeSemantics(
                  child: Image.asset(
                    wordmarkAsset,
                    height: size.isMobile
                        ? _logoHeightMobile
                        : compact
                        ? _logoHeightCompact
                        : _logoHeight,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Text(
                      'GSUhub',
                      style: AppTypeScale.headlineSmall.copyWith(
                        color: BrandColors.indigo900,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (!size.isMobile) ...[
            SizedBox(width: compact ? AppSpacing.md : AppSpacing.lg),
            _ServiceOfLockup(compact: compact),
          ],
        ],
      ),
      actions: [
        if (onExplore case final onExplore?)
          _ExploreButton(
            onPressed: onExplore,
            compact: compact,
            short: size.isMobile,
          ),
        SizedBox(width: size.gutter + inner),
      ],
    );
  }
}

/// "A service of the General Services Unit", beside the header's logo: a
/// gold rule, then the words in two lines, the unit's name the louder.
class _ServiceOfLockup extends StatelessWidget {
  const _ServiceOfLockup({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'A service of the General Services Unit',
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 2,
            height: compact ? 30 : 36,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(1)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [BrandColors.gold500, BrandColors.gold700],
              ),
            ),
          ),
          SizedBox(width: compact ? AppSpacing.md : AppSpacing.lg),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'A SERVICE OF',
                style: AppTypeScale.labelSmall.copyWith(
                  fontSize: compact ? 10 : 11,
                  height: 1.3,
                  color: BrandColors.ink500,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                ),
              ),
              Text(
                'General Services Unit',
                style: AppTypeScale.titleSmall.copyWith(
                  fontSize: compact ? 14 : 16,
                  height: 1.3,
                  color: BrandColors.navy900,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The header's way into the rest of the page: an outlined pill with the
/// console's compass, filling navy-pale under the pointer.
class _ExploreButton extends StatelessWidget {
  const _ExploreButton({
    required this.onPressed,
    required this.compact,
    required this.short,
  });

  final VoidCallback onPressed;
  final bool compact;

  /// On a phone: "Explore", to fit beside the logo.
  final bool short;

  static const String _compass = 'assets/icons/lucide/compass.svg';
  static const String _arrow = 'assets/icons/lucide/arrow-down.svg';

  @override
  Widget build(BuildContext context) {
    Widget icon(String asset, double size) => SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: const ColorFilter.mode(BrandColors.navy800, BlendMode.srcIn),
    );
    return OutlinedButton(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, compact ? 38 : 44)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: short || compact ? 14 : 18),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        foregroundColor: const WidgetStatePropertyAll(BrandColors.navy800),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.pressed)
              ? BrandColors.navy50
              : BrandColors.white,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color:
                states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)
                ? BrandColors.navy700
                : BrandColors.navy200,
            width: 1.4,
          ),
        ),
        textStyle: WidgetStatePropertyAll(
          AppTypeScale.labelLarge.copyWith(
            fontSize: compact ? 14 : 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon(_compass, compact ? 16 : 18),
          const SizedBox(width: AppSpacing.sm),
          Text(short ? 'Explore' : 'Explore the system'),
          if (!short) ...[
            const SizedBox(width: AppSpacing.sm),
            icon(_arrow, compact ? 14 : 16),
          ],
        ],
      ),
    );
  }
}

/// The line where the hero ends and the page about GSUhub begins
/// (2026-12-05): a navy band with gold and red cut in at a slant, the
/// university's colours, as the hero's corner bands are.
class HeroSeam extends StatelessWidget {
  const HeroSeam({super.key});

  static const double height = 8;

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SeamPainter()),
    ),
  );
}

class _SeamPainter extends CustomPainter {
  const _SeamPainter();

  static const Color _red = Color(0xFFC8102E);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // How far each cut leans.
    final lean = h * 2.2;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [BrandColors.navy950, BrandColors.navy800],
        ).createShader(Offset.zero & size),
    );
    Path band(double from, double to) => Path()
      ..moveTo(from + lean, 0)
      ..lineTo(to + lean, 0)
      ..lineTo(to, h)
      ..lineTo(from, h)
      ..close();
    canvas
      ..drawPath(band(w * 0.64, w * 0.86), Paint()..color = BrandColors.gold500)
      ..drawPath(band(w * 0.86 + 6, w + lean), Paint()..color = _red);
  }

  @override
  bool shouldRepaint(_SeamPainter oldDelegate) => false;
}

/// Everything below the sign-in form (2026-12-04): what GSUhub is, how a
/// report moves, what it covers, who uses it, a closing call to sign in,
/// and the footer.
///
/// Sections alternate between the page grey and white, so each reads as
/// its own band without boxes around it; the closing block and footer are
/// the only dark ones.
class ExploreSystemSection extends StatelessWidget {
  const ExploreSystemSection({
    required this.scrollController,
    required this.processKey,
    required this.onSignIn,
    required this.onSeeHowItWorks,
    required this.supportContact,
    required this.version,
    super.key,
  });

  final ScrollController scrollController;

  /// Marks "How it works", for [onSeeHowItWorks] to scroll to.
  final GlobalKey processKey;

  /// Brings the sign-in form into view.
  final VoidCallback onSignIn;
  final VoidCallback onSeeHowItWorks;
  final SupportContact supportContact;
  final String? version;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = ScreenSize.of(constraints.maxWidth);
      Widget reveal(Widget child) =>
          _ScrollReveal(controller: scrollController, child: child);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(
            size: size,
            color: BrandColors.page,
            child: reveal(
              _IntroHero(
                size: size,
                onSignIn: onSignIn,
                onSeeHowItWorks: onSeeHowItWorks,
              ),
            ),
          ),
          KeyedSubtree(
            key: processKey,
            child: _Section(
              size: size,
              color: BrandColors.white,
              child: reveal(_HowItWorks(size: size)),
            ),
          ),
          _Section(
            size: size,
            color: BrandColors.page,
            child: reveal(_FeatureBento(size: size)),
          ),
          _Section(
            size: size,
            color: BrandColors.white,
            child: reveal(_RolesSection(size: size)),
          ),
          _ClosingCta(size: size, onSignIn: onSignIn),
          ExploreSiteFooter(
            supportContact: supportContact,
            version: version,
            onSignIn: onSignIn,
            onSeeHowItWorks: onSeeHowItWorks,
          ),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------

/// A full-width band of [color] with the content centred at the pages'
/// reading width.
class _Section extends StatelessWidget {
  const _Section({
    required this.size,
    required this.color,
    required this.child,
  });

  final ScreenSize size;
  final Color color;
  final Widget child;

  static double verticalPadding(ScreenSize size) => switch (size) {
    ScreenSize.mobile => AppSpacing.huge,
    ScreenSize.tablet => AppSpacing.huge + AppSpacing.lg,
    ScreenSize.desktop => AppSpacing.section,
  };

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color,
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: size.gutter,
        vertical: verticalPadding(size),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: ScreenSize.contentMaxWidth,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// A section's eyebrow, title and optional lead paragraph.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.size,
    required this.eyebrow,
    required this.title,
    this.lead,
  });

  final ScreenSize size;

  /// Set in capitals by the caller.
  final String eyebrow;
  final String title;
  final String? lead;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eyebrow,
        style: AppTypeScale.labelSmall.copyWith(color: BrandColors.gold700),
      ),
      const SizedBox(height: AppSpacing.md),
      Semantics(
        header: true,
        child: Text(
          title,
          style:
              (size.isMobile
                      ? AppTypeScale.headlineMedium
                      : AppTypeScale.headlineLarge)
                  .copyWith(
                    color: BrandColors.ink900,
                    fontWeight: FontWeight.w800,
                  ),
        ),
      ),
      if (lead case final lead?) ...[
        const SizedBox(height: AppSpacing.lg),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(
            lead,
            style:
                (size.isMobile
                        ? AppTypeScale.bodyMedium
                        : AppTypeScale.bodyLarge)
                    .copyWith(color: BrandColors.ink600),
          ),
        ),
      ],
    ],
  );
}

/// The gap between a section's header and its content.
double _headerGap(ScreenSize size) =>
    size.isMobile ? AppSpacing.xxl : AppSpacing.xxxl;

/// A small outlined label: an icon and a few words.
class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xs + 2,
    ),
    decoration: BoxDecoration(
      color: BrandColors.white,
      borderRadius: AppRadius.large,
      border: Border.all(color: BrandColors.line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: BrandColors.navy800),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            label,
            style: AppTypeScale.labelMedium.copyWith(
              color: BrandColors.navy800,
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Intro
// ---------------------------------------------------------------------------

class _IntroHero extends StatelessWidget {
  const _IntroHero({
    required this.size,
    required this.onSignIn,
    required this.onSeeHowItWorks,
  });

  final ScreenSize size;
  final VoidCallback onSignIn;
  final VoidCallback onSeeHowItWorks;

  @override
  Widget build(BuildContext context) {
    final mobile = size.isMobile;
    final signIn = AppButton(
      label: 'Sign in',
      icon: Icons.login_rounded,
      expand: mobile,
      onPressed: onSignIn,
    );
    final howItWorks = AppButton(
      label: 'See how it works',
      icon: Icons.arrow_downward_rounded,
      variant: AppButtonVariant.outline,
      expand: mobile,
      onPressed: onSeeHowItWorks,
    );

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Tag(
          icon: Icons.verified_user_outlined,
          label: 'For DOrSU administrators',
        ),
        const SizedBox(height: AppSpacing.xl),
        Semantics(
          header: true,
          child: Text(
            'One connected system for campus facility care.',
            style:
                (mobile
                        ? AppTypeScale.headlineLarge.copyWith(
                            fontWeight: FontWeight.w800,
                          )
                        : AppTypeScale.displaySmall)
                    .copyWith(color: BrandColors.ink900),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'GSUhub brings facility reports, maintenance work, people and '
          'equipment into one administrator workspace. Follow an issue from '
          'its first report through review and assignment to the finished '
          'repair.',
          style: (mobile ? AppTypeScale.bodyMedium : AppTypeScale.bodyLarge)
              .copyWith(color: BrandColors.ink600),
        ),
        const SizedBox(height: AppSpacing.xxl),
        if (mobile)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              signIn,
              const SizedBox(height: AppSpacing.md),
              howItWorks,
            ],
          )
        else
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [signIn, howItWorks],
          ),
      ],
    );

    if (size.isDesktop) {
      return Row(
        children: [
          Expanded(flex: 5, child: copy),
          const SizedBox(width: AppSpacing.huge),
          const Expanded(flex: 7, child: ExploreDashboardPreview()),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        copy,
        SizedBox(height: _headerGap(size)),
        const ExploreDashboardPreview(),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// How it works
// ---------------------------------------------------------------------------

class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.size});

  final ScreenSize size;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeader(
        size: size,
        eyebrow: 'HOW IT WORKS',
        title: 'A clear path from issue to resolution.',
        lead:
            'Every facility problem takes the same four steps, so everyone '
            'can see where a report stands and who has it next.',
      ),
      SizedBox(height: _headerGap(size)),
      LayoutBuilder(
        // Side by side once each step has room for its sentence; a
        // timeline below that.
        builder: (context, constraints) =>
            ExploreProcessSteps(horizontal: constraints.maxWidth >= 720),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Features
// ---------------------------------------------------------------------------

/// What GSUhub covers, as a bento grid: two large tiles and four small
/// ones in a checkerboard, so no row repeats the one above it. The one
/// accent is the navy tile with the gold mark.
class _FeatureBento extends StatelessWidget {
  const _FeatureBento({required this.size});

  final ScreenSize size;

  static const _reports = _BentoTile(
    emphasis: _TileEmphasis.featured,
    icon: Icons.fact_check_outlined,
    title: 'Damage reports & review',
    body:
        'See every facility report as it arrives, check its details and '
        'photos, and decide what happens next.',
    footer: Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _FactChip(icon: Icons.photo_camera_outlined, label: 'Photo evidence'),
        _FactChip(icon: Icons.place_outlined, label: 'Building and room'),
        _FactChip(icon: Icons.flag_outlined, label: 'Priority'),
        _FactChip(icon: Icons.history_rounded, label: 'Full history'),
      ],
    ),
  );

  static const _workOrders = _BentoTile(
    icon: Icons.handyman_outlined,
    title: 'Work orders & assignments',
    body:
        'Turn a report into a work order, assign a team and follow it to '
        'completion.',
  );

  static const _insights = _BentoTile(
    icon: Icons.insights_outlined,
    title: 'Insights & accountability',
    body: 'Trends, notifications and a record of every action taken.',
  );

  static const _facilities = _BentoTile(
    emphasis: _TileEmphasis.large,
    icon: Icons.apartment_outlined,
    title: 'Facilities & equipment',
    body:
        'Keep campus buildings, rooms and equipment organized, so every '
        'report points to a real place.',
    footer: _LocationTrail(),
  );

  static const _inventory = _BentoTile(
    icon: Icons.inventory_2_outlined,
    title: 'Inventory & tools',
    body: 'Materials, stock levels, tool loans and requests.',
  );

  static const _personnel = _BentoTile(
    icon: Icons.groups_2_outlined,
    title: 'Personnel & accounts',
    body: 'Staff accounts, roles, and who is assigned where.',
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeader(
        size: size,
        eyebrow: 'WHAT IT COVERS',
        title: 'Tools for every stage of the work.',
        lead:
            'Six parts of the General Services Unit’s work, in one '
            'administrator workspace.',
      ),
      SizedBox(height: _headerGap(size)),
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (width >= 900) return _grid();
          if (width >= 560) return _twoColumns();
          return _stack();
        },
      ),
    ],
  );

  static const double _gap = AppSpacing.xl;

  /// Two rows: a large tile beside two small ones, then mirrored.
  Widget _grid() => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 7, child: _reports),
            SizedBox(width: _gap),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _workOrders),
                  SizedBox(height: _gap),
                  Expanded(child: _insights),
                ],
              ),
            ),
          ],
        ),
      ),
      SizedBox(height: _gap),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _inventory),
                  SizedBox(height: _gap),
                  Expanded(child: _personnel),
                ],
              ),
            ),
            SizedBox(width: _gap),
            Expanded(flex: 7, child: _facilities),
          ],
        ),
      ),
    ],
  );

  /// The large tiles full width, the small ones in pairs between them.
  Widget _twoColumns() {
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: _gap),
          Expanded(child: b),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _reports,
        const SizedBox(height: _gap),
        pair(_workOrders, _insights),
        const SizedBox(height: _gap),
        _facilities,
        const SizedBox(height: _gap),
        pair(_inventory, _personnel),
      ],
    );
  }

  Widget _stack() => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _reports,
      SizedBox(height: AppSpacing.lg),
      _workOrders,
      SizedBox(height: AppSpacing.lg),
      _facilities,
      SizedBox(height: AppSpacing.lg),
      _insights,
      SizedBox(height: AppSpacing.lg),
      _inventory,
      SizedBox(height: AppSpacing.lg),
      _personnel,
    ],
  );
}

enum _TileEmphasis {
  /// Navy, with the gold mark: one per page.
  featured,

  /// White, with a larger title and room for an example.
  large,

  regular,
}

class _BentoTile extends StatelessWidget {
  const _BentoTile({
    required this.icon,
    required this.title,
    required this.body,
    this.emphasis = _TileEmphasis.regular,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String body;
  final _TileEmphasis emphasis;

  /// An example drawn at the tile's foot.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final featured = emphasis == _TileEmphasis.featured;
    final regular = emphasis == _TileEmphasis.regular;
    final mobile = ScreenSize.of(MediaQuery.sizeOf(context).width).isMobile;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: featured ? BrandColors.gold500 : BrandColors.navy50,
              borderRadius: AppRadius.large,
            ),
            child: Icon(
              icon,
              size: 22,
              color: featured ? BrandColors.navy950 : BrandColors.navy800,
            ),
          ),
        ),
        SizedBox(height: regular ? AppSpacing.lg : AppSpacing.xl),
        Text(
          title,
          style:
              (regular ? AppTypeScale.titleMedium : AppTypeScale.headlineSmall)
                  .copyWith(
                    color: featured ? BrandColors.white : BrandColors.ink900,
                    fontWeight: FontWeight.w700,
                  ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          body,
          style: AppTypeScale.bodyMedium.copyWith(
            color: featured
                ? BrandColors.white.withValues(alpha: 0.82)
                : BrandColors.ink600,
          ),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(
        regular || mobile ? AppSpacing.xl : AppSpacing.xxl,
      ),
      decoration: BoxDecoration(
        color: featured ? BrandColors.navy900 : BrandColors.white,
        borderRadius: AppRadius.extraLarge,
        border: featured ? null : Border.all(color: BrandColors.line),
        boxShadow: AppShadows.rest,
      ),
      child: Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            header,
            if (footer case final footer?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xl),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// What a report carries, on the navy tile.
class _FactChip extends StatelessWidget {
  const _FactChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xs + 2,
    ),
    decoration: BoxDecoration(
      color: BrandColors.white.withValues(alpha: 0.08),
      borderRadius: AppRadius.large,
      border: Border.all(color: BrandColors.white.withValues(alpha: 0.16)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: BrandColors.gold300),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: AppTypeScale.labelMedium.copyWith(color: BrandColors.white),
        ),
      ],
    ),
  );
}

/// An example of where a report points: building, floor, room.
class _LocationTrail extends StatelessWidget {
  const _LocationTrail();

  @override
  Widget build(BuildContext context) {
    Widget place(String label) => Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: BrandColors.page,
        borderRadius: AppRadius.large,
        border: Border.all(color: BrandColors.line),
      ),
      child: Text(
        label,
        style: AppTypeScale.labelMedium.copyWith(color: BrandColors.ink700),
      ),
    );
    const chevron = ExcludeSemantics(
      child: Icon(
        Icons.chevron_right_rounded,
        size: 18,
        color: BrandColors.ink500,
      ),
    );
    return Semantics(
      label: 'For example: Science Building, 2nd floor, Room 204',
      excludeSemantics: true,
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          place('Science Building'),
          chevron,
          place('2nd floor'),
          chevron,
          place('Room 204'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Roles
// ---------------------------------------------------------------------------

class _Role {
  const _Role({
    required this.name,
    required this.icon,
    required this.platform,
    required this.platformIcon,
    required this.summary,
    required this.duties,
  });

  final String name;
  final IconData icon;
  final String platform;
  final IconData platformIcon;
  final String summary;
  final List<String> duties;
}

/// Who uses GSUhub, one role at a time behind tabs.
class _RolesSection extends StatefulWidget {
  const _RolesSection({required this.size});

  final ScreenSize size;

  static const _roles = [
    _Role(
      name: 'Administrators',
      icon: Icons.admin_panel_settings_outlined,
      platform: 'Web console',
      platformIcon: Icons.desktop_windows_outlined,
      summary:
          'Run the GSU’s work from the web console: decide what gets fixed '
          'first, and who fixes it.',
      duties: [
        'Review reports and set their priority.',
        'Coordinate assignments across teams.',
        'Monitor progress and outcomes.',
      ],
    ),
    _Role(
      name: 'Maintenance personnel',
      icon: Icons.engineering_outlined,
      platform: 'Mobile app',
      platformIcon: Icons.phone_android_outlined,
      summary:
          'Receive assignments on the mobile app and keep the office '
          'informed as the work moves.',
      duties: [
        'Receive and update assigned work.',
        'Record progress and completion.',
        'Coordinate the materials and tools a job needs.',
      ],
    ),
    _Role(
      name: 'Faculty and staff',
      icon: Icons.campaign_outlined,
      platform: 'Mobile app',
      platformIcon: Icons.phone_android_outlined,
      summary:
          'Report a problem the moment it is seen, and follow the repair '
          'without a phone call.',
      duties: [
        'Submit facility issues with details.',
        'Add the location and a photo.',
        'Follow the progress of what they reported.',
      ],
    ),
  ];

  @override
  State<_RolesSection> createState() => _RolesSectionState();
}

class _RolesSectionState extends State<_RolesSection> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          size: size,
          eyebrow: 'WHO IT IS FOR',
          title: 'One workspace, clear responsibilities.',
          lead:
              'Three groups use GSUhub, each from the place they do their '
              'work.',
        ),
        SizedBox(height: _headerGap(size)),
        DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: BrandColors.line)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (
                  var index = 0;
                  index < _RolesSection._roles.length;
                  index++
                )
                  _RoleTab(
                    role: _RolesSection._roles[index],
                    selected: index == _selected,
                    onTap: () => setState(() => _selected = index),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AnimatedSwitcher(
          duration: motion,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topLeft,
            children: [...previous, ?current],
          ),
          child: _RolePanel(
            key: ValueKey(_selected),
            role: _RolesSection._roles[_selected],
            size: size,
          ),
        ),
      ],
    );
  }
}

class _RoleTab extends StatefulWidget {
  const _RoleTab({
    required this.role,
    required this.selected,
    required this.onTap,
  });

  final _Role role;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_RoleTab> createState() => _RoleTabState();
}

class _RoleTabState extends State<_RoleTab> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final foreground = selected
        ? BrandColors.navy800
        : _hovered
        ? BrandColors.ink900
        : BrandColors.ink600;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: widget.role.name,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              color: _hovered && !selected
                  ? BrandColors.navy50
                  : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: selected ? BrandColors.navy800 : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            foregroundDecoration: _focused
                ? BoxDecoration(
                    borderRadius: AppRadius.large,
                    border: Border.all(color: BrandColors.navy800, width: 2),
                  )
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.role.icon, size: 20, color: foreground),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  widget.role.name,
                  style: AppTypeScale.labelLarge.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RolePanel extends StatelessWidget {
  const _RolePanel({required this.role, required this.size, super.key});

  final _Role role;
  final ScreenSize size;

  @override
  Widget build(BuildContext context) {
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: BrandColors.navy800,
              borderRadius: AppRadius.large,
            ),
            child: Icon(role.icon, size: 28, color: BrandColors.white),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          role.name,
          style: AppTypeScale.headlineSmall.copyWith(color: BrandColors.ink900),
        ),
        const SizedBox(height: AppSpacing.md),
        _Tag(icon: role.platformIcon, label: role.platform),
        const SizedBox(height: AppSpacing.lg),
        Text(
          role.summary,
          style:
              (size.isMobile ? AppTypeScale.bodyMedium : AppTypeScale.bodyLarge)
                  .copyWith(color: BrandColors.ink700),
        ),
      ],
    );

    final duties = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'WHAT THEY DO',
          style: AppTypeScale.labelSmall.copyWith(color: BrandColors.ink600),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (var index = 0; index < role.duties.length; index++) ...[
          if (index > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_circle_outline_rounded,
                    size: 22,
                    color: BrandColors.navy800,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    role.duties[index],
                    style: AppTypeScale.bodyMedium.copyWith(
                      color: BrandColors.ink900,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(
        size.isMobile ? AppSpacing.xl : AppSpacing.xxxl - AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: BrandColors.page,
        borderRadius: AppRadius.extraLarge,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 720) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                intro,
                const SizedBox(height: AppSpacing.xxl),
                duties,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: intro),
              const SizedBox(width: AppSpacing.xxxl),
              Expanded(flex: 6, child: duties),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Closing call to action
// ---------------------------------------------------------------------------

class _ClosingCta extends StatelessWidget {
  const _ClosingCta({required this.size, required this.onSignIn});

  final ScreenSize size;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final mobile = size.isMobile;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'READY WHEN YOU ARE',
          style: AppTypeScale.labelSmall.copyWith(color: BrandColors.gold300),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            'Supporting a better-maintained campus.',
            style:
                (mobile
                        ? AppTypeScale.headlineMedium
                        : AppTypeScale.headlineLarge)
                    .copyWith(
                      color: BrandColors.white,
                      fontWeight: FontWeight.w800,
                    ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(
            'A shared picture of the work helps the GSU respond to facility '
            'needs and follow every job to completion.',
            style: (mobile ? AppTypeScale.bodyMedium : AppTypeScale.bodyLarge)
                .copyWith(color: BrandColors.white.withValues(alpha: 0.85)),
          ),
        ),
      ],
    );
    final button = AppButton(
      label: 'Sign in',
      icon: Icons.login_rounded,
      variant: AppButtonVariant.accent,
      expand: mobile,
      onPressed: onSignIn,
    );

    return ColoredBox(
      color: BrandColors.navy900,
      child: ClipRect(
        child: CustomPaint(
          painter: _GearPatternPainter(compact: mobile),
          child: _Section(
            size: size,
            color: Colors.transparent,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 800) {
                  return Column(
                    crossAxisAlignment: mobile
                        ? CrossAxisAlignment.stretch
                        : CrossAxisAlignment.start,
                    children: [
                      copy,
                      const SizedBox(height: AppSpacing.xxl),
                      button,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: copy),
                    const SizedBox(width: AppSpacing.xxxl),
                    button,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Two gear outlines from the logo's mark, faint, at the block's right
/// edge: texture rather than a picture.
class _GearPatternPainter extends CustomPainter {
  const _GearPatternPainter({required this.compact});

  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = BrandColors.white.withValues(alpha: 0.07);
    final scale = compact ? 0.6 : 1.0;
    _gear(
      canvas,
      paint,
      Offset(size.width - 120 * scale, size.height * 0.3),
      160 * scale,
      14,
    );
    _gear(
      canvas,
      paint,
      Offset(size.width - 340 * scale, size.height + 24 * scale),
      96 * scale,
      10,
    );
  }

  static void _gear(
    Canvas canvas,
    Paint paint,
    Offset centre,
    double radius,
    int teeth,
  ) {
    final root = radius * 0.84;
    final step = 2 * math.pi / teeth;
    Offset at(double r, double angle) =>
        centre + Offset(math.cos(angle) * r, math.sin(angle) * r);

    final path = Path();
    final start = at(root, 0);
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < teeth; i++) {
      final a = i * step;
      for (final point in [
        at(radius, a + step * 0.12),
        at(radius, a + step * 0.38),
        at(root, a + step * 0.5),
      ]) {
        path.lineTo(point.dx, point.dy);
      }
      path.arcTo(
        Rect.fromCircle(center: centre, radius: root),
        a + step * 0.5,
        step * 0.5,
        false,
      );
    }
    path.close();
    canvas
      ..drawPath(path, paint)
      ..drawCircle(centre, radius * 0.36, paint);
  }

  @override
  bool shouldRepaint(_GearPatternPainter old) => old.compact != compact;
}

// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------

/// Three columns on navy: what GSUhub is, who to contact, and links; then
/// the copyright and the version.
class ExploreSiteFooter extends StatelessWidget {
  const ExploreSiteFooter({
    required this.supportContact,
    required this.version,
    required this.onSignIn,
    required this.onSeeHowItWorks,
    super.key,
  });

  final SupportContact supportContact;
  final String? version;
  final VoidCallback onSignIn;
  final VoidCallback onSeeHowItWorks;

  static final TextStyle _body = AppTypeScale.bodySmall.copyWith(
    color: BrandColors.white.withValues(alpha: 0.78),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = ScreenSize.of(constraints.maxWidth);

      final brand = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The name in words: the wordmark is shown once, in the header.
          Text(
            'General Services Unit Hub',
            style: AppTypeScale.titleLarge.copyWith(
              color: BrandColors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              'Facility reports, work orders and campus maintenance for '
              'Davao Oriental State University.',
              style: _body,
            ),
          ),
        ],
      );

      final contact = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FooterHeading('CONTACT'),
          const SizedBox(height: AppSpacing.lg),
          if (supportContact.isEmpty)
            Text('Contact your GSU administrator for support.', style: _body)
          else ...[
            if (supportContact.office.isNotEmpty)
              _FooterContact(
                icon: Icons.apartment_outlined,
                label: 'Office',
                value: supportContact.office,
                style: _body,
              ),
            if (supportContact.phone.isNotEmpty)
              _FooterContact(
                icon: Icons.call_outlined,
                label: 'Phone',
                value: supportContact.phone,
                style: _body,
              ),
            if (supportContact.email.isNotEmpty)
              _FooterContact(
                icon: Icons.mail_outline_rounded,
                label: 'Email',
                value: supportContact.email,
                style: _body,
              ),
          ],
        ],
      );

      final links = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FooterHeading('LINKS'),
          const SizedBox(height: AppSpacing.sm),
          _FooterLink(label: 'Sign in', onPressed: onSignIn),
          _FooterLink(label: 'How it works', onPressed: onSeeHowItWorks),
          const _FacebookFooterLink(),
        ],
      );

      return ColoredBox(
        color: BrandColors.navy950,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            size.gutter,
            size.isMobile ? AppSpacing.xxxl : AppSpacing.huge,
            size.gutter,
            AppSpacing.xxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ScreenSize.contentMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (size.isMobile)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        brand,
                        const SizedBox(height: AppSpacing.xxl),
                        contact,
                        const SizedBox(height: AppSpacing.xxl),
                        links,
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: brand),
                        const SizedBox(width: AppSpacing.xxl),
                        Expanded(flex: 4, child: contact),
                        const SizedBox(width: AppSpacing.xxl),
                        Expanded(flex: 3, child: links),
                      ],
                    ),
                  const SizedBox(height: AppSpacing.xxxl),
                  Divider(color: BrandColors.white.withValues(alpha: 0.14)),
                  const SizedBox(height: AppSpacing.xl),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.sm,
                    children: [
                      Text(
                        '© Davao Oriental State University – General '
                        'Services Unit',
                        style: _body,
                      ),
                      Text(
                        version == null ? 'Version 1.2.0' : 'Version $version',
                        style: _body,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _FooterHeading extends StatelessWidget {
  const _FooterHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTypeScale.labelSmall.copyWith(color: BrandColors.gold300),
    ),
  );
}

class _FooterContact extends StatelessWidget {
  const _FooterContact({
    required this.icon,
    required this.label,
    required this.value,
    required this.style,
  });

  final IconData icon;
  final String label;
  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon,
              size: 18,
              color: BrandColors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(value, style: style)),
        ],
      ),
    ),
  );
}

/// A footer link: light on navy, gold and underlined while hovered or
/// focused by keyboard, 44 tall to tap.
class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.label,
    required this.onPressed,
    this.external = false,
  });

  final String label;
  final VoidCallback onPressed;

  /// Opens in a new tab: marked with an icon, and said so.
  final bool external;

  @override
  Widget build(BuildContext context) {
    bool active(Set<WidgetState> states) =>
        states.contains(WidgetState.hovered) ||
        states.contains(WidgetState.focused);
    Color color(Set<WidgetState> states) => active(states)
        ? BrandColors.gold300
        : BrandColors.white.withValues(alpha: 0.9);

    return Semantics(
      link: true,
      label: external ? '$label, opens in a new tab' : label,
      excludeSemantics: true,
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          alignment: Alignment.centerLeft,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          side: const WidgetStatePropertyAll(BorderSide.none),
          foregroundColor: WidgetStateProperty.resolveWith(color),
          iconColor: WidgetStateProperty.resolveWith(color),
          textStyle: WidgetStateProperty.resolveWith(
            (states) => AppTypeScale.labelLarge.copyWith(
              decoration: active(states)
                  ? TextDecoration.underline
                  : TextDecoration.none,
              decorationColor: BrandColors.gold300,
              decorationThickness: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(label)),
            if (external) ...[
              const SizedBox(width: AppSpacing.sm - 2),
              const Icon(Icons.open_in_new_rounded, size: 16),
            ],
          ],
        ),
      ),
    );
  }
}

class _FacebookFooterLink extends StatelessWidget {
  const _FacebookFooterLink();

  Future<void> _open(BuildContext context) async {
    if (openExternalUrl(_gsuFacebookUrl)) return;
    await Clipboard.setData(const ClipboardData(text: _gsuFacebookUrl));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('GSU Facebook link copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) => _FooterLink(
    label: 'GSU Official Facebook',
    external: true,
    onPressed: () => _open(context),
  );
}

// ---------------------------------------------------------------------------
// Motion
// ---------------------------------------------------------------------------

/// Fades a section in, rising 12px, the first time it scrolls into view.
/// Shown at once when the system asks for less motion.
class _ScrollReveal extends StatefulWidget {
  const _ScrollReveal({required this.controller, required this.child});

  final ScrollController controller;
  final Widget child;

  @override
  State<_ScrollReveal> createState() => _ScrollRevealState();
}

class _ScrollRevealState extends State<_ScrollReveal> {
  final _key = GlobalKey();
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_scheduleCheck);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  @override
  void didUpdateWidget(covariant _ScrollReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_scheduleCheck);
    widget.controller.addListener(_scheduleCheck);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scheduleCheck);
    super.dispose();
  }

  void _scheduleCheck() {
    if (!mounted || _visible) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  void _checkVisibility() {
    if (!mounted || _visible || !widget.controller.hasClients) return;
    final renderObject = _key.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport == null) return;

    final position = widget.controller.position;
    final top =
        viewport.getOffsetToReveal(renderObject, 0).offset - position.pixels;
    if (top < position.viewportDimension * 0.92 &&
        top + renderObject.size.height > 0) {
      setState(() => _visible = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final shown = _visible || reduced;
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 400);
    return KeyedSubtree(
      key: _key,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, shown ? 0 : 12, 0),
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}
