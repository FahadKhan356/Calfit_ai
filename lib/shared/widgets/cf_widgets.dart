import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/cf_tokens.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  Calfit AI shared UI kit (VOLT design system).
///  Every screen should be composed from these building blocks so the app
///  stays visually consistent. All widgets are brightness-aware.
/// ─────────────────────────────────────────────────────────────────────────

/// Flat card with 1px border. Optional tap with subtle press-scale.
class CFCard extends StatelessWidget {
  const CFCard({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = CF.rCard,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? c.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return CFPressable(onTap: onTap!, child: box);
  }
}

/// Wraps any child with a quick press-down scale + haptic.
class CFPressable extends StatefulWidget {
  const CFPressable({required this.child, required this.onTap, super.key, this.haptic = true});
  final Widget child;
  final VoidCallback onTap;
  final bool haptic;

  @override
  State<CFPressable> createState() => _CFPressableState();
}

class _CFPressableState extends State<CFPressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          if (widget.haptic) HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Small uppercase eyebrow label.
class CFLabel extends StatelessWidget {
  const CFLabel(this.text, {super.key, this.color, this.size = 11});
  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: CFType.label(color: color ?? context.cf.textMuted, size: size),
      );
}

/// Section header: condensed uppercase title + optional trailing action.
class CFSectionHeader extends StatelessWidget {
  const CFSectionHeader(this.title, {super.key, this.action, this.onAction, this.padding});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Padding(
      padding: padding ?? const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(width: 4, height: 18, decoration: BoxDecoration(color: CF.volt, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title.toUpperCase(), style: CFType.display(20, color: c.text)),
          ),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!, style: CFType.title(13, color: c.accentText)),
            ),
        ],
      ),
    );
  }
}

enum CFButtonVariant { primary, dark, outline, ghost }

/// Primary action button. `primary` = volt fill, `dark` = ink fill,
/// `outline` = bordered, `ghost` = text-only.
class CFButton extends StatelessWidget {
  const CFButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.variant = CFButtonVariant.primary,
    this.loading = false,
    this.expanded = true,
    this.height = 56,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final CFButtonVariant variant;
  final bool loading;
  final bool expanded;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    late Color bg;
    late Color fg;
    Color? border;
    switch (variant) {
      case CFButtonVariant.primary:
        bg = CF.volt;
        fg = CF.onVolt;
      case CFButtonVariant.dark:
        bg = c.isDark ? CF.chalk : CF.ink;
        fg = c.isDark ? CF.ink : CF.chalk;
      case CFButtonVariant.outline:
        bg = Colors.transparent;
        fg = c.text;
        border = c.border;
      case CFButtonVariant.ghost:
        bg = Colors.transparent;
        fg = c.accentText;
    }
    final disabled = onPressed == null && !loading;
    if (disabled) {
      bg = variant == CFButtonVariant.ghost ? Colors.transparent : c.surfaceHigh;
      fg = c.textFaint;
    }
    final content = loading
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.label(color: fg, size: 14, weight: FontWeight.w800),
                ),
              ),
            ],
          );
    final btn = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: height,
      width: expanded ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CF.rButton),
        border: border != null ? Border.all(color: border, width: 1.4) : null,
      ),
      child: content,
    );
    if (onPressed == null || loading) return btn;
    return CFPressable(onTap: onPressed!, child: btn);
  }
}

/// Round bordered icon button (44px).
class CFIconButton extends StatelessWidget {
  const CFIconButton({
    required this.icon,
    required this.onTap,
    super.key,
    this.size = 44,
    this.filled = false,
    this.badge = false,
    this.iconColor,
  });
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool filled;
  final bool badge;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: filled ? CF.volt : c.surface,
                shape: BoxShape.circle,
                border: filled ? null : Border.all(color: c.border),
              ),
              child: Icon(icon, size: size * 0.45, color: iconColor ?? (filled ? CF.onVolt : c.text)),
            ),
            if (badge)
              Positioned(
                right: 2,
                top: 2,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: CF.volt,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.bg, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Header for pushed (non-tab) screens: back button + big condensed title.
class CFScreenHeader extends StatelessWidget {
  const CFScreenHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.showBack = true,
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Padding(
      padding: const EdgeInsets.fromLTRB(CF.pagePad, 8, CF.pagePad, 12),
      child: Row(
        children: [
          if (showBack) ...[
            CFIconButton(
              icon: Icons.arrow_back_rounded,
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (subtitle != null) CFLabel(subtitle!, color: c.accentText),
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.display(28, color: c.text),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Circular progress ring with rounded caps. Value 0..1 (clamped).
class CFRing extends StatelessWidget {
  const CFRing({
    required this.value,
    super.key,
    this.size = 120,
    this.stroke = 12,
    this.color = CF.volt,
    this.trackColor,
    this.child,
  });
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Color? trackColor;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.isNaN ? 0 : value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => CustomPaint(
            painter: _RingPainter(v, stroke, color, trackColor ?? context.cf.track),
            child: Center(child: child),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.color, this.track);
  final double v;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, base..color = track);
    if (v > 0) {
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, base..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color || o.track != track;
}

/// Linear progress bar with rounded ends.
class CFBar extends StatelessWidget {
  const CFBar({required this.value, super.key, this.color = CF.volt, this.height = 8, this.trackColor});
  final double value;
  final Color color;
  final double height;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: trackColor ?? context.cf.track,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (_, t, __) => FractionallySizedBox(
            widthFactor: t,
            child: Container(
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selectable pill chip.
class CFChip extends StatelessWidget {
  const CFChip({required this.label, super.key, this.selected = false, this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? CF.volt : c.surface,
        borderRadius: BorderRadius.circular(CF.rPill),
        border: Border.all(color: selected ? CF.volt : c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: selected ? CF.onVolt : c.textMuted),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: CFType.title(13, color: selected ? CF.onVolt : c.text, weight: selected ? FontWeight.w800 : FontWeight.w600),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return CFPressable(onTap: onTap!, child: chip);
  }
}

/// Big number + unit + label block (scoreboard style).
class CFStat extends StatelessWidget {
  const CFStat({
    required this.value,
    required this.label,
    super.key,
    this.unit,
    this.color,
    this.size = 32,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });
  final String value;
  final String label;
  final String? unit;
  final Color? color;
  final double size;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: CFType.number(size, color: color ?? c.text)),
            if (unit != null) ...[
              const SizedBox(width: 3),
              Text(unit!, style: CFType.title(size * 0.38, color: c.textMuted, weight: FontWeight.w600)),
            ],
          ],
        ),
        const SizedBox(height: 4),
        CFLabel(label, size: 10),
      ],
    );
  }
}

/// Coloured square icon badge (for list rows / feature tiles).
class CFIconBadge extends StatelessWidget {
  const CFIconBadge({required this.icon, super.key, this.color = CF.volt, this.size = 44, this.solid = false});
  final IconData icon;
  final Color color;
  final double size;
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: solid ? color : color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(icon, size: size * 0.5, color: solid ? CF.onVolt : color),
      );
}

/// Small tag (e.g. "PRO", "NEW", "AI").
class CFTag extends StatelessWidget {
  const CFTag(this.text, {super.key, this.color = CF.volt, this.textColor = CF.onVolt});
  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(text.toUpperCase(), style: CFType.label(color: textColor, size: 10, weight: FontWeight.w800)),
      );
}

/// Settings / menu list row.
class CFListRow extends StatelessWidget {
  const CFListRow({
    required this.icon,
    required this.title,
    super.key,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.iconColor,
    this.destructive = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? iconColor;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final col = destructive ? CF.error : (iconColor ?? c.text);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 19, color: col),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: CFType.title(15, color: destructive ? CF.error : c.text, weight: FontWeight.w600)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: CFType.body(12, color: c.textMuted)),
                ],
              ],
            ),
          ),
          trailing ?? Icon(Icons.chevron_right_rounded, color: c.textFaint),
        ],
      ),
    );
    if (onTap == null) return row;
    return CFPressable(onTap: onTap!, child: row);
  }
}

/// Calfit AI brand mark: volt rounded square with a bolt + optional wordmark.
/// Use instead of the old Nibblo image logo.
class CFLogo extends StatelessWidget {
  const CFLogo({super.key, this.size = 40, this.showWordmark = true, this.wordmarkColor});
  final double size;
  final bool showWordmark;
  final Color? wordmarkColor;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: CF.volt, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Transform.rotate(
        angle: -0.12,
        child: Icon(Icons.bolt_rounded, size: size * 0.72, color: CF.onVolt),
      ),
    );
    if (!showWordmark) return mark;
    final col = wordmarkColor ?? context.cf.text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.28),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'CALFIT', style: CFType.display(size * 0.72, color: col, weight: FontWeight.w900)),
              TextSpan(text: ' AI', style: CFType.display(size * 0.72, color: context.cf.accentText, weight: FontWeight.w900)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bottom-sheet grabber handle.
class CFSheetHandle extends StatelessWidget {
  const CFSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.only(top: 10, bottom: 14),
          width: 40,
          height: 4,
          decoration: BoxDecoration(color: context.cf.surfaceHigh, borderRadius: BorderRadius.circular(2)),
        ),
      );
}

/// Empty-state block.
class CFEmptyState extends StatelessWidget {
  const CFEmptyState({required this.icon, required this.title, super.key, this.message, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.surfaceAlt, shape: BoxShape.circle, border: Border.all(color: c.border)),
            child: Icon(icon, size: 32, color: c.accentText),
          ),
          const SizedBox(height: 16),
          Text(title.toUpperCase(), textAlign: TextAlign.center, style: CFType.display(22, color: c.text)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: CFType.body(13, color: c.textMuted)),
          ],
          if (action != null) ...[
            const SizedBox(height: 18),
            CFButton(label: action!, onPressed: onAction, expanded: false, height: 48),
          ],
        ],
      ),
    );
  }
}
