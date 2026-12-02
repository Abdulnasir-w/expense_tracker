import 'dart:math' as math;

import 'package:expense_tracker/core/router/app_routes.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Five short pages. Each shows a small, animated slice of the real app, so
/// people see what they are getting before they start.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _PageSpec {
  const _PageSpec({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.accent,
    required this.art,
  });

  final String eyebrow;
  final String title;
  final String body;
  final Color Function(ColorScheme cs, AppPalette pal) accent;
  final Widget Function(bool active) art;
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  static final _pages = <_PageSpec>[
    _PageSpec(
      eyebrow: 'QUICK ADD',
      title: 'Log a spend in seconds',
      body:
          'Tap +, enter the amount and pick a category. Add a receipt photo if you like. That is the whole routine.',
      accent: (cs, pal) => cs.primary,
      art: (a) => _QuickAddArt(active: a),
    ),
    _PageSpec(
      eyebrow: 'INSIGHTS',
      title: 'See where it goes',
      body:
          'Clear charts break your spending down by category and compare it with last month.',
      accent: (cs, pal) => cs.secondary,
      art: (a) => _InsightsArt(active: a),
    ),
    _PageSpec(
      eyebrow: 'PLAN',
      title: 'Budgets and savings goals',
      body:
          'Set a monthly budget, see what you can spend each day, and save towards goals with milestone alerts.',
      accent: (cs, pal) => pal.warning,
      art: (a) => _PlanArt(active: a),
    ),
    _PageSpec(
      eyebrow: 'BILLS',
      title: 'Bills that ask first',
      body:
          'On the due date we remind you and ask if you paid. Nothing is recorded until you confirm.',
      accent: (cs, pal) => cs.tertiary,
      art: (a) => _BillsArt(active: a),
    ),
    _PageSpec(
      eyebrow: 'PRIVACY',
      title: 'Private, with a safety net',
      body:
          'No account needed. Your data stays on your phone, and you can back it up to Google Drive any time.',
      accent: (cs, pal) => pal.income,
      art: (a) => _PrivacyArt(active: a),
    ),
  ];

  bool get _isLast => _index == _pages.length - 1;

  void _finish() => context.go(AppRoutes.profileSetup);

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _back() => _controller.previousPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _parallax(int i, Widget child) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, c) {
        final page =
            (_controller.hasClients && _controller.position.haveDimensions)
                ? (_controller.page ?? _index.toDouble())
                : _index.toDouble();
        final d = (page - i).clamp(-1.0, 1.0);
        return Opacity(
          opacity: 1 - d.abs() * 0.75,
          child: Transform.translate(
            offset: Offset(-d * 60, 0),
            child: Transform.scale(scale: 1 - d.abs() * 0.08, child: c),
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final accent = _pages[_index].accent(cs, pal);

    return AppStatusBar(
      child: Scaffold(
        body: Stack(
          children: [
            // Glow that changes colour with each page
            Positioned.fill(
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: accent),
                duration: const Duration(milliseconds: 600),
                builder: (_, c, __) {
                  final color = c ?? accent;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.55),
                        radius: 1.0,
                        colors: [
                          color.withValues(alpha: 0.20),
                          color.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Row(
                      children: [
                        Visibility(
                          visible: _index > 0,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: IconButton(
                            onPressed: _back,
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                        ),
                        const Spacer(),
                        Visibility(
                          visible: !_isLast,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: TextButton(
                              onPressed: _finish, child: const Text('Skip')),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (i) {
                        HapticFeedback.selectionClick();
                        setState(() => _index = i);
                      },
                      itemBuilder: (_, i) {
                        final page = _pages[i];
                        final pageAccent = page.accent(cs, pal);
                        return Column(
                          children: [
                            Expanded(
                              flex: 6,
                              child: Center(
                                child: _parallax(
                                  i,
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 28),
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 340),
                                      child: _ArtFrame(
                                        child: page.art(i == _index),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(28, 26, 28, 0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      page.eyebrow,
                                      style: tt.labelMedium?.copyWith(
                                        color: pageAccent,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.6,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      page.title,
                                      style: tt.headlineSmall?.copyWith(
                                          fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      page.body,
                                      style: tt.bodyLarge?.copyWith(
                                        color: cs.onSurfaceVariant,
                                        height: 1.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  // Progress segments
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 25),
                    child: Row(
                      children: [
                        for (var i = 0; i < _pages.length; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                height: 5,
                                decoration: BoxDecoration(
                                  color: i <= _index ? accent : cs.outlineVariant,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton(
                        onPressed: _next,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            _isLast ? 'Get started' : 'Continue',
                            key: ValueKey(_isLast),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── building blocks ─────────────────────────

class _ArtFrame extends StatelessWidget {
  const _ArtFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: cs.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.4 : 0.08),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Fades and slides its child in when [active] turns true, out when false.
class _Reveal extends StatefulWidget {
  const _Reveal({
    required this.active,
    required this.child,
    this.delay = Duration.zero,
    this.dy = 18,
  });

  final bool active;
  final Widget child;
  final Duration delay;
  final double dy;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _a =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    if (widget.active) _play();
  }

  void _play() {
    Future.delayed(widget.delay, () {
      if (mounted && widget.active) _c.forward();
    });
  }

  @override
  void didUpdateWidget(covariant _Reveal old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      widget.active ? _play() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (_, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _a.value) * widget.dy),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Gentle up-and-down float.
class _Bob extends StatefulWidget {
  const _Bob({required this.child});
  final Widget child;

  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, math.sin(_c.value * 2 * math.pi) * 3.5),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _CountUp extends StatelessWidget {
  const _CountUp({required this.active, required this.value, required this.style});
  final bool active;
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: active ? value.toDouble() : 0),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) =>
          Text(NumberFormat('#,##0').format(v.round()), style: style),
    );
  }
}

/// Small tilted pill that floats over the corner of an art frame.
class _FloatBadge extends StatelessWidget {
  const _FloatBadge({
    required this.active,
    required this.icon,
    required this.text,
    required this.color,
    required this.container,
  });

  final bool active;
  final IconData icon;
  final String text;
  final Color color;
  final Color container;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _Reveal(
      active: active,
      delay: const Duration(milliseconds: 700),
      child: _Bob(
        child: Transform.rotate(
          angle: -0.05,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: container,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.surface, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(text,
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.w800, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── page 1: quick add ─────────────────────────

class _QuickAddArt extends StatelessWidget {
  const _QuickAddArt({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Reveal(
              active: active,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: pal.expenseContainer,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Text('New expense',
                        style: tt.labelLarge?.copyWith(color: pal.expense)),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CountUp(
                          active: active,
                          value: 1250,
                          style: tt.displayMedium?.copyWith(
                              fontWeight: FontWeight.w800, color: pal.expense),
                        ),
                        const SizedBox(width: 4),
                        Container(width: 3, height: 40, color: pal.expense),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _Reveal(
              active: active,
              delay: const Duration(milliseconds: 180),
              child: const Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _Pill('Food', Icons.restaurant_rounded, selected: true),
                  _Pill('Transport', Icons.directions_bus_rounded),
                  _Pill('Bills', Icons.receipt_rounded),
                  _Pill('Receipt', Icons.photo_camera_rounded),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _Reveal(
              active: active,
              delay: const Duration(milliseconds: 340),
              child: Container(
                width: double.infinity,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: pal.expense,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text('Save expense',
                    style: tt.labelLarge?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        Positioned(
          top: -40,
          right: -10,
          child: _FloatBadge(
            active: active,
            icon: Icons.check_circle_rounded,
            text: 'Saved in 5 sec',
            color: pal.income,
            container: pal.incomeContainer,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.icon, {this.selected = false});
  final String label;
  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? cs.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 15,
              color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── page 2: insights ─────────────────────────

class _InsightsArt extends StatelessWidget {
  const _InsightsArt({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    final parts = <(String, double, Color)>[
      ('Food', 0.48, cs.primary),
      ('Bills', 0.27, cs.secondary),
      ('Travel', 0.16, cs.tertiary),
      ('Fun', 0.09, pal.warning),
    ];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: active ? 1 : 0),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (_, p, __) => CustomPaint(
                  painter: _MiniDonutPainter(
                    parts: [for (final x in parts) (x.$2, x.$3)],
                    track: cs.surfaceContainerHighest,
                    progress: p,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Spent',
                            style: tt.labelSmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                        Text('14.2K',
                            style: tt.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < parts.length; i++)
                    _Reveal(
                      active: active,
                      delay: Duration(milliseconds: 200 + i * 110),
                      dy: 10,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                  color: parts[i].$3, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(parts[i].$1, style: tt.bodyMedium)),
                            Text('${(parts[i].$2 * 100).round()}%',
                                style: tt.labelMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: -44,
          right: -10,
          child: _FloatBadge(
            active: active,
            icon: Icons.trending_down_rounded,
            text: '12% less than last month',
            color: pal.income,
            container: pal.incomeContainer,
          ),
        ),
      ],
    );
  }
}

class _MiniDonutPainter extends CustomPainter {
  _MiniDonutPainter({
    required this.parts,
    required this.track,
    required this.progress,
  });

  final List<(double, Color)> parts;
  final Color track;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track.withValues(alpha: 0.5),
    );

    var start = -math.pi / 2;
    for (final p in parts) {
      final sweep = p.$1 * 2 * math.pi * progress;
      if (sweep > 0.07) {
        canvas.drawArc(
          rect,
          start + 0.03,
          sweep - 0.06,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = p.$2,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MiniDonutPainter old) =>
      old.progress != progress;
}

// ───────────────────────── page 3: budgets & goals ─────────────────────────

class _PlanArt extends StatelessWidget {
  const _PlanArt({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Monthly budget',
                    style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: pal.warning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('82% used',
                      style: tt.labelMedium?.copyWith(
                          color: pal.warning, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: active ? 0.82 : 0),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 12,
                borderRadius: BorderRadius.circular(6),
                color: pal.warning,
                backgroundColor: cs.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Spent 8,200',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const Spacer(),
                Text('About 120 a day left',
                    style: tt.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800, color: pal.warning)),
              ],
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: cs.outlineVariant),
            const SizedBox(height: 16),
            _Reveal(
              active: active,
              delay: const Duration(milliseconds: 350),
              child: Row(
                children: [
                  SizedBox(
                    width: 50,
                    height: 50,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: active ? 0.45 : 0),
                          duration: const Duration(milliseconds: 1200),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, __) => CircularProgressIndicator(
                            value: v,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                            color: cs.primary,
                            backgroundColor: cs.primary.withValues(alpha: 0.15),
                          ),
                        ),
                        Center(
                          child: Text('45%',
                              style: tt.labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Emergency fund',
                            style: tt.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        Text('45,000 of 100,000',
                            style: tt.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  Icon(Icons.flag_rounded, color: cs.primary),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: -44,
          right: -10,
          child: _FloatBadge(
            active: active,
            icon: Icons.notifications_active_rounded,
            text: 'Alert at 50%',
            color: cs.primary,
            container: cs.primaryContainer,
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── page 4: bills ask first ─────────────────────────

class _BillsArt extends StatefulWidget {
  const _BillsArt({required this.active});
  final bool active;

  @override
  State<_BillsArt> createState() => _BillsArtState();
}

class _BillsArtState extends State<_BillsArt> {
  bool _paid = false;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    if (widget.active) _simulate();
  }

  /// Plays a tiny story: the bill is due, then "Yes, paid" gets tapped.
  void _simulate() {
    final token = ++_token;
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted && token == _token && widget.active) {
        setState(() => _paid = true);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _BillsArt old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      if (widget.active) {
        setState(() => _paid = false);
        _simulate();
      } else {
        _token++;
        setState(() => _paid = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final active = widget.active;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Notification mock
            _Reveal(
              active: active,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.account_balance_wallet_rounded,
                          size: 18, color: cs.onPrimary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bill due today',
                              style: tt.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                            'Room rent: Rs 25,000 is due today. Tap to confirm you paid it.',
                            style: tt.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Text('9:00',
                        style: tt.labelSmall
                            ?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Confirm card mock
            _Reveal(
              active: active,
              delay: const Duration(milliseconds: 250),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: cs.tertiary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.home_rounded, color: cs.tertiary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Room rent',
                                  style: tt.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              Text('Due today',
                                  style: tt.bodySmall?.copyWith(
                                      color: pal.warning,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        Text('Rs 25,000',
                            style: tt.titleSmall?.copyWith(
                                color: pal.expense,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: _paid
                          ? Container(
                              key: const ValueKey('done'),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: pal.incomeContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      size: 18, color: pal.income),
                                  const SizedBox(width: 8),
                                  Text('Recorded in your transactions',
                                      style: TextStyle(
                                          color: pal.income,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13)),
                                ],
                              ),
                            )
                          : IgnorePointer(
                              key: const ValueKey('ask'),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: FilledButton.icon(
                                      onPressed: () {},
                                      icon: const Icon(Icons.check_rounded,
                                          size: 18),
                                      label: const Text('Yes, paid'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: OutlinedButton(
                                      onPressed: () {},
                                      child: const Text('Not yet'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Positioned(
          top: -44,
          right: -10,
          child: _FloatBadge(
            active: active,
            icon: Icons.verified_user_rounded,
            text: 'You stay in control',
            color: cs.tertiary,
            container: cs.tertiaryContainer,
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── page 5: privacy & backup ─────────────────────────

class _PrivacyArt extends StatelessWidget {
  const _PrivacyArt({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    const points = [
      'Works fully offline',
      'No account or sign-up',
      'Receipts stay on your phone',
      'Optional Google Drive backup',
    ];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Reveal(
              active: active,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.primary.withValues(alpha: 0.08),
                    ),
                  ),
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.primary.withValues(alpha: 0.14),
                    ),
                  ),
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: pal.heroGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child:
                        Icon(Icons.shield_rounded, size: 30, color: pal.onHero),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < points.length; i++)
              _Reveal(
                active: active,
                delay: Duration(milliseconds: 250 + i * 130),
                dy: 10,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded,
                          size: 20, color: pal.income),
                      const SizedBox(width: 10),
                      Expanded(child: Text(points[i], style: tt.bodyLarge)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Positioned(
          top: -44,
          right: -10,
          child: _FloatBadge(
            active: active,
            icon: Icons.cloud_done_rounded,
            text: 'Backup to Drive',
            color: cs.primary,
            container: cs.primaryContainer,
          ),
        ),
      ],
    );
  }
}