import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_glass_morphism/flutter_glass_morphism.dart';

import '../theme.dart';

// ── Glass value types ────────────────────────────────────────────────────────

/// A lightweight, platform-independent description of an icon.
///
/// This replaces `cupertino_native`'s `CNSymbol`. It carries the original SF
/// Symbol [name] (mapped to a Flutter [IconData] via [sfSymbolFallback]) plus
/// an optional [size] and [color].
class GlassSymbol {
  const GlassSymbol(this.name, {this.size, this.color});

  final String name;
  final double? size;
  final Color? color;
}

/// A single entry in an [AdaptiveTabBar].
///
/// This replaces `cupertino_native`'s `CNTabBarItem`.
class GlassTabItem {
  const GlassTabItem({this.label, this.icon});

  final String? label;
  final GlassSymbol? icon;
}

// ── SF Symbol → Flutter icon mapping ─────────────────────────────────────────

/// Maps an SF Symbol name to a [IconData] fallback for non-Apple platforms.
IconData sfSymbolFallback(String name) => _sfMap[name] ?? Icons.circle_outlined;

final _sfMap = <String, IconData>{
  'list.bullet': CupertinoIcons.list_bullet,
  'square.stack.3d.up': CupertinoIcons.square_stack_3d_up,
  'slider.horizontal.3': CupertinoIcons.slider_horizontal_3,
  'plus': CupertinoIcons.plus,
  'play.fill': CupertinoIcons.play_arrow_solid,
  'arrow.clockwise': CupertinoIcons.refresh,
  'arrow.counterclockwise': CupertinoIcons.arrow_counterclockwise,
  'ellipsis': CupertinoIcons.ellipsis,
  'pencil': CupertinoIcons.pencil,
  'trash': CupertinoIcons.delete,
  'chevron.up': CupertinoIcons.chevron_up,
  'chevron.down': CupertinoIcons.chevron_down,
  'person.crop.circle.badge.checkmark':
      CupertinoIcons.person_crop_circle_badge_checkmark,
  'person.crop.circle.fill.badge.checkmark':
      CupertinoIcons.person_crop_circle_fill_badge_checkmark,
  // status / step icons
  'flag': Icons.flag_outlined,
  'globe': Icons.language_outlined,
  'magnifyingglass': CupertinoIcons.search,
  'checkmark.circle': CupertinoIcons.checkmark_circle,
  'checkmark.circle.fill': CupertinoIcons.checkmark_circle_fill,
  'text.badge.plus': Icons.playlist_add_outlined,
  'forward.end': Icons.skip_next_outlined,
  'info.circle': CupertinoIcons.info_circle,
  'exclamationmark.triangle': CupertinoIcons.exclamationmark_triangle,
  'exclamationmark.triangle.fill':
      CupertinoIcons.exclamationmark_triangle_fill,
  'circle.dashed': Icons.fiber_new_outlined,
  'xmark.circle.fill': CupertinoIcons.xmark_circle_fill,
  // lead card & chips
  'tag': CupertinoIcons.tag,
  'scalemass': Icons.scale_outlined,
  'at': Icons.alternate_email,
  'shippingbox': Icons.inventory_2_outlined,
  'creditcard': Icons.credit_card_outlined,
  'building.2': Icons.business_outlined,
  'person.text.rectangle': Icons.contact_page_outlined,
  'envelope': CupertinoIcons.mail,
  'phone': CupertinoIcons.phone,
  'note.text': Icons.notes_outlined,
  'link': Icons.link,
  'doc.on.clipboard': CupertinoIcons.doc_on_clipboard,
  'sparkles': Icons.auto_awesome_outlined,
  // misc
  'map': Icons.route_outlined,
  'tray': Icons.inbox_outlined,
  // outreach
  'paperplane': Icons.send_outlined,
  'paperplane.fill': Icons.send,
  'square.and.pencil': Icons.edit_note_outlined,
  'arrow.uturn.left': Icons.reply_outlined,
  'chart.bar': Icons.bar_chart_outlined,
};

// ── glassIcon ─────────────────────────────────────────────────────────────────

/// Renders an SF-Symbol-named glyph as a Flutter [Icon].
///
/// This is the cross-platform replacement for the old `glassIcon` / `CNIcon`
/// calls. Size the widget by passing [size].
Widget adaptiveIcon(String symbol, {double size = 18, Color? color}) {
  return Icon(sfSymbolFallback(symbol), size: size, color: color);
}

// ── AdaptiveIconButton ────────────────────────────────────────────────────────

/// A round, icon-only glass button rendered with `flutter_glass_morphism`.
class AdaptiveIconButton extends StatelessWidget {
  const AdaptiveIconButton({
    super.key,
    required this.symbol,
    required this.onPressed,
    this.iconColor,
    this.tint,
    this.size = 40.0,
    this.enabled = true,
  });

  final String symbol;
  final VoidCallback? onPressed;
  final Color? iconColor;
  final Color? tint;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = iconColor ?? tint ?? StanHandelTheme.primary;
    return GlassMorphismButton(
      onPressed: enabled ? onPressed : null,
      style: GlassMorphismButtonStyle(
        height: size,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        borderRadius: BorderRadius.circular(size / 2),
        backgroundColor: tint,
        border: Border.all(
          color: CupertinoColors.white.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Center(
        child: Icon(
          sfSymbolFallback(symbol),
          size: size * 0.5,
          color: effectiveColor,
        ),
      ),
    );
  }
}

// ── AdaptiveTextButton ────────────────────────────────────────────────────────

/// A pill-shaped, labelled glass button rendered with `flutter_glass_morphism`.
class AdaptiveTextButton extends StatelessWidget {
  const AdaptiveTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tint,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final accent = tint ?? StanHandelTheme.primary;
    return GlassMorphismButton(
      onPressed: onPressed,
      style: GlassMorphismButtonStyle(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        borderRadius: BorderRadius.circular(22),
        backgroundColor: accent,
        foregroundColor: CupertinoColors.white,
        border: Border.all(
          color: CupertinoColors.white.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: CupertinoColors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── AdaptiveSwitch ────────────────────────────────────────────────────────────

/// A toggle switch. Rendered as a [CupertinoSwitch].
class AdaptiveSwitch extends StatelessWidget {
  const AdaptiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.color,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? color;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return CupertinoSwitch(
      value: value,
      activeTrackColor: color ?? StanHandelTheme.primary,
      onChanged: enabled ? onChanged : null,
    );
  }
}

// ── AdaptiveSegmentedControl ──────────────────────────────────────────────────

/// A labelled segmented control with optional SF-Symbol-named icons.
///
/// Rendered as a [CupertinoSlidingSegmentedControl].
class AdaptiveSegmentedControl extends StatelessWidget {
  const AdaptiveSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onValueChanged,
    this.sfSymbols,
    this.color,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onValueChanged;

  /// Optional symbols aligned with [labels].
  final List<GlassSymbol>? sfSymbols;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tintColor = color ?? StanHandelTheme.primary;
    return CupertinoSlidingSegmentedControl<int>(
      groupValue: selectedIndex,
      backgroundColor: Colors.white.withValues(alpha: 0.35),
      thumbColor: Colors.white.withValues(alpha: 0.85),
      onValueChanged: (v) {
        if (v != null) onValueChanged(v);
      },
      children: {
        for (int i = 0; i < labels.length; i++)
          i: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (sfSymbols != null && i < sfSymbols!.length) ...[
                  Icon(
                    sfSymbolFallback(sfSymbols![i].name),
                    size: 15,
                    color: tintColor,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tintColor,
                  ),
                ),
              ],
            ),
          ),
      },
    );
  }
}

// ── AdaptiveTabBar ────────────────────────────────────────────────────────────

/// A floating glass tab bar rendered with `flutter_glass_morphism`.
class AdaptiveTabBar extends StatelessWidget {
  const AdaptiveTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.tint,
  });

  final List<GlassTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return GlassMorphismContainer(
      borderRadius: BorderRadius.circular(24),
      tintColor: Colors.white,
      opacity: 0.55,
      blurIntensity: 20,
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.6),
      ),
      shadows: [
        BoxShadow(
          color: StanHandelTheme.contrast.withValues(alpha: 0.12),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (int i = 0; i < items.length; i++)
            _GlassTabItem(
              item: items[i],
              selected: i == currentIndex,
              tint: tint ?? StanHandelTheme.primary,
              onTap: () => onTap(i),
            ),
        ],
      ),
    );
  }
}

class _GlassTabItem extends StatelessWidget {
  const _GlassTabItem({
    required this.item,
    required this.selected,
    required this.tint,
    required this.onTap,
  });

  final GlassTabItem item;
  final bool selected;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? tint : StanHandelTheme.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.icon != null)
              Icon(
                sfSymbolFallback(item.icon!.name),
                size: 22,
                color: color,
              ),
            if (item.label != null) ...[
              const SizedBox(height: 2),
              Text(
                item.label!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── AdaptiveNavigationRail ────────────────────────────────────────────────────

/// A persistent, vertical glass navigation rail used on desktop / wide layouts
/// (macOS, Windows, large windows) instead of the floating [AdaptiveTabBar].
class AdaptiveNavigationRail extends StatelessWidget {
  const AdaptiveNavigationRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.tint,
    this.header,
  });

  final List<GlassTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Color? tint;

  /// Optional title shown at the top of the rail (e.g. the app name).
  final String? header;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
        child: GlassMorphismContainer(
          borderRadius: BorderRadius.circular(28),
          tintColor: Colors.white,
          opacity: 0.55,
          blurIntensity: 20,
          border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
          shadows: [
            BoxShadow(
              color: StanHandelTheme.contrast.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          child: SizedBox(
            width: 96,
            child: Column(
              children: [
                if (header != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      header!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: tint ?? StanHandelTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                for (int i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _RailItem(
                      item: items[i],
                      selected: i == currentIndex,
                      tint: tint ?? StanHandelTheme.primary,
                      onTap: () => onTap(i),
                    ),
                  ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.item,
    required this.selected,
    required this.tint,
    required this.onTap,
  });

  final GlassTabItem item;
  final bool selected;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? tint : StanHandelTheme.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? tint.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.icon != null)
              Icon(
                sfSymbolFallback(item.icon!.name),
                size: 24,
                color: color,
              ),
            if (item.label != null) ...[
              const SizedBox(height: 4),
              Text(
                item.label!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}



