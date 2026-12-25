import 'package:flutter/material.dart';

abstract final class Sx {
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF07152F);
  static const blue = Color(0xFF12336B);
  static const muted = Color(0xFF5D6B85);
  static const line = Color(0xFFE7EBF3);
  static const mist = Color(0xFFF6F8FD);
  static const gold = Color(0xFFB58B2A);
  static const success = Color(0xFF137A53);
  static const danger = Color(0xFFB3362B);

  static const s1 = 4.0, s2 = 8.0, s3 = 12.0, s4 = 16.0, s5 = 24.0, s6 = 36.0;
  static const radius = 14.0;
  static const tablet = 720.0, desktop = 1100.0, contentMax = 960.0;

  static const title = TextStyle(
      fontSize: 28, height: 1.15, fontWeight: FontWeight.w700,
      letterSpacing: -0.8, color: ink);
  static const heading = TextStyle(
      fontSize: 16, height: 1.3, fontWeight: FontWeight.w600,
      letterSpacing: -0.2, color: ink);
  static const body = TextStyle(fontSize: 14, height: 1.45, color: muted);
  static const label = TextStyle(
      fontSize: 12, height: 1.2, fontWeight: FontWeight.w600, color: blue);
}
