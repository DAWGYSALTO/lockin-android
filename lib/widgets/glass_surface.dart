import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/glass_theme.dart';

class GlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool elevated;
  final bool locked;
  final bool pearlLight;
  final Color? tintOverride;
  final double? borderWidth;
  final Color? borderColor;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.padding,
    this.elevated = false,
    this.locked = false,
    this.pearlLight = false,
    this.tintOverride,
    this.borderWidth,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: locked);

    if (p.isDark) {
      final base = tintOverride ?? (elevated ? p.glassElevated : p.glassFill);
      final gradColors = tintOverride == null
          ? [
              Color.alphaBlend(
                Color.fromRGBO(255, 242, 219, elevated ? 0.14 : 0.10),
                base,
              ),
              Color.alphaBlend(
                const Color.fromRGBO(219, 207, 186, 0.03),
                base,
              ),
              Color.alphaBlend(
                const Color.fromRGBO(255, 237, 209, 0.07),
                base,
              ),
            ]
          : null;

      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x4D050402),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(borderRadius),
                color: gradColors == null ? base : null,
                gradient: gradColors != null
                    ? LinearGradient(
                        begin: const Alignment(-0.85, -0.95),
                        end: const Alignment(0.85, 0.95),
                        stops: const [0.09, 0.46, 0.86],
                        colors: gradColors,
                      )
                    : null,
                border: Border.all(
                  color: borderColor ?? const Color(0x52FFF5E0),
                  width: borderWidth ?? 0.65,
                ),
              ),
              child: padding != null
                  ? Padding(padding: padding!, child: child)
                  : child,
            ),
          ),
        ),
      );
    }

    final lightBase = tintOverride ??
        (pearlLight
            ? const Color(0xBAFFF8EC)
            : (elevated ? const Color(0xDCF3E9D8) : const Color(0xCCF2E7D5)));
    final lightGradColors = tintOverride == null
        ? (pearlLight
            ? [
                Color.alphaBlend(
                  const Color.fromRGBO(255, 252, 245, 0.28),
                  lightBase,
                ),
                Color.alphaBlend(
                  const Color.fromRGBO(242, 228, 205, 0.10),
                  lightBase,
                ),
              ]
            : [
                Color.alphaBlend(
                  const Color.fromRGBO(255, 248, 235, 0.26),
                  lightBase,
                ),
                Color.alphaBlend(
                  const Color.fromRGBO(232, 219, 194, 0.06),
                  lightBase,
                ),
                Color.alphaBlend(
                  const Color.fromRGBO(224, 198, 163, 0.14),
                  lightBase,
                ),
              ])
        : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: pearlLight
                ? const Color(0x1F483520)
                : const Color(0x2423190E),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              color: lightGradColors == null ? lightBase : null,
              gradient: lightGradColors != null
                  ? LinearGradient(
                      begin: const Alignment(-0.85, -0.95),
                      end: const Alignment(0.85, 0.95),
                      stops: pearlLight
                          ? const [0.09, 0.86]
                          : const [0.09, 0.46, 0.86],
                      colors: lightGradColors,
                    )
                  : null,
              border: Border.all(
                color: borderColor ??
                    (pearlLight
                        ? const Color(0xEBFFF9E9)
                        : const Color(0xD6FFF5E2)),
                width: borderWidth ?? 0.65,
              ),
            ),
            child: padding != null ? Padding(padding: padding!, child: child) : child,
          ),
        ),
      ),
    );
  }
}

class GlassPillButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool primary;
  final bool locked;
  final bool danger;
  final double minHeight;

  const GlassPillButton({
    super.key,
    required this.child,
    required this.onTap,
    this.primary = false,
    this.locked = false,
    this.danger = false,
    this.minHeight = 52,
  });

  @override
  State<GlassPillButton> createState() => _GlassPillButtonState();
}

class _GlassPillButtonState extends State<GlassPillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context, locked: widget.locked);
    final disabled = widget.onTap == null;

    Color bg;
    Color fg;
    Color border;

    if (widget.primary) {
      bg = widget.danger ? p.danger : p.ctaFill;
      fg = widget.danger ? Colors.white : p.ctaInk;
      border = widget.danger
          ? Colors.transparent
          : (p.isDark ? const Color(0xA6FFEBC7) : const Color(0xA6F3E5D0));
    } else if (widget.danger) {
      bg = p.danger.withValues(alpha: 0.14);
      fg = p.danger;
      border = p.danger.withValues(alpha: 0.35);
    } else {
      bg = p.glassElevated;
      fg = p.textPrimary;
      border = p.glassBorderTop.withValues(alpha: p.isDark ? 0.35 : 0.85);
    }

    final useWarmGradient = widget.primary && !widget.danger;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: disabled ? 0.45 : 1.0,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        scale: _pressed && !disabled ? 0.97 : 1.0,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
          onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
          onTapCancel: disabled ? null : () => setState(() => _pressed = false),
          onTap: disabled
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onTap?.call();
                },
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: useWarmGradient
                  ? [
                      BoxShadow(
                        color: p.isDark
                            ? const Color(0x401A0D03)
                            : const Color(0x2923190E),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: widget.primary
                    ? ImageFilter.blur(sigmaX: 0, sigmaY: 0)
                    : ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  constraints: BoxConstraints(minHeight: widget.minHeight),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: useWarmGradient ? null : bg,
                    gradient: useWarmGradient
                        ? LinearGradient(
                            begin: const Alignment(-0.75, -0.9),
                            end: const Alignment(0.75, 0.9),
                            stops: const [0.09, 0.86],
                            colors: p.isDark
                                ? const [
                                    Color(0xFFFFD9A3),
                                    Color(0xFFEBAD63),
                                  ]
                                : const [
                                    Color(0xFFF8D39A),
                                    Color(0xFFE2AD60),
                                  ],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: border,
                      width: widget.primary ? 0.75 : 0.65,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                    child: IconTheme.merge(
                      data: IconThemeData(color: fg, size: 18),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) {
      final p = GlassPalette.of(ctx);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
              ),
              decoration: BoxDecoration(
                color: p.isDark
                    ? const Color(0xEB17120E)
                    : const Color(0xF0FAF4EC),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border(
                  top: BorderSide(
                    color: p.glassBorderTop.withValues(alpha: p.isDark ? 0.32 : 0.9),
                    width: 0.75,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: p.textTertiary.withValues(alpha: 0.45),
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                        child: builder(ctx),
                      ),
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


class GlassSegmentedOption<T> {
  final T value;
  final String label;

  const GlassSegmentedOption({required this.value, required this.label});
}

class GlassSegmentedControl<T> extends StatelessWidget {
  final List<GlassSegmentedOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  const GlassSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    final index = options.indexWhere((o) => o.value == value).clamp(0, options.length - 1);

    return GlassSurface(
      borderRadius: 999,
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: 40,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / options.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  left: index * itemWidth,
                  top: 0,
                  bottom: 0,
                  width: itemWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: p.isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                  ),
                ),
                Row(
                  children: options.map((opt) {
                    final selected = opt.value == value;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (!selected) {
                            HapticFeedback.selectionClick();
                            onChanged(opt.value);
                          }
                        },
                        child: Center(
                          child: Text(
                            opt.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected ? p.textPrimary : p.textSecondary,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
