import 'package:pdf/pdf.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';

// ============================================================
// MEDIA MANAGER
// ============================================================

class TlMedia extends ConsumerStatefulWidget {
  const TlMedia({
    super.key,
    required this.folder,
    this.canAdd = false,
  });

  final String folder;
  final bool canAdd;

  @override
  ConsumerState<TlMedia> createState() => _MediaState();
}

class _MediaState extends ConsumerState<TlMedia> {
  late Future<List<({String name, String url})>> _items;

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = ref.read(tlRepoProvider).media(widget.folder);
  }

  @override
  void didUpdateWidget(covariant TlMedia oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.folder != widget.folder) {
      _load();
    }
  }

  Future<void> _refresh() async {
    final next = ref.read(tlRepoProvider).media(widget.folder);

    setState(() => _items = next);

    await next;
  }

  Future<void> _add(bool video) async {
    if (_busy) return;

    try {
      final picker = ImagePicker();

      final file = video
          ? await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(minutes: 3),
            )
          : await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 80,
              maxWidth: 1600,
            );

      if (file == null || !mounted) return;

      setState(() => _busy = true);

      await ref.read(tlRepoProvider).upload(widget.folder, file);

      if (!mounted) return;

      await _refresh();

      if (!mounted) return;

      _message(
        video ? 'Vidéo ajoutée avec succès.' : 'Photo ajoutée avec succès.',
      );
    } catch (e) {
      if (mounted) {
        _message('Envoi impossible : $e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  bool _isVideo(String name) {
    final ext = name.split('.').last.toLowerCase();
    return ext == 'mp4' || ext == 'mov';
  }

  Future<void> _open(String url) async {
    try {
      final uri = Uri.parse(url);

      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        _message('Impossible d’ouvrir ce média.');
      }
    } catch (_) {
      if (mounted) {
        _message('Lien du média indisponible.');
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<({String name, String url})>>(
      future: _items,
      builder: (context, snap) {
        final loading = snap.connectionState == ConnectionState.waiting;
        final items = snap.data ?? const <({String name, String url})>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (items.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final media in items)
                    _mediaTile(media),
                ],
              ),
            ],

            if (loading && items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: TlUi.iris,
                    ),
                  ),
                ),
              ),

            if (snap.hasError)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 17,
                      color: TlUi.coral,
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'Médias momentanément indisponibles.',
                        style: TextStyle(
                          color: TlUi.coral,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _refresh,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),

            if (items.isEmpty && !loading && !snap.hasError)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Aucun média ajouté pour le moment.',
                  style: TextStyle(
                    color: TlUi.soft,
                    fontSize: 11,
                  ),
                ),
              ),

            if (widget.canAdd) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _mediaButton(
                    label: 'Photo',
                    icon: Icons.add_photo_alternate_outlined,
                    onTap: () => _add(false),
                  ),
                  _mediaButton(
                    label: 'Vidéo',
                    icon: Icons.videocam_outlined,
                    onTap: () => _add(true),
                  ),
                  if (_busy)
                    const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: TlUi.iris,
                      ),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  'Formats acceptés : JPG, PNG, WEBP, MP4 et MOV. '
                  'Maximum 50 Mo par fichier.',
                  style: TextStyle(
                    color: TlUi.soft,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _mediaTile(({String name, String url}) media) {
    final video = _isVideo(media.name);

    return InkWell(
      onTap: () => _open(media.url),
      borderRadius: BorderRadius.circular(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: const Color(0xFFF2F5F9),
            border: Border.all(color: TlUi.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: video
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.play_circle_fill_rounded,
                      size: 30,
                      color: Color(0xFF173B69),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'VIDÉO',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: TlUi.soft,
                      ),
                    ),
                  ],
                )
              : Image.network(
                  media.url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    color: TlUi.soft,
                    size: 25,
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;

                    return const Center(
                      child: SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: TlUi.iris,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _mediaButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return TextButton.icon(
      onPressed: _busy ? null : onTap,
      icon: Icon(icon, size: 17),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF173B69),
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ============================================================
// TEST LAB STATISTICS
// ============================================================

/// Score exploratoire :
/// - Moyenne normalisée des quatre critères.
/// - Part des réponses sans problème signalé.
///
/// Ce score ne représente pas une probabilité de succès commercial.
class TlStats {
  TlStats(this.rows);

  final List<Map<String, dynamic>> rows;

  int get n => rows.length;

  double _number(dynamic value) {
    if (value is num) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  double avg(String key) {
    final values = rows
        .map((row) => row[key])
        .where((value) => value != null)
        .map(_number)
        .where((value) => value >= 1 && value <= 5)
        .toList();

    if (values.isEmpty) return 0;

    return values.reduce((a, b) => a + b) / values.length;
  }

  int get problems {
    return rows.where((row) => row['had_problem'] == true).length;
  }

  int get validProblemAnswers {
    return rows.where((row) => row['had_problem'] is bool).length;
  }

  double get problemRate {
    if (validProblemAnswers == 0) return 0;

    return problems / validProblemAnswers;
  }

  int get validScore {
    final criteria = tlCriteria.keys.map(avg).toList();

    if (criteria.any((value) => value == 0) ||
        validProblemAnswers == 0) {
      return 0;
    }

    final normalized = criteria.fold<double>(
      0,
      (sum, value) => sum + (value - 1) / 4,
    );

    final noProblemRate = 1 - problemRate;

    return ((normalized + noProblemRate) / 5 * 100)
        .round()
        .clamp(0, 100);
  }

  int get score => validScore;

  int get answeredCriteria {
    return tlCriteria.keys
        .where((key) => rows.any((row) {
              final value = row[key];
              return value is num && value >= 1 && value <= 5;
            }))
        .length;
  }

  List<double> get _prices {
    final values = <double>[];

    for (final row in rows) {
      final price = row['price'];

      if (price == null) continue;

      final value = _number(price);

      if (value >= 0) {
        values.add(value);
      }
    }

    values.sort();

    return values;
  }

  double? get medianPrice {
    final values = _prices;

    if (values.isEmpty) return null;

    final middle = values.length ~/ 2;

    if (values.length.isOdd) {
      return values[middle];
    }

    return (values[middle - 1] + values[middle]) / 2;
  }

  List<String> lines() {
    if (n == 0) return ['Aucune réponse enregistrée.'];

    return [
      'Score exploratoire : $score/100',
      'Réponses reçues : $n',
      'Critères renseignés : $answeredCriteria/${tlCriteria.length}',
      for (final entry in tlCriteria.entries)
        '${entry.value} : ${avg(entry.key).toStringAsFixed(1)}/5',
      'Problèmes signalés : $problems/$validProblemAnswers',
      'Taux de problèmes : ${(problemRate * 100).toStringAsFixed(1)} %',
      if (medianPrice != null)
        'Prix médian proposé : ${medianPrice!.toStringAsFixed(2)} USD',
    ];
  }
}

// ============================================================
// PDF REPORT
// ============================================================

Future<void> tlSharePdf(
  TlCampaign c,
  int accepted,
  List<Map<String, dynamic>> rows,
  String? analysis,
) async {
  final regular = await PdfGoogleFonts.notoSansRegular();
  final bold = await PdfGoogleFonts.notoSansBold();

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(
      base: regular,
      bold: bold,
    ),
  );

  final stats = TlStats(rows);

  final responseRate = accepted <= 0
      ? 0
      : (stats.n * 100 / accepted).clamp(0, 100).round();

  List<pw.Widget> section(
    String title,
    Iterable<String> lines,
  ) {
    final content = lines
        .where((line) => line.trim().isNotEmpty)
        .toList();

    if (content.isEmpty) return [];

    return [
      pw.Header(
        level: 1,
        text: title,
      ),
      for (final line in content)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Paragraph(
            text: line,
            style: const pw.TextStyle(
              fontSize: 10,
              lineSpacing: 3,
            ),
          ),
        ),
    ];
  }

  final qualitative = <String>[];

  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];

    qualitative.add(
      'Participant ${i + 1}'
      '${row['variant'] == null ? '' : ' · Version ${row['variant']}'}',
    );

    final liked = row['liked']?.toString() ?? '';
    final improve = row['improve']?.toString() ?? '';

    if (liked.isNotEmpty) {
      qualitative.add('Apprécié : $liked');
    }

    if (improve.isNotEmpty) {
      qualitative.add('À améliorer : $improve');
    }

    qualitative.add('');
  }

  final methodology = [
    tlTypes[c.text('test_type')] ?? '',
    '${c.text('city')}, ${c.text('country')}',
    c.text('instructions'),
    if (c.text('ends_on').isNotEmpty)
      'Date de fin : ${c.text('ends_on')}',
  ];

  final limitations = [
    'Échantillon analysé : ${stats.n} réponse(s).',
    'Participants retenus : $accepted.',
    'Taux de réponse : $responseRate %.',
    'Les résultats décrivent les participants ayant répondu et ne représentent '
        'pas nécessairement l’ensemble du marché.',
    'Le score exploratoire ne constitue pas une probabilité de réussite commerciale.',
    'Une intention d’achat ne garantit pas une vente réelle.',
    'Les prix proposés sont déclaratifs et ne constituent pas une preuve de disposition réelle à payer.',
  ];

  doc.addPage(
    pw.MultiPage(
      maxPages: 100,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        padding: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Text(
          'SONA TEST LAB · RAPPORT DE VALIDATION',
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey700,
          ),
        ),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Text(
          'Page ${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(
            fontSize: 8,
            color: PdfColors.grey600,
          ),
        ),
      ),
      build: (_) => [
        pw.Header(
          level: 0,
          text: 'SONA TEST LAB',
        ),
        pw.Text(
          c.name,
          style: pw.TextStyle(
            fontSize: 17,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 12),

        ...section(
          '1. Présentation du produit',
          [
            'Produit ou service : ${c.text('product')}',
            'Catégorie : ${tlCategories[c.category] ?? c.category}',
            c.text('description'),
          ],
        ),

        ...section(
          '2. Objectif du test',
          [c.text('objective')],
        ),

        ...section(
          '3. Méthodologie',
          methodology,
        ),

        ...section(
          '4. Participation',
          [
            'Places disponibles : ${c.seats}',
            'Participants retenus : $accepted',
            'Réponses reçues : ${stats.n}',
            'Taux de réponse : $responseRate %',
          ],
        ),

        ...section(
          '5. Résultats quantitatifs',
          stats.lines(),
        ),

        if (c.isAb)
          for (final variant in ['A', 'B'])
            ...section(
              '6. Résultats de la version $variant',
              [
                c.text('variant_${variant.toLowerCase()}'),
                ...TlStats(
                  rows.where(
                    (row) => row['variant'] == variant,
                  ).toList(),
                ).lines(),
              ],
            ),

        ...section(
          '7. Retours qualitatifs des participants',
          qualitative,
        ),

        ...section(
          '8. Analyse SONA IA',
          analysis?.split('\n') ?? [
            'Analyse SONA IA non encore générée.',
          ],
        ),

        ...section(
          '9. Limites et précautions d’interprétation',
          limitations,
        ),

        pw.SizedBox(height: 20),

        pw.Divider(),

        pw.Text(
          'SONA TEST LAB · Product Testing & Market Validation',
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey700,
          ),
        ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'testlab-${c.id}.pdf',
  );
}
