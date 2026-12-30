// lib/presentation/thix_ia/pages/sona_home_style.dart
// Charte de l'accueil SONA, avec la même API que sona_glass.
import 'package:flutter/material.dart';

abstract final class SonaGlass {
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const mist = Color(0xFFF4F1FB);
  static const deep = Color(0xFF6C4CF1);
  static const blue = Color(0xFF6C4CF1);
  static const gold = Color(0xFFE8833A);
  static const warn = Color(0xFFE8833A);
  static const success = Color(0xFF0FAF8F);
  static const danger = Color(0xFFFF6B6B);

  static const rSm = 12.0;
  static const rMd = 18.0;
  static const rLg = 22.0;
  static const rXl = 26.0;
  static const pad = 14.0;
  static const maxW = 720.0;

  static TextStyle display(
          {double size = 16, Color c = ink, FontWeight w = FontWeight.w700}) =>
      TextStyle(fontSize: size, color: c, fontWeight: w);

  static TextStyle body(
          {double size = 13,
          Color c = soft,
          FontWeight w = FontWeight.w400,
          double? h}) =>
      TextStyle(fontSize: size, color: c, fontWeight: w, height: h);

  static TextStyle label(
          {double size = 11, Color c = ink, FontWeight w = FontWeight.w600}) =>
      TextStyle(fontSize: size, color: c, fontWeight: w);
}

class SonaScene extends StatelessWidget {
  const SonaScene({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: SonaGlass.bg, child: child);
}

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.tint,
    this.radius = SonaGlass.rMd,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });

  final Widget child;
  final Color? tint;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(
              color: tint?.withValues(alpha: 0.25) ?? SonaGlass.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.primary = true,
    this.expanded = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final color = primary ? Colors.white : SonaGlass.deep;
    final button = FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: primary ? SonaGlass.deep : SonaGlass.mist,
        foregroundColor: color,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.onDark = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final color = onDark ? Colors.white : SonaGlass.deep;
    return Material(
      color: onDark ? SonaGlass.deep : SonaGlass.mist,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Text(label, style: SonaGlass.label(size: 11, c: color)),
            ],
          ),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        onPressed: onTap,
        icon: Icon(icon, size: 19, color: SonaGlass.deep),
        style: IconButton.styleFrom(
          backgroundColor: SonaGlass.deep.withValues(alpha: 0.08),
          side: BorderSide(color: SonaGlass.deep.withValues(alpha: 0.18)),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.icon,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 17, color: SonaGlass.deep),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: SonaGlass.display(size: 15))),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!,
                  style: SonaGlass.label(size: 12, c: SonaGlass.deep)),
            ),
        ],
      );
}

class EmptyGlass extends StatelessWidget {
  const EmptyGlass({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: SonaGlass.mist,
              child: Icon(icon, color: SonaGlass.deep),
            ),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: SonaGlass.display(size: 14)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: SonaGlass.body(size: 12, h: 1.45)),
            if (actionLabel != null) ...[
              const SizedBox(height: 14),
              GlassButton(label: actionLabel!, onTap: onAction),
            ],
          ],
        ),
      );
}

class GlassProgress extends StatelessWidget {
  const GlassProgress({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: 5,
        color: SonaGlass.deep,
        backgroundColor: SonaGlass.line,
        borderRadius: BorderRadius.circular(8),
      );
}
