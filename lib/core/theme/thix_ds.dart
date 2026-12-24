/// ============================================================================
/// THIX — DESIGN SYSTEM INSTITUTIONNEL (tokens partagés)
/// Charte inspirée du Système de Design de l'État (DSFR)
///  • Bleu France #000091 → confiance, navigation, actions
///  • Rouge Marianne #E1000F / #CE0500 → strictement réservé à l'urgence
///  • Grille 8pt, rayons 4/8/12, contrastes WCAG AA
/// ============================================================================
import 'package:flutter/material.dart';

class ThixDS {
  const ThixDS._();

  // ─── Couleurs : neutres ───
  static const Color bg = Color(0xFFF4F5F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF6F7FB);
  static const Color ink = Color(0xFF161616);
  static const Color inkSoft = Color(0xFF3A3A3A);
  static const Color inkMuted = Color(0xFF666666);
  static const Color border = Color(0xFFE3E5EC);
  static const Color borderStrong = Color(0xFFD0D3DC);

  // ─── Couleurs : institution ───
  static const Color primary = Color(0xFF000091); // Bleu France
  static const Color primarySoft = Color(0xFFE3E3FD);

  // ─── Couleurs : urgence (usage exclusif SOS / crise) ───
  static const Color danger = Color(0xFFCE0500);
  static const Color dangerStrong = Color(0xFFE1000F); // Rouge Marianne
  static const Color dangerSoft = Color(0xFFFFE9E9);
  static const Color dangerBorder = Color(0xFFF5B7B5);

  // ─── Couleurs : fonctionnelles ───
  static const Color success = Color(0xFF18753C);
  static const Color successSoft = Color(0xFFE3F5E9);
  static const Color info = Color(0xFF0063CB);
  static const Color infoSoft = Color(0xFFE8EDFF);
  static const Color warning = Color(0xFFB34000);
  static const Color warningSoft = Color(0xFFFFE9E6);
  static const Color violet = Color(0xFFA558A0);
  static const Color violetSoft = Color(0xFFFEE7FC);

  // ─── Espacements : grille 8pt ───
  static const double s4 = 4;
  static const double s6 = 6;
  static const double s8 = 8;
  static const double s10 = 10;
  static const double s14 = 14;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;

  // ─── Rayons : sobres et « carrés » ───
  static const double rXs = 4;
  static const double rSm = 8;
  static const double rMd = 12;
  static const double rLg = 16;
  static const double rFull = 999;

  // ─── Paddings cartes ───
  static const EdgeInsets cardPadding = EdgeInsets.all(s16);
  static const EdgeInsets cardPaddingLarge = EdgeInsets.all(s20);

  // ─── Ombres : douces, professionnelles ───
  static const List<BoxShadow> shadowSm = [
    BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0D101828), blurRadius: 8, offset: Offset(0, 2)),
  ];

  // ─── Typographie : hiérarchie claire ───
  static const TextStyle display = TextStyle(
      fontSize: 26, fontWeight: FontWeight.w800, height: 1.15,
      letterSpacing: -0.5, color: ink);
  static const TextStyle h1 = TextStyle(
      fontSize: 22, fontWeight: FontWeight.w700, height: 1.2,
      letterSpacing: -0.3, color: ink);
  static const TextStyle h2 = TextStyle(
      fontSize: 18, fontWeight: FontWeight.w700, height: 1.25,
      letterSpacing: -0.2, color: ink);
  static const TextStyle title = TextStyle(
      fontSize: 16, fontWeight: FontWeight.w700, height: 1.3, color: ink);
  static const TextStyle body = TextStyle(
      fontSize: 14, fontWeight: FontWeight.w400, height: 1.5, color: ink);
  static const TextStyle bodySmall = TextStyle(
      fontSize: 13, fontWeight: FontWeight.w400, height: 1.45, color: ink);
  static const TextStyle label = TextStyle(
      fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: ink);
  static const TextStyle caption = TextStyle(
      fontSize: 12, fontWeight: FontWeight.w500, height: 1.4, color: ink);
  static const TextStyle micro = TextStyle(
      fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: ink);
}
