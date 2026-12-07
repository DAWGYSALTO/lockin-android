import 'dart:ui';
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

    return Container(
      color: p.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cozy study dusk photograph from Figma design
          const IgnorePointer(
            child: Image(
              image: AssetImage('assets/images/cozy_study_bg.png'),
              fit: BoxFit.cover,
            ),
          ),
          if (p.isDark)
            if (locked)
              // Sharp unblurred original picture while locked, with only a light atmospheric vignette
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.35, 0.72, 1.0],
                        colors: [
                          Color(0x520A0705),
                          Color(0x240C0907),
                          Color(0x380A0806),
                          Color(0x85070504),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              // Full-bleed darker frosted glass blur veil on setup screens
              Positioned.fill(
                child: IgnorePointer(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.0, 0.38, 0.70, 1.0],
                          colors: [
                            Color(0xBA0B0806),
                            Color(0x8C130E0A),
                            Color(0xA30B0806),
                            Color(0xDC060503),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
          else if (locked)
            // Light mode locked: sharp unblurred cozy photo with subtle warm cream edge veil for legibility
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.24, 0.74, 1.0],
                      colors: [
                        Color(0xB8F6EFE5),
                        Color(0x1AF6EFE5),
                        Color(0x2EF2E8DA),
                        Color(0xB3F5EDE2),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            // Light mode idle: full-bleed airy warm frosted glass blur over the cozy study photo
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.38, 0.70, 1.0],
                        colors: [
                          Color(0xCCF5EEE4),
                          Color(0xADF2E7D8),
                          Color(0xBFF0E4D4),
                          Color(0xD9F4ECE1),
                        ],
                      ),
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
