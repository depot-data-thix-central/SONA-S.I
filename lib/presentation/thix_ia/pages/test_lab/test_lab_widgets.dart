import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';

class TlMedia extends ConsumerStatefulWidget {
  const TlMedia({super.key, required this.folder, this.canAdd = false});
  final String folder;
  final bool canAdd;
  @override
  ConsumerState<TlMedia> createState() => _MediaState();
}

class _MediaState extends ConsumerState<TlMedia> {
  late Future<List<({String name, String url})>> _items = ref.read(tlRepoProvider).media(widget.folder);
  bool _busy = false;

  Future<void> _add(bool video) async {
    final picker = ImagePicker();
    final file = video
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(tlRepoProvider).upload(widget.folder, file);
      if (mounted) {
        final next = ref.read(tlRepoProvider).media(widget.folder);
        setState(() {
          _items = next;
        });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Envoi impossible : $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _items,
        builder: (context, snap) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (snap.hasError) const Text('Médias indisponibles', style: TextStyle(color: TlUi.coral, fontSize: 12)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in snap.data ?? const <({String name, String url})>[])
              InkWell(
                onTap: () => launchUrl(Uri.parse(m.url), mode: LaunchMode.externalApplication),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: m.name.endsWith('.mp4') || m.name.endsWith('.mov')
                      ? Container(width: 72, height: 72, color: TlUi.line, child: const Icon(Icons.play_arrow_rounded, color: TlUi.iris))
                      : Image.network(m.url, width: 72, height: 72, fit: BoxFit.cover),
                ),
              ),
          ]),
          if (widget.canAdd)
            Row(children: [
              TextButton.icon(onPressed: _busy ? null : () => _add(false), icon: const Icon(Icons.add_photo_alternate_outlined, size: 18), label: const Text('Photo')),
              TextButton.icon(onPressed: _busy ? null : () => _add(true), icon: const Icon(Icons.videocam_outlined, size: 18), label: const Text('Vidéo')),
              if (_busy) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
        ]),
      );
}

/// Score exploratoire : moyenne des 4 notes et de la part de tests sans problème.
class TlStats {
  TlStats(this.rows);
  final List<Map<String, dynamic>> rows;
  int get n => rows.length;
  double avg(String k) => n == 0 ? 0 : rows.fold<num>(0, (s, r) => s + (r[k] as num)) / n;
  int get problems => rows.where((r) => r['had_problem'] == true).length;
  int get score => n == 0 ? 0 : ((tlCriteria.keys.fold<double>(0, (s, k) => s + (avg(k) - 1) / 4) + 1 - problems / n) / 5 * 100).round();

  double? get medianPrice {
    final p = [for (final r in rows) if (r['price'] != null) (r['price'] as num).toDouble()]..sort();
    return p.isEmpty ? null : (p[(p.length - 1) ~/ 2] + p[p.length ~/ 2]) / 2;
  }

  List<String> lines() => n == 0
      ? ['Aucune réponse']
      : [
          'Score exploratoire : $score/100',
          'Réponses : $n',
          for (final e in tlCriteria.entries) '${e.value} : ${avg(e.key).toStringAsFixed(1)}/5',
          'Problèmes signalés : $problems',
          if (medianPrice != null) 'Prix médian proposé : ${medianPrice!.toStringAsFixed(2)} USD',
        ];
}

Future<void> tlSharePdf(TlCampaign c, int accepted, List<Map<String, dynamic>> rows, String? analysis) async {
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: await PdfGoogleFonts.notoSansRegular(), bold: await PdfGoogleFonts.notoSansBold()));
  final stats = TlStats(rows);
  List<pw.Widget> section(String title, Iterable<String> lines) => [
        pw.Header(level: 1, text: title),
        for (final l in lines) if (l.trim().isNotEmpty) pw.Paragraph(text: l),
      ];
  doc.addPage(pw.MultiPage(maxPages: 100, build: (_) => [
        pw.Header(level: 0, text: 'SONA TEST LAB · ${c.name}'),
        ...section('Produit', ['${c.text('product')} (${tlCategories[c.category]})', c.text('description')]),
        ...section('Objectif', [c.text('objective')]),
        ...section('Méthodologie', [tlTypes[c.text('test_type')] ?? '', '${c.text('city')}, ${c.text('country')}', c.text('instructions')]),
        ...section('Participation', [
          'Retenus : $accepted sur ${c.seats} places',
          'Taux de réponse : ${accepted == 0 ? 0 : (stats.n * 100 / accepted).round()} %',
          'Profil détaillé des participants : non collecté dans cette version.',
        ]),
        ...section('Résultats quantitatifs', stats.lines()),
        if (c.isAb)
          for (final v in ['A', 'B'])
            ...section('Version $v : ${c.text('variant_${v.toLowerCase()}')}', TlStats(rows.where((r) => r['variant'] == v).toList()).lines()),
        ...section('Résultats qualitatifs', [for (final r in rows) 'Apprécié : ${r['liked']}\nÀ améliorer : ${r['improve']}']),
        ...section('Analyse SONA IA', analysis?.split('\n') ?? ['Non générée.']),
        ...section('Limites', ['Échantillon de ${stats.n} personne(s), non représentatif du marché. Une intention d’achat n’est pas une vente.']),
      ]));
  await Printing.sharePdf(bytes: await doc.save(), filename: 'testlab-${c.id}.pdf');
}
