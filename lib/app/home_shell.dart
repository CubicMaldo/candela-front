import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/invalidation.dart';
import '../router/routes.dart';
import '../theme.dart';
import 'widgets.dart' show BrandMark;

/// Root of the authenticated app — a 4-tab bottom bar (Map, Feed, Plans,
/// Profile) plus a floating check-in button that stays visible above the bar
/// on every tab.
class HomeShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const HomeShell({required this.navigationShell, super.key});

  void _onTab(WidgetRef ref, int i) {
    final current = navigationShell.currentIndex;
    if (i != current) HapticFeedback.selectionClick();
    if (i == 0 && current != 0) refreshMapLiveData(ref.invalidate);
    navigationShell.goBranch(i, initialLocation: i == current);
  }

  void _openCheckIn(BuildContext context) {
    HapticFeedback.mediumImpact();
    context.push(Routes.checkin);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = navigationShell.currentIndex;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onTab(ref, 0);
      },
      child: Scaffold(
        extendBody: true,
        body: TweenAnimationBuilder<double>(
          key: ValueKey(index),
          tween: Tween(begin: 0.65, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          builder: (context, opacity, child) =>
              Opacity(opacity: opacity, child: child),
          child: navigationShell,
        ),
        floatingActionButton: _CheckInFab(onTap: () => _openCheckIn(context)),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        bottomNavigationBar: _NavBar(
          index: index,
          onChanged: (i) => _onTab(ref, i),
        ),
      ),
    );
  }
}

class _CheckInFab extends StatefulWidget {
  final VoidCallback onTap;
  const _CheckInFab({required this.onTap});

  @override
  State<_CheckInFab> createState() => _CheckInFabState();
}

class _CheckInFabState extends State<_CheckInFab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Hacer check-in',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.cta,
              border: Border.all(
                color: p.bg,
                width: 4,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: p.dark ? .35 : .14),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: BrandMark(size: 24, color: p.onCta, point: p.ctaPoint),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const _NavBar({required this.index, required this.onChanged});

  static const _icons = [
    Icons.map_outlined,
    Icons.image_outlined,
    Icons.calendar_today_outlined,
    Icons.person_outline_rounded,
  ];

  static const _labels = ['Mapa', 'Feed', 'Planes', 'Perfil'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          decoration: BoxDecoration(
            color: p.nav,
            border: Border(top: BorderSide(color: p.line)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: kNavBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    _tab(p, 0),
                    _tab(p, 1),
                    const SizedBox(width: 76),
                    _tab(p, 2),
                    _tab(p, 3),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(CandelaPalette p, int i) {
    final active = i == index;
    final color = active ? p.t1 : p.t3;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: _labels[i],
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_icons[i], size: 22, color: color),
              const SizedBox(height: 4),
              Text(
                _labels[i],
                style: candelaType(
                  size: 11,
                  weight: active ? FontWeight.w500 : FontWeight.w400,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
