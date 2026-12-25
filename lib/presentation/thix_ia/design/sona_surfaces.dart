import 'dart:ui';
import 'package:flutter/material.dart';
import 'sona_tokens.dart';

class SxGlass extends StatelessWidget {
  const SxGlass({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: ColoredBox(
            color: Sx.white.withValues(alpha: 0.78),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class SxButton extends StatelessWidget {
  const SxButton({super.key, required this.label, required this.icon, required this.onPressed});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: Sx.ink,
          foregroundColor: Sx.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Sx.radius)),
        ),
      );
}

class SxSearchField extends StatelessWidget {
  const SxSearchField({super.key, required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(Sx.radius), borderSide: BorderSide(color: c));
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: Sx.body.copyWith(color: Sx.ink),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Sx.muted),
        filled: true,
        fillColor: Sx.mist,
        enabledBorder: border(Sx.line),
        focusedBorder: border(Sx.blue),
      ),
    );
  }
}
