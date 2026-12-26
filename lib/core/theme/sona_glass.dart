import 'package:flutter/material.dart';

abstract final class SonaGlass {
  static const bg = Color(0xFFFFFFFF), deep = Color(0xFF07152F), blue = Color(0xFF1F4FB8);
  static const ink = Color(0xFF0B1730), soft = Color(0xFF5D6B85), line = Color(0xFFE7EBF3);
  static const mist = Color(0xFFF6F8FD), gold = Color(0xFFA67C1E), warn = Color(0xFFA85B08);
  static const success = Color(0xFF137A53), danger = Color(0xFFB3362B);
  static const double rSm = 10, rMd = 14, rLg = 18, rXl = 22, maxW = 960, pad = 16;

  static List<BoxShadow> shadow(double a) => [
        BoxShadow(color: deep.withValues(alpha: a * 0.6), blurRadius: 18, offset: const Offset(0, 6)),
      ];
  static TextStyle display({double size = 18, Color c = ink}) =>
      TextStyle(fontSize: size, height: 1.2, color: c, fontWeight: FontWeight.w700, letterSpacing: -0.4);
  static TextStyle body({double size = 13, Color c = soft, double h = 1.4, FontWeight w = FontWeight.w400}) =>
      TextStyle(fontSize: size, height: h, color: c, fontWeight: w);
  static TextStyle label({double size = 11, Color c = deep, FontWeight w = FontWeight.w600, double ls = 0}) =>
      TextStyle(fontSize: size, color: c, fontWeight: w, letterSpacing: ls);
}

class SonaScene extends StatelessWidget {
  const SonaScene({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ColoredBox(color: SonaGlass.bg, child: child);
}

class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.radius = SonaGlass.rMd,
      this.padding = const EdgeInsets.all(14), this.onTap, this.tint});
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? tint;
  @override
  Widget build(BuildContext context) => Material(
        color: tint == null ? SonaGlass.bg : Color.alphaBlend(tint!.withValues(alpha: 0.035), SonaGlass.bg),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(color: tint?.withValues(alpha: 0.28) ?? SonaGlass.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.label, required this.onTap,
      this.icon, this.primary = true, this.expanded = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool primary, expanded;
  @override
  Widget build(BuildContext context) {
    final button = FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: primary ? SonaGlass.deep : SonaGlass.mist,
        foregroundColor: primary ? Colors.white : SonaGlass.deep,
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rMd)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 7)],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.onTap, this.label});
  final IconData icon;
  final VoidCallback? onTap;
  final String? label;
  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: label, onPressed: onTap, icon: Icon(icon, size: 20, color: SonaGlass.deep));
}

class GlassChip extends StatelessWidget {
  const GlassChip({super.key, required this.icon, required this.label, this.onTap, this.onDark = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool onDark;
  @override
  Widget build(BuildContext context) {
    final color = onDark ? Colors.white : SonaGlass.deep;
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, size: 15, color: color),
      label: Text(label, style: SonaGlass.label(c: color)),
      backgroundColor: onDark ? SonaGlass.blue : SonaGlass.mist,
      side: const BorderSide(color: SonaGlass.line),
    );
  }
}

class GlassProgress extends StatelessWidget {
  const GlassProgress({super.key, required this.value, this.height = 4});
  final double value, height;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
      value: value.clamp(0.0, 1.0).toDouble(), minHeight: height, color: SonaGlass.gold,
      backgroundColor: SonaGlass.line, borderRadius: BorderRadius.circular(height));
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.icon, required this.title, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 17, color: SonaGlass.gold),
        const SizedBox(width: 8),
        Expanded(child: Text(title, style: SonaGlass.display(size: 15))),
        if (actionLabel != null) TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ]);
}

class EmptyGlass extends StatelessWidget {
  const EmptyGlass({super.key, required this.icon, required this.title,
      this.subtitle, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? subtitle, actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 30, color: SonaGlass.gold),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: SonaGlass.display(size: 15)),
          if (subtitle != null) Text(subtitle!, textAlign: TextAlign.center, style: SonaGlass.body()),
          if (actionLabel != null) ...[
            const SizedBox(height: 14),
            GlassButton(label: actionLabel!, onTap: onAction),
          ],
        ]),
      );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.photo});
  final String name;
  final String? photo;
  @override
  Widget build(BuildContext context) {
    final url = photo != null && photo!.startsWith('https://') ? photo : null;
    return CircleAvatar(
      radius: 23,
      backgroundColor: SonaGlass.mist,
      foregroundImage: url == null ? null : NetworkImage(url),
      child: Text(name.isEmpty ? 'S' : name.characters.first.toUpperCase(),
          style: SonaGlass.display(size: 17)),
    );
  }
}

class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.value, required this.label, required this.icon, required this.tint});
  final String value, label;
  final IconData icon;
  final Color tint;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: SonaGlass.line))),
        child: Row(children: [
          Icon(icon, size: 19, color: tint),
          const SizedBox(width: 10),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: SonaGlass.display(size: 19)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 11)),
          ])),
        ]),
      );
}

class ModuleTile extends StatelessWidget {
  const ModuleTile({super.key, required this.icon, required this.title,
      required this.subtitle, required this.tint, this.onTap});
  final IconData icon;
  final String title, subtitle;
  final Color tint;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 21, color: tint),
          const SizedBox(height: 8),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5)),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 11)),
        ]),
      );
}
