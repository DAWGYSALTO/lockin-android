import 'package:material_ui/material_ui.dart';
import '../theme/glass_theme.dart';

class AmbientGlassBackground extends StatelessWidget {
  final bool locked;
  final Widget child;

  const AmbientGlassBackground({
    super.key,
    required this.locked,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: locked);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      color: p.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -140,
            left: -80,
            right: -40,
            height: 440,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.25, -0.3),
                    radius: 0.95,
                    colors: [
                      p.ambientTop.withValues(alpha: p.isDark ? 0.55 : 0.72),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -160,
            left: -60,
            right: -90,
            height: 460,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.35, 0.35),
                    radius: 0.95,
                    colors: [
                      p.ambientBottom.withValues(alpha: p.isDark ? 0.48 : 0.65),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
