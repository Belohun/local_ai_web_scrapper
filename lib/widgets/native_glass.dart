import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'adaptive.dart';

/// Lightweight surface helpers used across the app.
///
/// The interactive "Liquid Glass" material now comes from the
/// [`flutter_glass_morphism`](https://pub.dev/packages/flutter_glass_morphism)
/// package (see the adaptive controls in `adaptive.dart`). These helpers only
/// provide the ambient canvas and the static content surfaces the glass
/// controls float over.

/// The ambient gradient canvas every screen is laid over.
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFEFF3F7),
            Color(0xFFDCE6EC),
            Color(0xFFE7ECEF),
          ],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: _Blob(
              color: StanHandelTheme.accent.withValues(alpha: 0.28),
              size: 280,
            ),
          ),
          Positioned(
            bottom: -100,
            left: -70,
            child: _Blob(
              color: StanHandelTheme.contrast2.withValues(alpha: 0.22),
              size: 320,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

/// A translucent, rounded content surface — the default container for list
/// content. Static content only; native controls placed inside supply their
/// own Liquid Glass.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.radius = 26,
    this.tint,
    this.opacity = 0.55,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? tint;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final fill = (tint ?? CupertinoColors.white).withValues(alpha: opacity);

    Widget surface = ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          color: fill,
          border: Border.all(
            color: CupertinoColors.white.withValues(alpha: 0.5),
            width: 1,
          ),
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: child,
        ),
      ),
    );

    if (onTap != null) {
      surface = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: surface,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: StanHandelTheme.contrast.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: surface,
    );
  }
}

/// A translucent, blurred [AppBar] that lets content scroll underneath it —
/// the hallmark of a Liquid Glass navigation surface.
PreferredSizeWidget glassAppBar({
  required String title,
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
  bool autoBack = true,
}) {
  return AppBar(
    automaticallyImplyLeading: autoBack,
    title: Text(title),
    actions: actions,
    bottom: bottom,
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    flexibleSpace: ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.45),
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.5),
                width: 0.6,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A translucent, blurred [CupertinoNavigationBar] — kept for reference but
/// not used while the app runs on [MaterialApp].
ObstructingPreferredSizeWidget glassNavBar({
  required String title,
  Widget? leading,
  Widget? trailing,
  bool automaticallyImplyLeading = true,
}) {
  return CupertinoNavigationBar(
    middle: Text(title, style: StanHandelTheme.navTitle),
    leading: leading,
    trailing: trailing,
    automaticallyImplyLeading: automaticallyImplyLeading,
    backgroundColor: CupertinoColors.white.withValues(alpha: 0.55),
    border: Border(
      bottom: BorderSide(
        color: CupertinoColors.white.withValues(alpha: 0.5),
        width: 0.6,
      ),
    ),
  );
}

/// Top inset that clears a translucent [AppBar] so content does not start
/// underneath it.
double navContentInset(BuildContext context) =>
    MediaQuery.of(context).padding.top + kToolbarHeight + 8;

/// A natively-rendered SF Symbol on Apple; a regular [Icon] on other platforms.
///
/// Delegates to [adaptiveIcon] from `adaptive.dart`.
Widget glassIcon(String symbol, {double size = 18, Color? color}) =>
    adaptiveIcon(symbol, size: size, color: color);

/// Shows a brief, auto-dismissing Cupertino-style toast (a Liquid-Glass
/// replacement for Material's `SnackBar`).
void showGlassToast(BuildContext context, String message) {
  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 24,
      right: 24,
      bottom: MediaQuery.of(context).padding.bottom + 90,
      child: IgnorePointer(
        child: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: StanHandelTheme.contrast.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  message,
                  style: const TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  Future.delayed(const Duration(seconds: 2), entry.remove);
}











