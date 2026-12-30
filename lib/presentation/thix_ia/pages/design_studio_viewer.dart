// Lecteur Design Studio : slides 1080px, dépliant A4, affiche — exports PNG/PDF.
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sona_ai/core/theme/sona_glass.dart';
import '../models/design_spec.dart';
import '../models/project_analysis.dart';

class DesignStudioViewer extends StatefulWidget {
  const DesignStudioViewer({super.key, required this.analysis, required this.spec});
  final ProjectAnalysis analysis;
  final StudioSpec spec;
  @override
  State<DesignStudioViewer> createState() => _DesignStudioViewerState();
}

class _DesignStudioViewerState extends State<DesignStudioViewer> {
  final _ctrl = PageController();
  int _page = 0;
  bool _busy = false;
  late final List<GlobalKey> _keys;
  late final List<Widget> _pages;

  StudioSpec get spec => widget.spec;
  bool get _isTrifold => spec.kind == 'trifold' && spec.panels.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _pages = _buildPages();
    _keys = List.generate(_pages.length, (_) => GlobalKey());
    for (final a in spec.assets) {
      if (a.url.isNotEmpty && !a.url.endsWith('.svg')) {
        precacheImage(NetworkImage(a.url), context).catchError((_) {});
      }
    }
  }

  List<Widget> _buildPages() {
    if (_isTrifold) {
      return [
        _TrifoldFace(spec: spec, outside: true),
        _TrifoldFace(spec: spec, outside: false),
      ];
    }
    if (spec.poster != null && spec.slides.isEmpty) {
      return [_PosterFrame(spec: spec)];
    }
    return [
      for (var i = 0; i < spec.slides.length; i++)
        _SlideFrame(spec: spec, slide: spec.slides[i], index: i, total: spec.slides.length),
    ];
  }

  void _toast(String m, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white)),
      backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<Uint8List?> _capture(int i) async {
    final ro = _keys[i].currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary) return null;
    final img = await ro.toImage(pixelRatio: 3); // 360 → 1080 px
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd?.buffer.asUint8List();
  }

  Future<List<Uint8List>> _captureAll() async {
    final out = <Uint8List>[];
    final start = _page;
    for (var i = 0; i < _pages.length; i++) {
      _ctrl.jumpToPage(i);
      await Future.delayed(const Duration(milliseconds: 180)); // build + paint
      final b = await _capture(i);
      if (b != null) out.add(b);
    }
    _ctrl.jumpToPage(start);
    return out;
  }

  Future<void> _exportPng() async {
    if (_busy) return;
    setState(() => _busy = true);
    _toast('Préparation des PNG 1080px…');
    try {
      final imgs = await _captureAll();
      if (imgs.isEmpty) throw 'Rien à exporter';
      final files = [
        for (var i = 0; i < imgs.length; i++)
          XFile.fromData(imgs[i],
              name: 'design_${(i + 1).toString().padLeft(2, '0')}.png',
              mimeType: 'image/png'),
      ];
      await Share.shareXFiles(files, text: widget.analysis.title ?? 'SONA Design');
      HapticFeedback.mediumImpact();
    } catch (e) {
      _toast('Export PNG impossible : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPdf() async {
    if (_busy) return;
    setState(() => _busy = true);
    _toast('Préparation du PDF…');
    try {
      final doc = pw.Document(title: widget.analysis.title ?? 'Design', author: 'NYIKA IA');
      if (_isTrifold) {
        await _buildTrifoldPdf(doc);
      } else {
        final imgs = await _captureAll();
        final s = spec.logicalSize;
        final fmt = PdfPageFormat(s.width * 1.5, s.height * 1.5);
        for (final b in imgs) {
          doc.addPage(pw.Page(
            pageFormat: fmt,
            build: (_) => pw.FullPage(ignoreMargins: true, child: pw.Image(pw.MemoryImage(b))),
          ));
        }
      }
      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: 'design_${spec.kind}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      _toast('Export PDF impossible : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  PdfColor _pc(Color c) => PdfColor(c.r, c.g, c.b);

  Future<void> _buildTrifoldPdf(pw.Document doc) async {
    pw.Font reg, bold;
    try {
      reg = await PdfGoogleFonts.poppinsRegular();
      bold = await PdfGoogleFonts.poppinsBold();
    } catch (_) {
      reg = pw.Font.helvetica();
      bold = pw.Font.helveticaBold();
    }
    final p = spec.brand.palette;
    const rolesOut = ['flap', 'back', 'cover'];
    const rolesIn = ['inside_left', 'inside_center', 'inside_right'];
    StudioPanel panelFor(String role) => spec.panels.firstWhere(
        (x) => x.role == role,
        orElse: () => spec.panels.isNotEmpty ? spec.panels.first : const StudioPanel('', '', '', []));
    pw.Widget col(StudioPanel pn, bool cover) => pw.Expanded(
          child: pw.Container(
            margin: const pw.EdgeInsets.symmetric(horizontal: 4),
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              gradient: cover ? pw.LinearGradient(colors: [_pc(p.bg1), _pc(p.bg2)]) : null,
              color: cover ? null : PdfColors.white,
              border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
            ),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(pn.role.toUpperCase(),
                  style: pw.TextStyle(font: reg, fontSize: 7, color: cover ? _pc(p.accent) : PdfColors.grey600)),
              pw.SizedBox(height: 6),
              pw.Text(cover ? spec.brand.name : pn.title,
                  style: pw.TextStyle(font: bold, fontSize: 15, color: cover ? _pc(p.ink) : _pc(p.bg1))),
              if (cover) pw.Text(spec.brand.tagline,
                  style: pw.TextStyle(font: reg, fontSize: 9, color: _pc(p.accent))),
              pw.SizedBox(height: 8),
              pw.Text(pn.body, style: pw.TextStyle(font: reg, fontSize: 8.5, lineSpacing: 2)),
              pw.SizedBox(height: 6),
              for (final b in pn.bullets)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 3),
                  child: pw.Text('•  $b', style: pw.TextStyle(font: reg, fontSize: 8.5)),
                ),
              pw.Spacer(),
              pw.Text(spec.ctaUrl, style: pw.TextStyle(font: bold, fontSize: 8, color: cover ? _pc(p.accent) : _pc(p.bg2))),
            ]),
          ),
        );
    for (final (roles, label) in [(rolesOut, 'RECTO (extérieur)'), (rolesIn, 'VERSO (intérieur)')]) {
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        build: (ctx) => pw.Column(children: [
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('NYIKA IA · Dépliant 3 volets · $label',
                style: pw.TextStyle(font: reg, fontSize: 7, color: PdfColors.grey600)),
            pw.Text('A4 paysage · plis à 1/3 et 2/3 · fond perdu 3 mm chez l’imprimeur',
                style: pw.TextStyle(font: reg, fontSize: 7, color: PdfColors.grey600)),
          ]),
          pw.SizedBox(height: 8),
          pw.Expanded(
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
              for (final r in roles) col(panelFor(r), r == 'cover'),
            ]),
          ),
        ]),
      ));
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _pages.length;
    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.white.withValues(alpha: 0.9),
        elevation: 0,
        foregroundColor: SonaGlass.ink,
        title: Text(widget.analysis.title ?? 'Design Studio',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 15)),
        actions: [
          GlassIconButton(icon: Icons.image_rounded, label: 'PNG 1080px', onTap: _exportPng),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GlassIconButton(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onTap: _exportPdf),
          ),
        ],
      ),
      body: SonaScene(
        child: Column(children: [
          Expanded(
            child: PageView.builder(
              controller: _ctrl,
              itemCount: total,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: RepaintBoundary(
                      key: _keys[i],
                      child: SizedBox(
                        width: _isTrifold ? 842 : spec.logicalSize.width,
                        height: _isTrifold ? 595 : spec.logicalSize.height,
                        child: _pages[i],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SafeArea(
              top: false,
              child: Row(children: [
                GlassIconButton(
                  icon: Icons.chevron_left_rounded, label: 'Précédent',
                  onTap: _page > 0 ? () => _ctrl.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut) : null,
                ),
                Expanded(
                  child: Center(
                    child: Text('${(_page + 1).toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}',
                        style: SonaGlass.label(size: 12, c: SonaGlass.deep, w: FontWeight.w800)),
                  ),
                ),
                if (_busy)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue))
                else
                  GlassIconButton(
                    icon: Icons.chevron_right_rounded, label: 'Suivant',
                    onTap: _page < total - 1 ? () => _ctrl.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut) : null,
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

// ── Peinture : orbes concentriques (style NYIKA IA) ────────────────────────
class _Orbs extends CustomPainter {
  _Orbs(this.ink);
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.5, size.height * 0.62);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < 5; i++) {
      paint.color = ink.withValues(alpha: 0.05 + 0.015 * i);
      canvas.drawCircle(c, size.width * (0.34 + 0.18 * i), paint);
    }
  }
  @override
  bool shouldRepaint(_Orbs old) => old.ink != ink;
}

// ── Slide ─────────────────────────────────────────────────────────────────
class _SlideFrame extends StatelessWidget {
  const _SlideFrame({required this.spec, required this.slide, required this.index, required this.total});
  final StudioSpec spec;
  final StudioSlide slide;
  final int index, total;

  TextStyle _t(Color c, double s, FontWeight w) =>
      GoogleFonts.poppins(color: c, fontSize: s, fontWeight: w, height: 1.15);

  @override
  Widget build(BuildContext context) {
    final p = spec.brand.palette;
    final bgUrl = slide.bg ? spec.bgUrl(index) : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.bg1, p.bg2, p.bg1]),
          ),
        ),
        if (bgUrl != null)
          Opacity(
            opacity: 0.4,
            child: Image.network(bgUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
          ),
        CustomPaint(painter: _Orbs(p.ink)),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 26, height: 26,
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(7)),
                child: Center(child: Text(spec.brand.initial, style: _t(p.accent, 13, FontWeight.w900))),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(spec.brand.name.toUpperCase(), style: _t(p.ink, 13, FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(border: Border.all(color: p.accent, width: 1.2), borderRadius: BorderRadius.circular(999)),
                child: Text('${(index + 1).toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}',
                    style: _t(p.ink, 11, FontWeight.w800)),
              ),
            ]),
            Expanded(child: _content(p)),
            Text(spec.ctaUrl, textAlign: TextAlign.center, style: _t(p.accent, 12, FontWeight.w800)),
          ]),
        ),
      ]),
    );
  }

  Widget _pill(String text, Color bg, Color fg) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
          child: Text(text, style: _t(fg, 10, FontWeight.w800).copyWith(letterSpacing: 1.2)),
        ),
      );

  Widget _content(StudioPalette p) {
    final s = slide;
    final title = _t(p.ink, 26, FontWeight.w900);
    final sub = _t(p.ink.withValues(alpha: 0.85), 14, FontWeight.w500).copyWith(height: 1.35);
    switch (s.layout) {
      case 'stats':
        return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.title, style: title, maxLines: 3),
          const SizedBox(height: 18),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final st in s.stats.take(4))
              Container(
                width: 148, padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.ink.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14), border: Border.all(color: p.ink.withValues(alpha: 0.15))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(st.value, style: _t(p.accent, 22, FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text(st.label, style: _t(p.ink.withValues(alpha: 0.8), 10, FontWeight.w500), maxLines: 2),
                ]),
              ),
          ]),
        ]);
      case 'steps':
        return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.title, style: title, maxLines: 3),
          const SizedBox(height: 16),
          for (var i = 0; i < s.bullets.length && i < 6; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 22, height: 22,
                  decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                  child: Center(child: Text('${i + 1}', style: _t(p.bg1, 11, FontWeight.w900))),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(s.bullets[i], style: sub, maxLines: 2)),
              ]),
            ),
        ]);
      case 'quote':
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('« ${s.quote.isNotEmpty ? s.quote : s.title} »',
              textAlign: TextAlign.center, style: _t(p.ink, 22, FontWeight.w800).copyWith(fontStyle: FontStyle.italic, height: 1.3)),
          if (s.author.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(s.author, style: _t(p.accent, 13, FontWeight.w700)),
          ],
        ]);
      case 'palette':
        final sw = [('bg1', p.bg1), ('bg2', p.bg2), ('accent', p.accent), ('ink', p.ink), ('banner', p.banner)];
        return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.title.isNotEmpty ? s.title : 'Design tokens', style: title),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (name, c) in sw)
              SizedBox(width: 96, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(height: 40, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(10), border: Border.all(color: p.ink.withValues(alpha: 0.2)))),
                const SizedBox(height: 4),
                Text(name, style: _t(p.ink, 9, FontWeight.w700)),
                Text('#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                    style: _t(p.ink.withValues(alpha: 0.7), 8, FontWeight.w500)),
              ])),
          ]),
          const SizedBox(height: 16),
          Text(spec.brand.name, style: _t(p.ink, 24, FontWeight.w900)),
          Text('Titre · Corps · Label', style: _t(p.accent, 12, FontWeight.w700)),
        ]);
      case 'cta':
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(s.title, textAlign: TextAlign.center, style: _t(p.ink, 28, FontWeight.w900), maxLines: 3),
          if (s.subtitle.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(s.subtitle, textAlign: TextAlign.center, style: sub, maxLines: 3),
          ],
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _storeBadge(Icons.play_arrow_rounded, 'Google Play'),
            const SizedBox(width: 8),
            _storeBadge(Icons.phone_iphone_rounded, 'App Store'),
          ]),
          const SizedBox(height: 14),
          Text(s.cta.isNotEmpty ? s.cta : spec.ctaUrl, style: _t(p.accent, 14, FontWeight.w800)),
        ]);
      case 'feature':
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(s.title, textAlign: TextAlign.center, style: title, maxLines: 2),
          const SizedBox(height: 16),
          Container(
            width: 140, height: 250,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.black87, width: 3)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 16, height: 16, decoration: BoxDecoration(color: p.bg1, borderRadius: BorderRadius.circular(4)),
                      child: Center(child: Text(spec.brand.initial, style: _t(Colors.white, 8, FontWeight.w900)))),
                  const SizedBox(width: 4),
                  Expanded(child: Text(spec.brand.name, style: _t(p.bg1, 8, FontWeight.w800), maxLines: 1)),
                ]),
                const SizedBox(height: 10),
                for (final w in [0.9, 0.7, 0.8])
                  Container(height: 8, width: 110 * w, margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(color: p.bg2.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4))),
                const Spacer(),
                Container(height: 24, decoration: BoxDecoration(gradient: LinearGradient(colors: [p.bg2, p.accent]), borderRadius: BorderRadius.circular(8))),
                const SizedBox(height: 8),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(border: Border.all(color: p.accent, width: 1.2), borderRadius: BorderRadius.circular(999)),
            child: Text(s.subtitle.isNotEmpty ? s.subtitle : spec.brand.tagline,
                textAlign: TextAlign.center, style: _t(p.ink, 13, FontWeight.w600), maxLines: 2),
          ),
        ]);
      default: // cover
        return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (s.kicker.isNotEmpty) _pill(s.kicker.toUpperCase(), p.accent, p.bg1),
          const SizedBox(height: 14),
          if (spec.logoUrl != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: SizedBox(height: 84, child: SvgPicture.network(spec.logoUrl!, fit: BoxFit.contain))),
          Text(s.title.isNotEmpty ? s.title : spec.brand.name, style: _t(p.ink, 34, FontWeight.w900), maxLines: 4),
          if (s.highlight.isNotEmpty) Text(s.highlight, style: _t(p.accent, 28, FontWeight.w900), maxLines: 2),
          if (s.subtitle.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(s.subtitle, style: sub, maxLines: 3),
          ],
        ]);
    }
  }

  Widget _storeBadge(IconData icon, String store) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white24)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('DISPONIBLE SUR', style: GoogleFonts.poppins(color: Colors.white70, fontSize: 5.5, fontWeight: FontWeight.w600)),
            Text(store, style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ]),
      );
}

// ── Dépliant : une face A4 paysage (3 volets) ─────────────────────────────
class _TrifoldFace extends StatelessWidget {
  const _TrifoldFace({required this.spec, required this.outside});
  final StudioSpec spec;
  final bool outside;
  @override
  Widget build(BuildContext context) {
    final roles = outside ? const ['flap', 'back', 'cover'] : const ['inside_left', 'inside_center', 'inside_right'];
    final p = spec.brand.palette;
    StudioPanel find(String r) => spec.panels.firstWhere((x) => x.role == r,
        orElse: () => spec.panels.isNotEmpty ? spec.panels.first : const StudioPanel('', '', '', []));
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        Text(outside ? 'RECTO · extérieur (flap | dos | couverture)' : 'VERSO · intérieur',
            style: SonaGlass.label(size: 9, c: SonaGlass.soft)),
        const SizedBox(height: 8),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final r in roles)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: r == 'cover' ? LinearGradient(colors: [p.bg1, p.bg2]) : null,
                    color: r == 'cover' ? null : Colors.white,
                    border: Border.all(color: SonaGlass.line),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Builder(builder: (_) {
                    final pn = find(r);
                    final cover = r == 'cover';
                    final ink = cover ? p.ink : p.bg1;
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.toUpperCase(), style: SonaGlass.label(size: 7, c: cover ? p.accent : SonaGlass.soft)),
                      const SizedBox(height: 6),
                      Text(cover ? spec.brand.name : pn.title,
                          style: GoogleFonts.poppins(color: ink, fontSize: 15, fontWeight: FontWeight.w800), maxLines: 3),
                      if (cover) Text(spec.brand.tagline, style: GoogleFonts.poppins(color: p.accent, fontSize: 9), maxLines: 3),
                      const SizedBox(height: 8),
                      Expanded(child: SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(pn.body, style: GoogleFonts.poppins(color: ink.withValues(alpha: 0.85), fontSize: 8.5, height: 1.4)),
                          const SizedBox(height: 6),
                          for (final b in pn.bullets)
                            Padding(padding: const EdgeInsets.only(bottom: 3),
                                child: Text('• $b', style: GoogleFonts.poppins(color: ink, fontSize: 8.5))),
                        ]),
                      )),
                      Text(spec.ctaUrl, style: GoogleFonts.poppins(color: cover ? p.accent : p.bg2, fontSize: 8, fontWeight: FontWeight.w700)),
                    ]);
                  }),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ── Affiche Live (style TikTok) ───────────────────────────────────────────
class _PosterFrame extends StatelessWidget {
  const _PosterFrame({required this.spec});
  final StudioSpec spec;
  @override
  Widget build(BuildContext context) {
    final po = spec.poster!;
    final p = spec.brand.palette;
    TextStyle t(Color c, double s, FontWeight w) => GoogleFonts.poppins(color: c, fontSize: s, fontWeight: w, height: 1.1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.bg1, p.bg2])),
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              child: Column(children: [
                if (po.amount.isNotEmpty) Text(po.amount, style: t(p.accent, 40, FontWeight.w900)),
                Text(po.headline, textAlign: TextAlign.center, style: t(p.ink, 26, FontWeight.w900), maxLines: 2),
                if (po.sub.isNotEmpty) Text(po.sub, textAlign: TextAlign.center, style: t(p.ink, 12, FontWeight.w500), maxLines: 2),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(po.liveLabel, style: t(p.ink, 46, FontWeight.w900)),
                  const SizedBox(width: 8),
                  Container(width: 40, height: 40, decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle),
                      child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 22)),
                ]),
                const SizedBox(height: 10),
                for (final line in po.theme.take(3))
                  Text(line, textAlign: TextAlign.center, style: t(p.accent, 13, FontWeight.w800), maxLines: 2),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                  decoration: BoxDecoration(color: p.banner, borderRadius: BorderRadius.circular(6)),
                  child: Column(children: [
                    Text("A U J O U R D ' H U I", style: t(p.ink, 10, FontWeight.w600)),
                    Text('${po.when} / ${po.where}', style: t(p.ink, 18, FontWeight.w900)),
                  ]),
                ),
              ]),
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), color: p.banner,
                  child: Text('SUR LE COMPTE DE', style: t(Colors.white, 10, FontWeight.w800))),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(po.host, style: t(const Color(0xFF111111), 14, FontWeight.w900), maxLines: 1),
                Text(po.handle, style: t(const Color(0xFF666666), 9, FontWeight.w500), maxLines: 1),
              ])),
            ]),
          ),
        ]),
      ),
    );
  }
}
