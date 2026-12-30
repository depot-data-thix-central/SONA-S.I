// NYIKA IA — Charte violette (homepage/détail). Réutilisable par toutes les pages.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SonaViolet {
  static const primary = Color(0xFF6C4CF1);
  static const primary2 = Color(0xFF9F7CFF);
  static const lavender = Color(0xFFF1EDFE);
  static const bg = Color(0xFFF8F7FC);
  static const surface = Colors.white;
  static const line = Color(0xFFE9E6F5);
  static const mist = Color(0xFFF4F2FB);
  static const ink = Color(0xFF201A33);
  static const soft = Color(0xFF7E7A93);
  static const success = Color(0xFF22A06B);
  static const warn = Color(0xFFE8930C);
  static const danger = Color(0xFFE5484D);
  static const gold = Color(0xFFC6A66B);
  static const maxW = 720.0;
  static const rSm = 12.0, rMd = 16.0, rLg = 22.0;

  static TextStyle display({double size = 16, Color c = ink, FontWeight w = FontWeight.w800}) =>
      GoogleFonts.poppins(fontSize: size, color: c, fontWeight: w, height: 1.2);
  static TextStyle body({double size = 12.5, Color c = soft, FontWeight w = FontWeight.w500, double h = 1.45}) =>
      GoogleFonts.poppins(fontSize: size, color: c, fontWeight: w, height: h);
  static TextStyle label({double size = 11, Color c = soft, FontWeight w = FontWeight.w700}) =>
      GoogleFonts.poppins(fontSize: size, color: c, fontWeight: w);
  static List<BoxShadow> shadow([double o = 0.07]) =>
      [BoxShadow(color: primary.withValues(alpha: o), blurRadius: 18, offset: const Offset(0, 6))];
}

class VCard extends StatelessWidget {
  const VCard({super.key, required this.child, this.tint, this.padding = const EdgeInsets.all(14), this.onTap, this.radius = SonaViolet.rMd});
  final Widget child; final Color? tint; final EdgeInsets padding; final VoidCallback? onTap; final double radius;
  @override
  Widget build(BuildContext context) => Material(
    color: SonaViolet.surface, borderRadius: BorderRadius.circular(radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(radius), onTap: onTap,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: tint?.withValues(alpha: 0.35) ?? SonaViolet.line),
          color: tint == null ? SonaViolet.surface : Color.alphaBlend(tint!.withValues(alpha: 0.05), SonaViolet.surface),
          boxShadow: SonaViolet.shadow(0.05)),
        child: child)));
}

class VButton extends StatelessWidget {
  const VButton({super.key, required this.label, required this.icon, this.onTap, this.expanded = false, this.primary = true});
  final String label; final IconData icon; final VoidCallback? onTap; final bool expanded, primary;
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent, borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14), onTap: onTap,
          child: Container(
            height: 46, width: expanded ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: primary ? const LinearGradient(colors: [SonaViolet.primary, SonaViolet.primary2]) : null,
              color: primary ? null : SonaViolet.lavender,
              border: primary ? null : Border.all(color: SonaViolet.line)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min, children: [
              Icon(icon, size: 17, color: primary ? Colors.white : SonaViolet.primary),
              const SizedBox(width: 8),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: SonaViolet.label(size: 12.5, c: primary ? Colors.white : SonaViolet.primary, w: FontWeight.w800))),
            ])))));
  }
}

class VChip extends StatelessWidget {
  const VChip({super.key, required this.icon, required this.label, this.onTap, this.onDark = false});
  final IconData icon; final String label; final VoidCallback? onTap; final bool onDark;
  @override
  Widget build(BuildContext context) => Opacity(opacity: onTap == null ? 0.5 : 1,
    child: Material(color: Colors.transparent, child: InkWell(
      borderRadius: BorderRadius.circular(999), onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: onDark ? SonaViolet.primary : SonaViolet.lavender,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: onDark ? SonaViolet.primary : SonaViolet.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: onDark ? Colors.white : SonaViolet.primary),
          const SizedBox(width: 5),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 240),
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaViolet.label(size: 11, c: onDark ? Colors.white : SonaViolet.primary, w: FontWeight.w800))),
        ])))));
}

class VBadge extends StatelessWidget {
  const VBadge(this.label, this.color, {super.key});
  final String label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
    child: Text(label, style: SonaViolet.label(size: 9.5, c: color, w: FontWeight.w800)));
}

class VStat extends StatelessWidget {
  const VStat({super.key, required this.value, required this.label, required this.color});
  final String value, label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(SonaViolet.rSm),
      border: Border.all(color: color.withValues(alpha: 0.22))),
    child: Column(children: [
      FittedBox(child: Text(value, style: SonaViolet.display(size: 16, c: color))),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaViolet.body(size: 9)),
    ]));
}

class VSection extends StatelessWidget {
  const VSection({super.key, required this.icon, required this.title, this.actionLabel, this.onAction});
  final IconData icon; final String title; final String? actionLabel; final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(icon, size: 16, color: SonaViolet.primary),
    const SizedBox(width: 7),
    Expanded(child: Text(title, style: SonaViolet.display(size: 13.5))),
    if (actionLabel != null)
      TextButton(onPressed: onAction, child: Text(actionLabel!, style: SonaViolet.label(size: 11.5, c: SonaViolet.primary))),
  ]);
}

class VEmpty extends StatelessWidget {
  const VEmpty({super.key, required this.icon, required this.title, required this.subtitle, this.actionLabel, this.onAction});
  final IconData icon; final String title, subtitle; final String? actionLabel; final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => VCard(child: Column(children: [
    Container(width: 52, height: 52,
      decoration: const BoxDecoration(color: SonaViolet.lavender, shape: BoxShape.circle),
      child: Icon(icon, size: 24, color: SonaViolet.primary)),
    const SizedBox(height: 10),
    Text(title, style: SonaViolet.display(size: 14)),
    const SizedBox(height: 4),
    Text(subtitle, textAlign: TextAlign.center, style: SonaViolet.body(size: 11.5)),
    if (actionLabel != null && onAction != null) ...[
      const SizedBox(height: 12),
      VButton(label: actionLabel!, icon: Icons.arrow_forward_rounded, onTap: onAction),
    ],
  ]));
}

class VField extends StatelessWidget {
  const VField({super.key, required this.controller, required this.label, this.hint, this.maxLines = 1, this.keyboard, this.onSubmitted});
  final TextEditingController controller; final String label; final String? hint;
  final int maxLines; final TextInputType? keyboard; final ValueChanged<String>? onSubmitted;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller, maxLines: maxLines, keyboardType: keyboard, onSubmitted: onSubmitted,
    style: SonaViolet.body(size: 12.5, c: SonaViolet.ink),
    decoration: InputDecoration(
      labelText: label, hintText: hint,
      labelStyle: SonaViolet.body(size: 11), hintStyle: SonaViolet.body(size: 11),
      filled: true, fillColor: SonaViolet.mist, isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaViolet.rSm), borderSide: const BorderSide(color: SonaViolet.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaViolet.rSm), borderSide: const BorderSide(color: SonaViolet.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaViolet.rSm), borderSide: const BorderSide(color: SonaViolet.primary, width: 1.4)),
    ));
}

class VDropdown extends StatelessWidget {
  const VDropdown({super.key, required this.label, required this.value, required this.items, required this.onChanged, this.labelOf});
  final String label, value; final List<String> items; final ValueChanged<String?> onChanged; final String Function(String)? labelOf;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(color: SonaViolet.surface, borderRadius: BorderRadius.circular(SonaViolet.rSm), border: Border.all(color: SonaViolet.line)),
    child: DropdownButtonHideUnderline(child: DropdownButton<String>(
      isExpanded: true, value: value,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: SonaViolet.soft),
      style: SonaViolet.body(size: 12, c: SonaViolet.ink, w: FontWeight.w600),
      borderRadius: BorderRadius.circular(SonaViolet.rSm),
      selectedItemBuilder: (_) => [for (final v in items)
        Align(alignment: Alignment.centerLeft, child: Text(labelOf?.call(v) ?? v, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: SonaViolet.body(size: 12, c: SonaViolet.ink, w: FontWeight.w600)))],
      items: [for (final v in items) DropdownMenuItem(value: v, child: Text(labelOf?.call(v) ?? v, maxLines: 1, overflow: TextOverflow.ellipsis))],
      onChanged: onChanged)));
}

class VProgress extends StatelessWidget {
  const VProgress({super.key, required this.value, this.height = 6, this.color = SonaViolet.primary});
  final double value; final double height; final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(height),
    child: LinearProgressIndicator(value: value.clamp(0, 1), minHeight: height, color: color, backgroundColor: SonaViolet.line));
}

Widget vPage(List<Widget> children) => ListView(
  physics: const AlwaysScrollableScrollPhysics(),
  padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
  children: [Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: SonaViolet.maxW),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)))],
);
