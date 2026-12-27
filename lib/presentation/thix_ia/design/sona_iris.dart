import 'package:flutter/material.dart';

export '../pages/chat_page.dart' show SonaDesign;

TextStyle irisTs(double size, {FontWeight w = FontWeight.w600, Color? color}) {
  return TextStyle(fontSize: size, fontWeight: w, color: color);
}

void irisToast(BuildContext context, String message, Color color) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: color),
  );
}
