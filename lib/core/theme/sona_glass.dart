// SONA S.I — Design System « White Frosted Glass ».
// Blanc dominant, verre dépoli, ombres douces, accents bleu profond / doré.
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class SonaGlass {
  // Palette
  static const Color bg = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color deep = Color(0xFF153B65);
  static const Color blue = Color(0xFF477DAF);
  static const Color mist = Color(0xFFEEF2F6);
  static const Color soft = Color(0xFF64748B);
  static const Color gold = Color(0xFFC6A66B);
  static const Color ink = Color(0xFF0E2A47);
  static const Color line = Color(0xFFE6ECF2);
  static const Color success = Color(0xFF10B981);
  static const Color warn = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  // Rayons / espacements
  static const double rSm = 12, rMd = 16, rLg = 22, rXl = 28;
  static const double pad = 16, maxW = 680;

  static List<BoxShadow> shadow([double a = 0.07]) => [
        BoxShadow(color: deep.withValues(alpha: a), blurRadius: 26, offset: const Offset(0, 10)),
        BoxShadow(color: Colors.white.withValues(alpha: 0.65), blurRadius: 1, offset: const Offset(0, -1)),
      ];

  // Typographie
  static TextStyle display({double size = 20, FontWeight w = FontWeight.w800, Color c = ink, double h = 1.15, double ls = -0.4}) =>
      GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: w, color: c, height: h, letterSpacing: ls);
  static TextStyle body({double size = 13, FontWeight w = FontWeight.w500, Color c = soft, double h = 1.4}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: w, color: c, height: h);
  static TextStyle label({double size = 11, FontWeight w = FontWeight.w700, Color c = soft, double ls = 0.2}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: w, color: c, letterSpacing: ls);
}

/// Fond lumineux : blanc + halos très légers bleu / doré.
class SonaScene extends StatelessWidget {
  const SonaScene({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Backdrop()))),
          child,
        ],
      );
}

class _Backdrop extends CustomPainter {
  const _Backdrop();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = SonaGlass.bg);
    void halo(Offset c, double r, Color col, double a) {
      canvas.drawCircle(c, r, Paint()
        ..shader = RadialGradient(colors: [col.withValues(alpha: a), col.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: r)));
    }
    halo(Offset(size.width * 0.85, -40), 220, SonaGlass.blue, 0.10);
    halo(Offset(-60, size.height * 0.25), 200, SonaGlass.gold, 0.07);
    halo(Offset(size.width * 0.3, size.height + 60), 260, SonaGlass.blue, 0.06);
  }
  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Carte en verre dépoli translucide.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.radius = SonaGlass.rLg, this.tint});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? tint;
  @override
  Widget build(BuildContext context) {
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: (tint ?? Colors.white).withValues(alpha: tint == null ? 0.78 : 0.10),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
            boxShadow: SonaGlass.shadow(),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: card),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.icon, required this.title, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 15, color: SonaGlass.deep),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(title, style: SonaGlass.display(size: 15.5, w: FontWeight.w800))),
          if (actionLabel != null && onAction != null)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(children: [
                  Text(actionLabel!, style: SonaGlass.label(c: SonaGlass.blue, w: FontWeight.w800)),
                  const Icon(Icons.arrow_forward_rounded, size: 13, color: SonaGlass.blue),
                ]),
              ),
            ),
        ],
      );
}

class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.value, required this.label, required this.icon, this.tint = SonaGlass.deep});
  final String value, label;
  final IconData icon;
  final Color tint;
  @override
  Widget build(BuildContext context) => GlassCard(
        radius: SonaGlass.rMd,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 17, color: tint),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(
            mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: SonaGlass.display(size: 19, w: FontWeight.w800)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
            ],
          )),
        ]),
      );
}

class ModuleTile extends StatelessWidget {
  const ModuleTile({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap, this.tint = SonaGlass.deep});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  final Color tint;
  @override
  Widget build(BuildContext context) => GlassCard(
        radius: SonaGlass.rMd,
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 18, color: tint),
          ),
          const SizedBox(height: 10),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5, w: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
        ]),
      );
}

class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.label, this.icon, required this.onTap, this.primary = true, this.expanded = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary, expanded;
  @override
  Widget build(BuildContext context) {
    final child = Row(mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (icon != null) ...[Icon(icon, size: 16, color: primary ? Colors.white : SonaGlass.deep), const SizedBox(width: 7)],
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: SonaGlass.label(size: 12.5, w: FontWeight.w800, c: primary ? Colors.white : SonaGlass.deep))),
    ]);
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: primary ? const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]) : null,
        color: primary ? null : Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(SonaGlass.rMd),
        border: Border.all(color: primary ? Colors.transparent : SonaGlass.line),
        boxShadow: primary ? SonaGlass.shadow(0.16) : null,
      ),
      child: child,
    );
    return Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(SonaGlass.rMd), onTap: onTap, child: box));
  }
}

class GlassChip extends StatelessWidget {
  const GlassChip({super.key, required this.icon, required this.label, required this.onTap, this.onDark = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool onDark;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: onDark ? Colors.white.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: onDark ? Colors.white.withValues(alpha: 0.3) : SonaGlass.line),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 13, color: onDark ? Colors.white : SonaGlass.deep),
              const SizedBox(width: 6),
              Text(label, style: SonaGlass.label(size: 11, w: FontWeight.w800, c: onDark ? Colors.white : SonaGlass.deep)),
            ]),
          ),
        ),
      );
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.onTap, this.label});
  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: onTap,
            child: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(11), border: Border.all(color: SonaGlass.line)),
              child: Icon(icon, size: 18, color: SonaGlass.deep),
            ),
          ),
        ),
      );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.photo, this.size = 46});
  final String name;
  final String? photo;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size, padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(size * 0.32)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.32 - 2),
          child: Container(
            color: Colors.white,
            child: (photo != null && photo!.isNotEmpty)
                ? Image.network(photo!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initial())
                : _initial(),
          ),
        ),
      );
  Widget _initial() => Center(child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?', style: SonaGlass.display(size: size * 0.4, w: FontWeight.w800, c: SonaGlass.deep)));
}

class GlassProgress extends StatelessWidget {
  const GlassProgress({super.key, required this.value, this.height = 6});
  final double value;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0), minHeight: height,
          backgroundColor: SonaGlass.mist,
          valueColor: const AlwaysStoppedAnimation(SonaGlass.blue),
        ),
      );
}

class EmptyGlass extends StatelessWidget {
  const EmptyGlass({super.key, required this.icon, required this.title, this.subtitle, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? subtitle, actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(14)), child: Icon(icon, size: 22, color: SonaGlass.soft)),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: SonaGlass.display(size: 14, w: FontWeight.w800)),
          if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!, textAlign: TextAlign.center, style: SonaGlass.body(size: 11.5))],
          if (actionLabel != null && onAction != null) ...[const SizedBox(height: 12), GlassButton(label: actionLabel!, icon: Icons.add_rounded, onTap: onAction)],
        ]),
      );
}
