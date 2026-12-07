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
          // Cozy dusk photo in Dark mode; bright daytime study desk photo in Light mode
          IgnorePointer(
            child: Image(
              image: AssetImage(
                p.isDark
                    ? 'assets/images/cozy_study_bg.png'
                    : 'assets/images/light_study_bg.png',
              ),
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
            // Light mode locked: sharp unblurred daytime study photo with Figma light scrim
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.30, 0.70, 1.0],
                      colors: [
                        Color(0x29201A15),
                        Color(0x05E5CA9D),
                        Color(0x05E5CA9D),
                        Color(0x26292117),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            // Light mode idle: blurred daytime study desk photo with bright airy warm frosted veil
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.30, 0.70, 1.0],
                        colors: [
                          Color(0x521F1812),
                          Color(0x4DF5ECDE),
                          Color(0x45F2E7D6),
                          Color(0x5CEAE0CF),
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
