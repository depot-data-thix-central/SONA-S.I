// SONA S.I — Rapport d'analyse (White Frosted Glass, responsive, i18n FR/EN).
// Logique d'extraction JSON → Markdown préservée intégralement.
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../models/project_analysis.dart';
import '../providers/project_memory_provider.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

class AnalysisReportPage extends ConsumerStatefulWidget {
  const AnalysisReportPage({super.key, required this.analysis});

  final ProjectAnalysis analysis;

  @override
  ConsumerState<AnalysisReportPage> createState() => _AnalysisReportPageState();
}

class _AnalysisReportPageState extends ConsumerState<AnalysisReportPage> {
  bool isValidating = false;

  Future<void> _validateAndSendToMemory(ProjectAnalysis analysis, String contentToSave) async {
    setState(() => isValidating = true);
    try {
      final text = contentToSave.trim();
      if (text.isEmpty) {
        _toast(_s(context, 'Aucun contenu à envoyer en mémoire', 'No content to save'), SonaGlass.warn);
        return;
      }

      final payload = text.length > 8000 ? '${text.substring(0, 8000)}…' : text;

      await ref.read(projectMemoryProvider.notifier).addFact(
            type: 'validated_analysis',
            content: '【${analysis.type.toUpperCase()}】 ${analysis.title ?? analysis.type}\n$payload',
            sourceName: analysis.title ?? analysis.type,
            confidence: analysis.confidence > 0 ? analysis.confidence : 0.9,
          );

      if (!mounted) return;
      _toast(
        _s(context, 'Analyse validée et envoyée en Mémoire !', 'Analysis validated and saved to Memory!'),
        SonaGlass.success,
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        _toast(_s(context, 'Erreur envoi mémoire : $e', 'Memory error: $e'), SonaGlass.danger);
      }
    } finally {
      if (mounted) setState(() => isValidating = false);
    }
  }

  void _toast(String m, Color c) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: c, behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = _extractContent(widget.analysis);
    final sources = _extractSources(widget.analysis);
    final w = MediaQuery.sizeOf(context).width;
    final maxW = w >= 1024 ? 900.0 : (w >= 600 ? 760.0 : w);
    final isLegal = widget.analysis.type == 'legal' || widget.analysis.type == 'tax';

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep),
          onPressed: () => context.pop(),
        ),
        title: Text(_typeLabel(widget.analysis.type), style: SonaGlass.display(size: 17)),
        actions: [
          IconButton(
            tooltip: _s(context, 'Copier', 'Copy'),
            icon: const Icon(Icons.copy_rounded, size: 20, color: SonaGlass.deep),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: content));
              _toast(_s(context, 'Rapport copié', 'Report copied'), SonaGlass.success);
            },
          ),
        ],
      ),
      body: SonaScene(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                _headerCard(),
                const SizedBox(height: 20),
                SectionTitle(icon: Icons.article_rounded, title: _s(context, 'Rapport', 'Report')),
                const SizedBox(height: 8),
                _reportCard(content),
                if (sources.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  SectionTitle(icon: Icons.link_rounded, title: _s(context, 'Sources', 'Sources')),
                  const SizedBox(height: 8),
                  for (var i = 0; i < sources.length; i++) _sourceTile(i + 1, sources[i]),
                ],
                if (isLegal) ...[
                  const SizedBox(height: 24),
                  _legalWarning(),
                ],
                _validateSection(content),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerCard() {
    return GlassCard(
      radius: SonaGlass.rLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: SonaGlass.deep.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.analytics_rounded, color: SonaGlass.deep, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.analysis.title ?? _typeLabel(widget.analysis.type),
                      style: SonaGlass.display(size: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(widget.analysis.projectCode, style: SonaGlass.body(size: 11)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: SonaGlass.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_s(context, 'Terminé', 'Done'),
                    style: SonaGlass.label(size: 10, c: SonaGlass.success)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _MetaChip(icon: Icons.smart_toy_outlined, label: widget.analysis.aiModelUsed ?? 'IA'),
              if (widget.analysis.completedAt != null)
                _MetaChip(
                  icon: Icons.schedule_rounded,
                  label: _formatDate(widget.analysis.completedAt!),
                ),
              if (widget.analysis.confidence > 0)
                _MetaChip(
                  icon: Icons.verified_rounded,
                  label: '${_s(context, 'Confiance', 'Confidence')} '
                      '${(widget.analysis.confidence * 100).toInt()}%',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reportCard(String content) {
    return GlassCard(
      radius: SonaGlass.rLg,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      child: MarkdownBody(
        data: content.isNotEmpty
            ? content
            : _s(context, 'Aucun contenu disponible.', 'No content available.'),
        selectable: true,
        styleSheet: MarkdownStyleSheet(
          p: SonaGlass.body(size: 14, c: SonaGlass.ink, h: 1.5),
          h1: SonaGlass.display(size: 20, c: SonaGlass.deep),
          h2: SonaGlass.display(size: 17),
          h3: SonaGlass.display(size: 15),
          h4: SonaGlass.display(size: 14, c: SonaGlass.deep),
          listBullet: SonaGlass.body(size: 14, c: SonaGlass.deep),
          listIndent: 20,
          strong: SonaGlass.body(size: 14, c: SonaGlass.ink, w: FontWeight.w700),
          em: SonaGlass.body(size: 14, c: SonaGlass.ink).copyWith(fontStyle: FontStyle.italic),
          blockquote: SonaGlass.body(size: 13, c: SonaGlass.soft),
          blockquoteDecoration: BoxDecoration(
            color: SonaGlass.deep.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: const Border(left: BorderSide(color: SonaGlass.deep, width: 3)),
          ),
          horizontalRuleDecoration: const BoxDecoration(
            border: Border(top: BorderSide(color: SonaGlass.line, width: 1)),
          ),
          tableHead: SonaGlass.label(size: 12.5, c: SonaGlass.deep),
          tableBody: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
          tableHeadAlign: TextAlign.left,
          tableBorder: TableBorder.all(color: SonaGlass.line, width: 0.8),
          tableColumnWidth: const FlexColumnWidth(),
          tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        ),
      ),
    );
  }

  Widget _sourceTile(int index, String url) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        radius: SonaGlass.rMd,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SonaGlass.deep.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('$index', style: SonaGlass.label(size: 10, c: SonaGlass.deep)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                url,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: SonaGlass.body(size: 11.5, c: SonaGlass.blue),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legalWarning() {
    return GlassCard(
      tint: SonaGlass.warn,
      radius: SonaGlass.rMd,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: SonaGlass.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _s(context,
                  'Rapport généré par IA à titre informatif. Ne constitue pas un avis juridique. Faites valider par un professionnel.',
                  'AI-generated informational report. Not legal advice. Validate with a professional.'),
              style: SonaGlass.body(size: 11.5, c: SonaGlass.warn),
            ),
          ),
        ],
      ),
    );
  }

  Widget _validateSection(String content) {
    return Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 20),
      child: Column(
        children: [
          GlassButton(
            expanded: true,
            icon: Icons.verified_rounded,
            label: isValidating
                ? _s(context, 'Envoi…', 'Sending…')
                : _s(context, 'Valider & envoyer en Mémoire', 'Validate & save to Memory'),
            onTap: isValidating ? null : () => _validateAndSendToMemory(widget.analysis, content),
          ),
          const SizedBox(height: 12),
          Text(
            _s(context,
                'Cette analyse rejoindra la mémoire du projet pour les documents officiels.',
                'This analysis joins project memory for official documents.'),
            textAlign: TextAlign.center,
            style: SonaGlass.body(size: 11),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // EXTRACTION — logique métier préservée
  // ═══════════════════════════════════════════════════════════

  String _extractContent(ProjectAnalysis a) {
    final rj = a.resultJson;
    if (rj != null && rj.isNotEmpty) {
      if (rj['content'] is String) {
        final p = _tryParseToMarkdown((rj['content'] as String).trim());
        if (p.isNotEmpty) return p;
      }
      if (rj['content'] is Map) {
        return _jsonToMarkdown(Map<String, dynamic>.from(rj['content'] as Map));
      }
      if (rj.containsKey('business_plan') ||
          rj.containsKey('plan_financier') ||
          rj.containsKey('financial_model') ||
          rj.containsKey('resume_executif')) {
        return _jsonToMarkdown(Map<String, dynamic>.from(rj));
      }
      if (rj['parsed'] is Map) {
        return _jsonToMarkdown(Map<String, dynamic>.from(rj['parsed'] as Map));
      }
      for (final key in ['report', 'text', 'response', 'result', 'answer', 'data']) {
        final v = rj[key];
        if (v is String && v.trim().isNotEmpty) {
          final p = _tryParseToMarkdown(v.trim());
          if (p.isNotEmpty) return p;
        }
        if (v is Map) return _jsonToMarkdown(Map<String, dynamic>.from(v));
      }
      final cleaned = Map<String, dynamic>.from(rj)
        ..remove('model')
        ..remove('ai_model')
        ..remove('ai_model_used')
        ..remove('tokens')
        ..remove('usage')
        ..remove('search')
        ..remove('provider')
        ..remove('generated_at');
      if (cleaned.isNotEmpty) return _jsonToMarkdown(cleaned);
    }

    if (a.summary != null && a.summary!.trim().isNotEmpty) {
      final p = _tryParseToMarkdown(a.summary!.trim());
      return p.isNotEmpty ? p : a.summary!.trim();
    }
    return _s(context, 'Aucun contenu disponible pour ce rapport.', 'No content available for this report.');
  }

  String _tryParseToMarkdown(String s) {
    if (s.isEmpty) return '';
    var text = s.replaceAll(r'\n', '\n').replaceAll(r'\"', '"').replaceAll('\\"', '"').trim();

    if (text.length > 1 &&
        ((text.startsWith('"') && text.endsWith('"')) ||
            (text.startsWith("'") && text.endsWith("'")))) {
      text = text.substring(1, text.length - 1).trim();
    }

    if (text.startsWith('{') || text.startsWith('[')) {
      try {
        final d = jsonDecode(text);
        if (d is Map) return _jsonToMarkdown(Map<String, dynamic>.from(d));
        if (d is List) {
          final b = StringBuffer();
          for (final it in d) {
            if (it is Map) {
              b.write(_jsonToMarkdown(Map<String, dynamic>.from(it)));
            } else if (it != null) {
              b.writeln('- $it');
            }
          }
          return b.toString();
        }
      } catch (_) {}
    }

    final ci = text.indexOf('content:');
    if (ci >= 0) {
      final after = text.substring(ci + 'content:'.length).trim();
      final ex = _extractBalancedObject(after);
      if (ex != null) {
        try {
          final d = jsonDecode(ex);
          if (d is Map) return _jsonToMarkdown(Map<String, dynamic>.from(d));
        } catch (_) {
          final bp = RegExp(
            r'"business_plan"\s*:\s*(\{(?:[^{}]|\{(?:[^{}]|\{[^{}]*\})*\})*\})',
            dotAll: true,
          ).firstMatch(ex);
          if (bp != null) {
            try {
              final d = jsonDecode('{"business_plan": ${bp.group(1)}}');
              if (d is Map) return _jsonToMarkdown(Map<String, dynamic>.from(d));
            } catch (_) {}
          }
        }
      }
    }

    final bm = RegExp(
      r'"business_plan"\s*:\s*(\{(?:[^{}]|\{(?:[^{}]|\{[^{}]*\})*\})*\})',
      dotAll: true,
    ).firstMatch(text);
    if (bm != null) {
      try {
        final d = jsonDecode('{"business_plan": ${bm.group(1)}}');
        if (d is Map) return _jsonToMarkdown(Map<String, dynamic>.from(d));
      } catch (_) {}
    }

    return text;
  }

  String? _extractBalancedObject(String s) {
    final st = s.indexOf('{');
    if (st < 0) return null;
    var depth = 0;
    for (var i = st; i < s.length; i++) {
      if (s[i] == '{') depth++;
      if (s[i] == '}') {
        depth--;
        if (depth == 0) return s.substring(st, i + 1);
      }
    }
    return null;
  }

  String _jsonToMarkdown(Map map, {int level = 0}) {
    final buffer = StringBuffer();
    final hashes = '#' * (level + 2).clamp(2, 6);

    if (map.length == 1) {
      final ok = map.keys.first.toString().toLowerCase();
      final ov = map.values.first;
      if (const {
        'content', 'business_plan', 'plan_financier', 'financial_model',
        'report', 'data', 'result', 'parsed',
      }.contains(ok)) {
        if (ov is Map) return _jsonToMarkdown(Map<String, dynamic>.from(ov), level: level);
        if (ov is String) return _tryParseToMarkdown(ov);
      }
    }

    map.forEach((key, value) {
      final k = key.toString().toLowerCase();
      if (const {
        'model', 'ai_model', 'ai_model_used', 'tokens',
        'usage', 'prompt_version', 'provider', 'generated_at',
      }.contains(k)) {
        return;
      }

      final title = _humanizeKey(key.toString());

      if (value is Map) {
        final m = Map<String, dynamic>.from(value);
        if (_isNumericMap(m) || _isPriceMap(m)) {
          buffer.writeln('$hashes $title\n');
          buffer.writeln(_isPriceMap(m) ? '| Produit / Offre | Prix |' : '| Indicateur | Valeur |');
          buffer.writeln('|:---|---:|');
          m.forEach((mk, mv) {
            buffer.writeln('| ${_humanizeKey(mk.toString())} | **${_formatCell(mv)}** |');
          });
          buffer.writeln();
        } else {
          buffer.writeln('$hashes $title\n');
          buffer.write(_jsonToMarkdown(m, level: level + 1));
          if (level == 0) buffer.writeln('\n---\n');
        }
      } else if (value is List) {
        buffer.writeln('$hashes $title\n');
        if (value.isNotEmpty && value.every((e) => e is Map)) {
          final rows = value.cast<Map>();
          final cols = <String>{};
          for (final r in rows) {
            cols.addAll(r.keys.map((e) => e.toString()));
          }
          final cl = cols
              .where((c) => !const {'id', 'model', 'provider', 'generated_at'}.contains(c.toLowerCase()))
              .toList();

          if (cl.length <= 5 && cl.isNotEmpty && rows.length <= 12) {
            buffer.writeln('| ${cl.map(_humanizeKey).join(' | ')} |');
            buffer.writeln('| ${cl.map((_) => '---').join(' | ')} |');
            for (final r in rows) {
              buffer.writeln('| ${cl.map((c) => _formatCell(r[c])).join(' | ')} |');
            }
            buffer.writeln();
          } else {
            for (final item in rows) {
              final poste = item['poste'] ?? item['role'] ?? item['title'] ??
                  item['segment'] ?? item['nom'] ?? item['name'];
              if (poste != null) {
                buffer.writeln('#### $poste');
                item.forEach((ik, iv) {
                  final iks = ik.toString().toLowerCase();
                  if (const {'poste', 'role', 'title', 'segment', 'nom', 'name'}.contains(iks)) return;
                  if (iv == null || iv.toString().trim().isEmpty) return;
                  buffer.writeln('- **${_humanizeKey(ik.toString())}** : ${_formatCell(iv)}');
                });
                buffer.writeln();
              } else {
                buffer.write(_jsonToMarkdown(Map<String, dynamic>.from(item), level: level + 1));
              }
            }
          }
        } else {
          for (final it in value) {
            if (it == null) continue;
            final t = it.toString().trim();
            if (t.isNotEmpty) buffer.writeln('- $t');
          }
          buffer.writeln();
        }
        if (level == 0) buffer.writeln('\n---\n');
      } else if (value != null && value.toString().trim().isNotEmpty) {
        final t = value.toString().trim();
        if (t.length > 110 || t.contains('\n')) {
          buffer.writeln('$hashes $title\n');
          buffer.writeln(t);
          buffer.writeln();
        } else {
          buffer.writeln('- **$title** : $t');
          buffer.writeln();
        }
      }
    });

    return buffer.toString();
  }

  bool _isNumericMap(Map m) {
    if (m.isEmpty || m.length > 10) return false;
    var n = 0;
    m.forEach((_, v) {
      if (v is num) {
        n++;
      } else if (v is String) {
        if (num.tryParse(v.replaceAll(RegExp(r'[\s\u00a0]'), '').replaceAll(',', '.')) != null) n++;
      }
    });
    return n >= (m.length / 2).ceil() && n >= 2;
  }

  bool _isPriceMap(Map m) {
    if (m.isEmpty) return false;
    final k = m.keys.map((e) => e.toString().toLowerCase()).join(' ');
    return k.contains('prix') || k.contains('price') || k.contains('fcfa') ||
        k.contains('cout') || k.contains('coût');
  }

  String _formatCell(dynamic v) {
    if (v == null) return '—';
    if (v is num) {
      return v == v.roundToDouble() ? _groupThousands(v.toInt()) : v.toString();
    }
    final s = v.toString().trim();
    final n = num.tryParse(s.replaceAll(RegExp(r'[\s\u00a0]'), '').replaceAll(',', '.'));
    if (n != null && n == n.roundToDouble() && n.abs() >= 1000) return _groupThousands(n.toInt());
    return s.replaceAll('|', '/');
  }

  String _groupThousands(int n) {
    final neg = n < 0;
    final s = n.abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
      b.write(s[i]);
    }
    return neg ? '-$b' : b.toString();
  }

  String _humanizeKey(String key) {
    var c = key
        .replaceAll('_', ' ')
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .trim();

    const labels = {
      'business plan': 'Business Plan',
      'resume executif': 'Résumé exécutif',
      'analyse marche': 'Analyse de marché',
      'plan financier': 'Plan financier',
      'financial model': 'Modèle financier',
      'seuil rentabilite': 'Seuil de rentabilité',
      'investissement initial': 'Investissement initial',
      'analyse swot': 'Analyse SWOT',
      'forces': 'Forces',
      'faiblesses': 'Faiblesses',
      'opportunites': 'Opportunités',
      'menaces': 'Menaces',
    };

    final l = c.toLowerCase();
    if (labels.containsKey(l)) return labels[l]!;
    return c.isEmpty ? key : c[0].toUpperCase() + c.substring(1);
  }

  List<String> _extractSources(ProjectAnalysis a) {
    if (a.sources.isNotEmpty) return a.sources;
    final rj = a.resultJson;
    if (rj == null) return [];
    final s = rj['search'];
    if (s is Map && s['results'] is List) {
      return (s['results'] as List)
          .map((e) => e is Map ? (e['url']?.toString() ?? '') : '')
          .where((u) => u.isNotEmpty)
          .toList();
    }
    return [];
  }

  String _formatDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  String _typeLabel(String t) {
    switch (t.toLowerCase()) {
      case 'business_plan':
      case 'business':
        return 'Business Plan';
      case 'market':
      case 'market_study':
        return _s(context, 'Étude de marché', 'Market study');
      case 'competitor':
      case 'competition':
        return _s(context, 'Concurrence', 'Competitors');
      case 'legal':
        return _s(context, 'Réglementaire', 'Regulatory');
      case 'tax':
        return _s(context, 'Fiscal', 'Tax');
      case 'finance':
      case 'financial_model':
        return _s(context, 'Plan financier', 'Financial plan');
      case 'strategy':
        return _s(context, 'Stratégie', 'Strategy');
      default:
        return t;
    }
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: SonaGlass.mist,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: SonaGlass.soft),
          const SizedBox(width: 4),
          Text(label, style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
        ],
      ),
    );
  }
}
