import 'dart:async';
import 'package:cupertino_ui/cupertino_ui.dart';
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
            scaffoldBackgroundColor: const Color(0xFFF2F4F8),
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF050609),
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

    final overlayStyle = p.isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          )
        : SystemUiOverlayStyle.dark.copyWith(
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
            child: Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                locked
                                    ? CupertinoIcons.lock_fill
                                    : CupertinoIcons.lock_open,
                                size: 19,
                                color: locked ? p.accent : p.textPrimary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'LockIn',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.4,
                                  color: p.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: locked ? null : () => onTabChanged(2),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 44),
                                  child: GlassSurface(
                                    locked: locked,
                                    borderRadius: 999,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: emergency.remaining > 0
                                                ? p.accent
                                                : p.danger,
                                          ),
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          '${emergency.remaining}/${emergency.limit}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: p.textSecondary,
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
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 44,
                                      minHeight: 44,
                                    ),
                                    child: GlassSurface(
                                      borderRadius: 999,
                                      padding: const EdgeInsets.all(12),
                                      child: Icon(
                                        CupertinoIcons.slider_horizontal_3,
                                        size: 18,
                                        color: p.textPrimary,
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
                  ],
                ),
                if (!locked)
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 14,
                    child: SafeArea(
                      top: false,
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
      (CupertinoIcons.lock, 'Lock'),
      (CupertinoIcons.clock, 'Activity'),
      (CupertinoIcons.shield, 'Seals'),
    ];

    return GlassSurface(
      borderRadius: 999,
      elevated: true,
      padding: const EdgeInsets.all(5),
      child: Row(
        children: List.generate(items.length, (idx) {
          final (icon, label) = items[idx];
          final active = tabIndex == idx;
          return Expanded(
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
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: active
                      ? (p.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white)
                      : Colors.transparent,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: active ? p.textPrimary : p.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
