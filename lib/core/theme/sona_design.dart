import 'dart:ui';
import 'package:flutter/material.dart';

class SD {
  static const ink = Color(0xFF0A1B3D);
  static const blue = Color(0xFF1E46B4);
  static const gold = Color(0xFFB58A2A);
  static const grey = Color(0xFF667089);
  static const line = Color(0xFFE6E9F0);
  static const mist = Color(0xFFF6F7FA);
  static const green = Color(0xFF18794E);
  static const red = Color(0xFFB42318);

  static TextStyle title(double s, {Color c = ink}) => TextStyle(
      fontSize: s, color: c, fontWeight: FontWeight.w800, height: 1.12, letterSpacing: -s * 0.03);
  static TextStyle text(double s, {Color c = grey, FontWeight w = FontWeight.w500}) =>
      TextStyle(fontSize: s, color: c, fontWeight: w, height: 1.4);
}

class Frost extends StatelessWidget {
  const Frost({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: ColoredBox(color: Colors.white.withValues(alpha: 0.82), child: child),
        ),
      );
}

/// Ligne d'action : remplace les anciennes cartes.
class SdRow extends StatelessWidget {
  const SdRow({super.key, required this.title, required this.onTap, this.subtitle, this.leading, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? leading, trailing;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: SD.line))),
          child: Row(children: [
            if (leading != null) ...[SizedBox(width: 34, child: leading), const SizedBox(width: 10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SD.text(15, c: SD.ink, w: FontWeight.w700)),
                if (subtitle != null) Text(subtitle!, style: SD.text(12)),
              ]),
            ),
            trailing ?? const Icon(Icons.chevron_right_rounded, color: SD.grey, size: 20),
          ]),
        ),
      );
}
