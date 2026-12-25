import 'package:flutter/material.dart';
import 'sona_surfaces.dart';
import 'sona_tokens.dart';

class SxMessage extends StatelessWidget {
  const SxMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });
  final IconData icon;
  final String title, text, actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Sx.s5),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 32, color: Sx.gold),
            const SizedBox(height: Sx.s3),
            Text(title, style: Sx.heading, textAlign: TextAlign.center),
            const SizedBox(height: Sx.s2),
            Text(text, style: Sx.body, textAlign: TextAlign.center),
            const SizedBox(height: Sx.s4),
            SxButton(label: actionLabel, icon: Icons.arrow_forward_rounded, onPressed: onAction),
          ]),
        ),
      );
}

class SxSkeleton extends StatelessWidget {
  const SxSkeleton({super.key, this.rows = 7});
  final int rows;

  @override
  Widget build(BuildContext context) => ListView.builder(
        padding: const EdgeInsets.all(Sx.s4),
        itemCount: rows,
        itemBuilder: (_, __) => Container(
          height: 56,
          margin: const EdgeInsets.only(bottom: Sx.s3),
          decoration: BoxDecoration(
              color: Sx.mist, borderRadius: BorderRadius.circular(Sx.radius)),
        ),
      );
}
