import 'package:flutter/material.dart';
import '../design/sona_i18n.dart';
import '../design/sona_tokens.dart';
import '../models/thix_project.dart';

class SxProjectRow extends StatelessWidget {
  const SxProjectRow({super.key, required this.project, required this.onOpen, required this.onSetActive});
  final ThixProject project;
  final VoidCallback onOpen, onSetActive;

  Tr get _status => switch (project.status) {
        'active' => Sl.active,
        'analyzing' => Sl.analyzing,
        'paused' => Sl.paused,
        'archived' => Sl.archived,
        _ => Sl.draft,
      };

  @override
  Widget build(BuildContext context) {
    final progress = project.progress.clamp(0.0, 1.0).toDouble();
    return InkWell(
      onTap: onOpen,
      onLongPress: onSetActive,
      hoverColor: Sx.mist,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Sx.s4, vertical: Sx.s3),
        child: Row(children: [
          SizedBox.square(
            dimension: 40,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(
                  value: progress, strokeWidth: 2, color: Sx.gold, backgroundColor: Sx.line),
              Text('${(progress * 100).round()}', style: Sx.label),
            ]),
          ),
          const SizedBox(width: Sx.s4),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(project.name, style: Sx.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('${_status.of(context)}, ${project.sector}, ${project.country}',
                  style: Sx.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          PopupMenuButton<void>(
            icon: const Icon(Icons.more_horiz_rounded, color: Sx.muted),
            color: Sx.white,
            itemBuilder: (_) => [
              PopupMenuItem(onTap: onSetActive, child: Text(Sl.setActive.of(context))),
            ],
          ),
        ]),
      ),
    );
  }
}
