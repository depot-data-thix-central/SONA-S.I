// Spécification Research & Intelligence — parsing tolérant du JSON IA.
import 'package:intl/intl.dart';

String _str(dynamic v, [String fb = '']) => v?.toString() ?? fb;
double _dbl(dynamic v, [double fb = 0]) => v is num ? v.toDouble() : fb;
List<String> _strs(dynamic v) =>
    v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [];
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
String _fmtD(DateTime? d) => d == null ? '—' : DateFormat('dd/MM/yyyy').format(d);

class RSource {
  const RSource({
    required this.id, required this.url, required this.title,
    this.publisher = '', this.author = '', this.publishedAt, this.accessedAt,
    this.country = '', this.type = 'web', this.reliability = 0.5, this.excerpt = '',
  });
  final String id, url, title, publisher, author, country, type, excerpt;
  final DateTime? publishedAt, accessedAt;
  final double reliability;

  factory RSource.fromJson(Map m) => RSource(
        id: _str(m['id']), url: _str(m['url']), title: _str(m['title'], _str(m['url'])),
        publisher: _str(m['publisher']), author: _str(m['author']),
        publishedAt: _dt(m['published_at']), accessedAt: _dt(m['accessed_at']),
        country: _str(m['country']), type: _str(m['type'], 'web'),
        reliability: _dbl(m['reliability'], 0.5).clamp(0, 1), excerpt: _str(m['excerpt']),
      );

  Map<String, dynamic> toMap() => {
        'id': id, 'url': url, 'title': title, 'publisher': publisher, 'author': author,
        'published_at': publishedAt?.toIso8601String(), 'accessed_at': accessedAt?.toIso8601String(),
        'country': country, 'type': type, 'reliability': reliability, 'excerpt': excerpt,
      };

  String get reference =>
      '${author.isNotEmpty ? '$author — ' : ''}${publisher.isNotEmpty ? publisher : title}'
      '${publishedAt != null ? ' (${_fmtD(publishedAt)})' : ''}. $url'
      ' [consulté le ${_fmtD(accessedAt ?? DateTime.now())}]';
}

class RClaim {
  const RClaim({
    required this.id, required this.text, this.kind = 'fact', this.confidence = 0.5,
    this.evidence = const [], this.status = 'unverified', this.note = '', this.validated = false,
  });
  final String id, text, kind, status, note;
  final double confidence;
  final List<String> evidence;
  final bool validated;

  factory RClaim.fromJson(Map m) => RClaim(
        id: _str(m['id']), text: _str(m['text']), kind: _str(m['kind'], 'fact'),
        confidence: _dbl(m['confidence'], 0.5).clamp(0, 1), evidence: _strs(m['evidence']),
        status: _str(m['status'], 'unverified'), note: _str(m['note']), validated: m['validated'] == true,
      );

  Map<String, dynamic> toMap() => {
        'id': id, 'text': text, 'kind': kind, 'confidence': confidence,
        'evidence': evidence, 'status': status, 'note': note, 'validated': validated,
      };

  RClaim merge(Map v) => RClaim(
        id: id, text: text, kind: kind, evidence: _strs(v['evidence']).isEmpty ? evidence : _strs(v['evidence']),
        status: _str(v['status'], status), confidence: _dbl(v['confidence'], confidence).clamp(0, 1),
        note: _str(v['rationale'], note), validated: validated,
      );
}

class RCompetitor {
  const RCompetitor({required this.name, this.price = '', this.product = '', this.customers = '',
    this.positioning = '', this.shareEst = '', this.strengths = const [], this.weaknesses = const [], this.evidence = const []});
  final String name, price, product, customers, positioning, shareEst;
  final List<String> strengths, weaknesses, evidence;
  factory RCompetitor.fromJson(Map m) => RCompetitor(
        name: _str(m['name']), price: _str(m['price']), product: _str(m['product']),
        customers: _str(m['customers']), positioning: _str(m['positioning']), shareEst: _str(m['share_est']),
        strengths: _strs(m['strengths']), weaknesses: _strs(m['weaknesses']), evidence: _strs(m['evidence']),
      );
  Map<String, dynamic> toMap() => {'name': name, 'price': price, 'product': product, 'customers': customers,
        'positioning': positioning, 'share_est': shareEst, 'strengths': strengths, 'weaknesses': weaknesses, 'evidence': evidence};
}

class RRegulation {
  const RRegulation({required this.title, this.country = '', this.category = 'law', this.summary = '',
    this.effectiveDate = '', this.impact = 'medium', this.evidence = const []});
  final String title, country, category, summary, effectiveDate, impact;
  final List<String> evidence;
  factory RRegulation.fromJson(Map m) => RRegulation(
        title: _str(m['title']), country: _str(m['country']), category: _str(m['category'], 'law'),
        summary: _str(m['summary']), effectiveDate: _str(m['effective_date']),
        impact: _str(m['impact'], 'medium'), evidence: _strs(m['evidence']),
      );
  Map<String, dynamic> toMap() => {'title': title, 'country': country, 'category': category,
        'summary': summary, 'effective_date': effectiveDate, 'impact': impact, 'evidence': evidence};
}

class RTrend {
  const RTrend({required this.label, this.direction = 'flat', this.horizon = '', this.value = '',
    this.unit = '', this.kind = 'forecast', this.evidence = const []});
  final String label, direction, horizon, value, unit, kind;
  final List<String> evidence;
  factory RTrend.fromJson(Map m) => RTrend(
        label: _str(m['label']), direction: _str(m['direction'], 'flat'), horizon: _str(m['horizon']),
        value: _str(m['value']), unit: _str(m['unit']), kind: _str(m['kind'], 'forecast'), evidence: _strs(m['evidence']),
      );
  Map<String, dynamic> toMap() => {'label': label, 'direction': direction, 'horizon': horizon,
        'value': value, 'unit': unit, 'kind': kind, 'evidence': evidence};
}

class ResearchSpec {
  const ResearchSpec({
    this.summary = '', this.sources = const [], this.claims = const [],
    this.gaps = const [], this.nextQueries = const [], this.competitors = const [],
    this.regulatory = const [], this.trends = const [],
    this.decision = '', this.rationale = '', this.risks = const [],
  });
  final String summary, decision, rationale;
  final List<RSource> sources;
  final List<RClaim> claims;
  final List<String> gaps, nextQueries, risks;
  final List<RCompetitor> competitors;
  final List<RRegulation> regulatory;
  final List<RTrend> trends;

  static List<T> _list<T>(dynamic v, T Function(Map) f) =>
      (v is List ? v : const []).whereType<Map>().map(f).toList();

  static ResearchSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map) return null;
    final d = raw['decision'] is Map ? raw['decision'] as Map : const {};
    return ResearchSpec(
      summary: _str(raw['summary']),
      sources: _list(raw['sources'], RSource.fromJson),
      claims: _list(raw['claims'], RClaim.fromJson),
      gaps: _strs(raw['gaps']), nextQueries: _strs(raw['next_queries']),
      competitors: _list(raw['competitors'], RCompetitor.fromJson),
      regulatory: _list(raw['regulatory'], RRegulation.fromJson),
      trends: _list(raw['trends'], RTrend.fromJson),
      decision: _str(d['recommendation']), rationale: _str(d['rationale']), risks: _strs(d['risks']),
    );
  }

  RSource? sourceById(String id) {
    for (final s in sources) { if (s.id == id) return s; }
    return null;
  }

  Map<String, dynamic> toMap() => {
        'summary': summary,
        'sources': [for (final s in sources) s.toMap()],
        'claims': [for (final c in claims) c.toMap()],
        'gaps': gaps, 'next_queries': nextQueries,
        'competitors': [for (final c in competitors) c.toMap()],
        'regulatory': [for (final r in regulatory) r.toMap()],
        'trends': [for (final t in trends) t.toMap()],
        'decision': {'recommendation': decision, 'rationale': rationale, 'risks': risks},
      };

  String toMarkdown() {
    final b = StringBuffer('## Synthèse\n$summary\n');
    if (claims.isNotEmpty) {
      b.writeln('\n## Affirmations & preuves');
      for (final c in claims) {
        b.writeln('- **[${c.kind}]** ${c.text} '
            '(${(c.confidence * 100).round()} % · ${c.status}${c.evidence.isNotEmpty ? ' · ${c.evidence.join(", ")}' : ''})');
      }
    }
    if (competitors.isNotEmpty) {
      b.writeln('\n## Concurrence');
      for (final c in competitors) {
        b.writeln('- **${c.name}** — prix : ${c.price.isEmpty ? "—" : c.price} · ${c.positioning}'
            '${c.shareEst.isNotEmpty ? " · PDM estimée : ${c.shareEst}" : ""}');
        if (c.strengths.isNotEmpty) b.writeln('  - Forces : ${c.strengths.join("; ")}');
        if (c.weaknesses.isNotEmpty) b.writeln('  - Faiblesses : ${c.weaknesses.join("; ")}');
      }
    }
    if (regulatory.isNotEmpty) {
      b.writeln('\n## Réglementaire');
      for (final r in regulatory) {
        b.writeln('- **${r.title}** (${r.category} · impact ${r.impact}${r.effectiveDate.isNotEmpty ? " · effet ${r.effectiveDate}" : ""}) — ${r.summary}');
      }
    }
    if (trends.isNotEmpty) {
      b.writeln('\n## Tendances & prévisions');
      for (final t in trends) {
        b.writeln('- [${t.kind}] ${t.label} : ${t.direction}${t.value.isNotEmpty ? " ${t.value} ${t.unit}" : ""}${t.horizon.isNotEmpty ? " (${t.horizon})" : ""}');
      }
    }
    if (decision.isNotEmpty) b.writeln('\n## Décision recommandée\n$decision\n$rationale');
    if (risks.isNotEmpty) { b.writeln('\n**Risques :**'); for (final r in risks) { b.writeln('- $r'); } }
    if (gaps.isNotEmpty) { b.writeln('\n## Lacunes'); for (final g in gaps) { b.writeln('- $g'); } }
    if (nextQueries.isNotEmpty) { b.writeln('\n## Recherches suggérées'); for (final n in nextQueries) { b.writeln('- $n'); } }
    if (sources.isNotEmpty) {
      b.writeln('\n## Références');
      for (final s in sources) { b.writeln('- **${s.id}** · ${s.reference} (fiabilité ${(s.reliability * 100).round()} %)'); }
    }
    return b.toString();
  }
}

class ResearchReport {
  const ResearchReport({required this.title, this.exec = '', this.methodology = '',
    this.sections = const [], this.conclusions = const [], this.gaps = const [], this.nextQueries = const []});
  final String title, exec, methodology;
  final List<(String, String)> sections;
  final List<String> conclusions, gaps, nextQueries;

  static ResearchReport? tryFrom(dynamic raw) {
    if (raw is! Map) return null;
    return ResearchReport(
      title: _str(raw['title'], 'Rapport de recherche'),
      exec: _str(raw['executive_summary']), methodology: _str(raw['methodology']),
      sections: [
        for (final s in (raw['sections'] is List ? raw['sections'] as List : const []).whereType<Map>())
          (_str(s['title']), _str(s['body'])),
      ],
      conclusions: _strs(raw['conclusions']), gaps: _strs(raw['gaps']), nextQueries: _strs(raw['next_queries']),
    );
  }

  String toMarkdown() {
    final b = StringBuffer('# $title\n\n## Résumé exécutif\n$exec\n\n## Méthodologie\n$methodology\n');
    for (final (t, body) in sections) { b.writeln('\n## $t\n$body'); }
    if (conclusions.isNotEmpty) { b.writeln('\n## Conclusions & décisions'); for (final c in conclusions) { b.writeln('- $c'); } }
    if (gaps.isNotEmpty) { b.writeln('\n## Lacunes'); for (final g in gaps) { b.writeln('- $g'); } }
    if (nextQueries.isNotEmpty) { b.writeln('\n## Prochaines recherches'); for (final n in nextQueries) { b.writeln('- $n'); } }
    return b.toString();
  }
}
