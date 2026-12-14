import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';
import '../../state/providers.dart';

/// Theme-aware animated splash overlay shown briefly on app launch.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_completed) {
          _completed = true;
          widget.onDone();
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ctl.isAnimating && !_completed) {
      final reduce = ref.read(reduceMotionProvider) || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
      if (reduce) {
        _completed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onDone();
        });
      } else {
        _ctl.forward();
      }
    }
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _skip() {
    if (_completed) return;
    _completed = true;
    _ctl.stop();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final isDark = t.bg.computeLuminance() < 0.4;

    return AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) {
        final v = _ctl.value;
        // Entrance 0.0 -> 0.55, hold 0.55 -> 0.72, smooth fade-out 0.72 -> 1.0.
        final logoT = Curves.easeOutBack.transform((v / 0.42).clamp(0.0, 1.0));
        final ringT = Curves.easeOutCubic.transform(((v - 0.08) / 0.48).clamp(0.0, 1.0));
        final textT = Curves.easeOutCubic.transform(((v - 0.20) / 0.34).clamp(0.0, 1.0));
        final exitT = Curves.easeInCubic.transform(((v - 0.72) / 0.28).clamp(0.0, 1.0));
        final overallOpacity = 1.0 - exitT;
        final overallScale = 1.0 + exitT * 0.04;

        return IgnorePointer(
          ignoring: exitT > 0,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _skip,
            child: Opacity(
              opacity: overallOpacity.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: overallScale,
                child: Container(
                  color: t.bg,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      // Theme-specific subtle ambient glow or editorial grid.
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SplashBackdropPainter(
                            tokens: t,
                            progress: ringT,
                            isDark: isDark,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              // Expanding accent pulse ring.
                              Transform.scale(
                                scale: 0.85 + ringT * 0.55,
                                child: Opacity(
                                  opacity: (1.0 - ringT).clamp(0.0, 0.55),
                                  child: Container(
                                    width: 106,
                                    height: 106,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(t.id == 'editorial' ? t.rMd : 30),
                                      border: Border.all(color: t.accent, width: 2.2),
                                    ),
                                  ),
                                ),
                              ),
                              // Main app icon badge.
                              Transform.scale(
                                scale: 0.65 + logoT * 0.35,
                                child: Container(
                                  width: 88,
                                  height: 88,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(t.id == 'editorial' ? t.rMd : 24),
                                    boxShadow: t.shadows,
                                    border: Border.all(
                                      color: t.accent.withValues(alpha: 0.35),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(t.id == 'editorial' ? t.rMd : 22),
                                    child: Image.asset(
                                      'assets/images/main-icon-leaf.webp',
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Opacity(
                            opacity: textT,
                            child: Transform.translate(
                              offset: Offset(0, (1 - textT) * 14),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    'Calyx',
                                    style: context.tx.h1.copyWith(
                                      color: t.text,
                                      fontSize: 34,
                                      letterSpacing: -0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: t.accentSoft,
                                      borderRadius: BorderRadius.circular(t.rPill),
                                    ),
                                    child: Text(
                                      '${t.name} · Local-first',
                                      style: context.tx.body(
                                        12,
                                        weight: FontWeight.w700,
                                        color: t.accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SplashBackdropPainter extends CustomPainter {
  _SplashBackdropPainter({
    required this.tokens,
    required this.progress,
    required this.isDark,
  });

  final CalyxTokens tokens;
  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 20);
    final maxR = math.max(size.width, size.height) * 0.45;
    final glowRadius = maxR * (0.45 + 0.55 * progress);

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          tokens.accent.withValues(alpha: isDark ? 0.22 : 0.14),
          tokens.accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: glowRadius));

    canvas.drawCircle(center, glowRadius, glowPaint);

    // Editorial theme gets subtle architectural hairline crosshairs.
    if (tokens.id == 'editorial') {
      final linePaint = Paint()
        ..color = tokens.hair.withValues(alpha: 0.55 * progress)
        ..strokeWidth = 1;
      canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), linePaint);
      canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashBackdropPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.tokens.id != tokens.id;
}
