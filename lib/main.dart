import 'dart:async';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'screens/activity_screen.dart';
import 'screens/home_screen.dart';
import 'screens/locked_screen.dart';
import 'screens/seals_screen.dart';
import 'services/lock_channel.dart';
import 'sheets/settings_sheet.dart';
import 'theme/glass_theme.dart';
import 'widgets/ambient_background.dart';
import 'widgets/glass_surface.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const LockInApp());
}

class LockInApp extends StatefulWidget {
  final LockController? controller;

  const LockInApp({super.key, this.controller});

  @override
  State<LockInApp> createState() => _LockInAppState();
}

class _LockInAppState extends State<LockInApp> with WidgetsBindingObserver {
  late final LockController _controller = widget.controller ?? LockController();
  Timer? _ticker;
  int _tabIndex = 0;
  int _lockedPollSeconds = 0;
  bool? _lastImmersiveFullPhone;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_syncSystemUiMode);
    _controller.refresh();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _controller.tick();
      if (_controller.state.isLocked || _controller.state.pomodoro.isBreak) {
        _lockedPollSeconds += 1;
        if (_lockedPollSeconds >= 3) {
          _lockedPollSeconds = 0;
          _controller.refresh();
        }
      } else {
        _lockedPollSeconds = 0;
      }
    });
  }

  void _syncSystemUiMode() {
    final immersive =
        _controller.state.isLocked && _controller.state.mode == 'full_phone';
    if (_lastImmersiveFullPhone == immersive) return;
    _lastImmersiveFullPhone = immersive;
    if (immersive) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_syncSystemUiMode);
    _ticker?.cancel();
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.refresh();
    }
  }

  ThemeMode _resolveThemeMode(String pref) {
    if (pref == 'light') return ThemeMode.light;
    if (pref == 'system') return ThemeMode.system;
    return ThemeMode.dark;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final mode = _resolveThemeMode(_controller.state.themeMode);
        return MaterialApp(
          title: 'LockIn',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: ThemeData(
            brightness: Brightness.light,
            useMaterial3: true,
            fontFamily: 'Inter',
            scaffoldBackgroundColor: const Color(0xFFF3ECE2),
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            useMaterial3: true,
            fontFamily: 'Inter',
            scaffoldBackgroundColor: const Color(0xFF0D0A08),
          ),
          home: _RootShell(
            controller: _controller,
            tabIndex: _tabIndex,
            onTabChanged: (idx) => setState(() => _tabIndex = idx),
          ),
        );
      },
    );
  }
}

class _RootShell extends StatelessWidget {
  final LockController controller;
  final int tabIndex;
  final ValueChanged<int> onTabChanged;

  const _RootShell({
    required this.controller,
    required this.tabIndex,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    final locked = controller.state.isLocked;
    final p = GlassPalette.of(context, locked: locked);
    final emergency = controller.state.emergency;

    final overlayStyle = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: AmbientGlassBackground(
          locked: locked,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            SvgPicture.asset(
                              p.isDark
                                  ? 'assets/icons/clock_keyhole_logo.svg'
                                  : 'assets/icons/clock_keyhole_logo_light.svg',
                              width: 30,
                              height: 30,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'lock in',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                height: 1.25,
                                letterSpacing: -0.2,
                                color: p.isDark
                                    ? p.textPrimary
                                    : const Color(0xFFFFF4E4),
                                shadows: p.isDark
                                    ? null
                                    : const [
                                        Shadow(
                                          color: Color(0x8C140F0A),
                                          blurRadius: 3,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: locked ? null : () => onTabChanged(2),
                              child: GlassSurface(
                                locked: locked,
                                borderRadius: 20,
                                child: Container(
                                  height: 40,
                                  constraints: const BoxConstraints(
                                    minWidth: 74,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      SvgPicture.asset(
                                        p.isDark
                                            ? 'assets/icons/shield_seal.svg'
                                            : 'assets/icons/shield_seal_light.svg',
                                        width: 16,
                                        height: 16,
                                        colorFilter: ColorFilter.mode(
                                          emergency.remaining > 0
                                              ? p.accent
                                              : p.danger,
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${emergency.remaining}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          height: 1.25,
                                          color: emergency.remaining > 0
                                              ? p.accent
                                              : p.danger,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (!locked) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => showGlassSheet(
                                  context: context,
                                  builder: (_) =>
                                      SettingsSheet(controller: controller),
                                ),
                                child: GlassSurface(
                                  borderRadius: 20,
                                  child: SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: Center(
                                      child: SvgPicture.asset(
                                        'assets/icons/settings_sliders.svg',
                                        width: 20,
                                        height: 20,
                                        colorFilter: ColorFilter.mode(
                                          p.textPrimary,
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: locked
                      ? LockedScreen(controller: controller)
                      : IndexedStack(
                          index: tabIndex,
                          children: [
                            HomeScreen(controller: controller),
                            ActivityScreen(controller: controller),
                            SealsScreen(controller: controller),
                          ],
                        ),
                ),
                if (!locked)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                      child: _GlassBottomDock(
                        tabIndex: tabIndex,
                        onSelect: onTabChanged,
                      ),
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

class _GlassBottomDock extends StatelessWidget {
  final int tabIndex;
  final ValueChanged<int> onSelect;

  const _GlassBottomDock({required this.tabIndex, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final p = GlassPalette.of(context);
    const items = [
      ('assets/icons/nav_lock.svg', 'Lock'),
      ('assets/icons/nav_activity.svg', 'Activity'),
      ('assets/icons/nav_seals.svg', 'Seals'),
    ];

    return GlassSurface(
      borderRadius: 32,
      elevated: true,
      borderWidth: 1.0,
      borderColor:
          p.isDark ? const Color(0x8CFFF5E0) : const Color(0xBAFFF1D7),
      padding: const EdgeInsets.all(6),
      child: Row(
        children: List.generate(items.length, (idx) {
          final (iconAsset, label) = items[idx];
          final active = tabIndex == idx;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: idx == items.length - 1 ? 0 : 4),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (!active) {
                    HapticFeedback.selectionClick();
                    onSelect(idx);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(23),
                    color: active
                        ? (p.isDark
                            ? const Color(0x2EF0BD76)
                            : const Color(0x2E855115))
                        : Colors.transparent,
                    border: active
                        ? Border.all(
                            color: p.isDark
                                ? const Color(0x33FFD69B)
                                : const Color(0x336B5945),
                            width: 1,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        iconAsset,
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(
                          active ? p.accent : p.textSecondary,
                          BlendMode.srcIn,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.25,
                          fontWeight:
                              active ? FontWeight.w600 : FontWeight.w500,
                          color: active ? p.textPrimary : p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
