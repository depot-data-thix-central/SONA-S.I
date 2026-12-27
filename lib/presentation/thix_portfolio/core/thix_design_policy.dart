// Shim de compatibilité : remplace package:thix_id/core/theme/thix_design_policy.dart
// Mappe ThixPolicy.xxx → couleurs SONA (SonaGlass)
import 'package:flutter/material.dart';
import '../../../core/theme/sona_glass.dart';

abstract final class ThixPolicy {
  static const Color primary = SonaGlass.deep;
  static const Color danger  = SonaGlass.danger;
  static const Color success = SonaGlass.success;
  static const Color ink     = SonaGlass.ink;
  static const Color bg      = SonaGlass.bg;
}
