// Spécifications Business Studio — parsing tolérant du JSON IA.
String _str(dynamic v, [String fb = '']) => v?.toString() ?? fb;
double _dbl(dynamic v, [double fb = 0]) => v is num ? v.toDouble() : fb;
int _int(dynamic v, [int fb = 0]) => v is num ? v.round() : fb;
List<String> _strs(dynamic v) =>
    v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [];
List<Map> _maps(dynamic v) => (v is List ? v : const []).whereType<Map>().toList();

// ── Canvas ──
class CanvasItem {
  const CanvasItem(this.text, this.kind);
  final String text, kind; // fact|declared|estimation|hypothesis|missing
  Map<String, dynamic> toMap() => {'text': text, 'kind': kind};
}

class CanvasBlock {
  const CanvasBlock(this.items);
  final List<CanvasItem> items;
  factory CanvasBlock.fromJson(dynamic raw) => CanvasBlock([
        for (final m in _maps(raw is Map ? raw['items'] : null))
          CanvasItem(_str(m['text']), _str(m['kind'], 'hypothesis')),
      ]);
  Map<String, dynamic> toMap() => {'items': [for (final i in items) i.toMap()]};
}

class CanvasIssue {
  const CanvasIssue(this.severity, this.title, this.detail, {this.fix = '', this.origin = 'ia', this.domain = ''});
  final String severity, title, detail, fix, origin, domain;
  factory CanvasIssue.fromJson(Map m) => CanvasIssue(
      _str(m['severity'], 'info'), _str(m['title']), _str(m['detail']),
      fix: _str(m['fix']), origin: _str(m['origin'], 'ia'), domain: _str(m['domain']));
  Map<String, dynamic> toMap() =>
      {'severity': severity, 'title': title, 'detail': detail, 'fix': fix, 'origin': origin, 'domain': domain};
}

class CanvasSpec {
  const CanvasSpec({required this.blocks, this.issues = const [], this.recommendations = const []});
  final Map<String, CanvasBlock> blocks;
  final List<CanvasIssue> issues;
  final List<CanvasIssue> recommendations; // severity = priorité
  static const keys = ['partners', 'activities', 'resources', 'value', 'relations', 'channels', 'segments', 'costs', 'revenues'];
  static const labels = {
    'partners': 'Partenaires clés', 'activities': 'Activités clés', 'resources': 'Ressources clés',
    'value': 'Proposition de valeur', 'relations': 'Relations clients', 'channels': 'Canaux',
    'segments': 'Segments clients', 'costs': 'Structure de coûts', 'revenues': 'Sources de revenus',
  };
  static CanvasSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map || raw['blocks'] is! Map) return null;
    final b = raw['blocks'] as Map;
    return CanvasSpec(
      blocks: {for (final k in keys) k: CanvasBlock.fromJson(b[k])},
      issues: [for (final m in _maps(raw['issues'])) CanvasIssue.fromJson(m)],
      recommendations: [
        for (final m in _maps(raw['recommendations']))
          CanvasIssue(_str(m['priority'], 'medium'), _str(m['title']), _str(m['detail'])),
      ],
    );
  }
  Map<String, dynamic> toMap() => {
        'blocks': {for (final e in blocks.entries) e.key: e.value.toMap()},
        'issues': [for (final i in issues) i.toMap()],
        'recommendations': [
          for (final r in recommendations) {'priority': r.severity, 'title': r.title, 'detail': r.detail},
        ],
      };
}

// ── Business Plan (sections + versions) ──
class BpVersion {
  const BpVersion(this.at, this.body, this.note);
  final DateTime at; final String body, note;
  Map<String, dynamic> toMap() => {'at': at.toIso8601String(), 'body': body, 'note': note};
  factory BpVersion.fromJson(Map m) => BpVersion(
      DateTime.tryParse(_str(m['at'])) ?? DateTime.now(), _str(m['body']), _str(m['note']));
}

class BpSection {
  const BpSection({required this.key, required this.title, this.body = '', this.versions = const [], this.provider = ''});
  final String key, title, body, provider;
  final List<BpVersion> versions;
  bool get isEmpty => body.trim().isEmpty;
  int get words => body.trim().isEmpty ? 0 : body.trim().split(RegExp(r'\s+')).length;
  factory BpSection.fromJson(Map m) => BpSection(
      key: _str(m['key']), title: _str(m['title']), body: _str(m['body']),
      provider: _str(m['provider']),
      versions: [for (final v in _maps(m['versions'])) BpVersion.fromJson(v)]);
  Map<String, dynamic> toMap() => {'key': key, 'title': title, 'body': body, 'provider': provider,
      'versions': [for (final v in versions.take(8)) v.toMap()]};
  BpSection withBody(String b, String note, {String prov = ''}) => BpSection(
      key: key, title: title, body: b, provider: prov.isEmpty ? provider : prov,
      versions: [BpVersion(DateTime.now(), b, note), ...versions].take(8).toList());
}

class BpSpec {
  const BpSpec(this.sections);
  final List<BpSection> sections;
  static const canonical = <(String, String)>[
    ('exec', 'Résumé exécutif'), ('value', 'Proposition de valeur'), ('market', 'Marché'),
    ('strategy', 'Stratégie'), ('team', 'Équipe'), ('finance', 'Finances'),
    ('risks', 'Risques'), ('roadmap', 'Feuille de route'),
  ];
  BpSection section(String key) => sections.firstWhere((s) => s.key == key,
      orElse: () => BpSection(key: key, title: canonical.firstWhere((c) => c.$1 == key, orElse: () => (key, key)).$2));
  static BpSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map || raw['sections'] is! List) return null;
    final parsed = [for (final m in _maps(raw['sections'])) BpSection.fromJson(m)];
    return BpSpec([
      for (final (k, t) in canonical)
        parsed.firstWhere((s) => s.key == k, orElse: () => BpSection(key: k, title: t)),
    ]);
  }
  Map<String, dynamic> toMap() => {'sections': [for (final s in sections) s.toMap()]};
  String toMarkdown() => [for (final s in sections) if (!s.isEmpty) '## ${s.title}\n\n${s.body}'].join('\n\n');
}

// ── Pitch ──
class DeckSlide {
  const DeckSlide({required this.title, this.bullets = const [], this.notes = ''});
  final String title, notes; final List<String> bullets;
  factory DeckSlide.fromJson(Map m) =>
      DeckSlide(title: _str(m['title']), bullets: _strs(m['bullets']), notes: _str(m['notes']));
  Map<String, dynamic> toMap() => {'title': title, 'bullets': bullets, 'notes': notes};
}

class PitchQA {
  const PitchQA(this.q, this.a, this.risk);
  final String q, a, risk;
  factory PitchQA.fromJson(Map m) => PitchQA(_str(m['q']), _str(m['a']), _str(m['risk'], 'medium'));
  Map<String, dynamic> toMap() => {'q': q, 'a': a, 'risk': risk};
}

class PitchSpec {
  const PitchSpec({this.s30 = '', this.s60 = '', this.s180 = '', this.deck = const [], this.qa = const []});
  final String s30, s60, s180;
  final List<DeckSlide> deck; final List<PitchQA> qa;
  String pitch(String d) => switch (d) { 's30' => s30, 's180' => s180, _ => s60 };
  static PitchSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map) return null;
    final p = raw['pitches'] is Map ? raw['pitches'] as Map : const {};
    return PitchSpec(
      s30: _str(p['s30']), s60: _str(p['s60']), s180: _str(p['s180']),
      deck: [for (final m in _maps(raw['deck'])) DeckSlide.fromJson(m)],
      qa: [for (final m in _maps(raw['qa'])) PitchQA.fromJson(m)],
    );
  }
  Map<String, dynamic> toMap() => {'pitches': {'s30': s30, 's60': s60, 's180': s180},
      'deck': [for (final s in deck) s.toMap()], 'qa': [for (final q in qa) q.toMap()]};
}

// ── Readiness ──
class ReadinessSpec {
  const ReadinessSpec({this.axes = const [], this.missingDocs = const [], this.traction = const [],
    this.questions = const [], this.steps = const []});
  final List<Map> axes, missingDocs, traction, questions;
  final List<String> steps;
  static ReadinessSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map || raw['axes'] is! List) return null;
    return ReadinessSpec(
      axes: _maps(raw['axes']), missingDocs: _maps(raw['missing_docs']),
      traction: _maps(raw['traction']), questions: _maps(raw['questions']), steps: _strs(raw['steps']),
    );
  }
  Map<String, dynamic> toMap() => {'axes': axes, 'missing_docs': missingDocs, 'traction': traction,
      'questions': questions, 'steps': steps};
  int get globalScore => axes.isEmpty ? 0 :
      (axes.map((a) => _int(a['score'])).reduce((a, b) => a + b) / axes.length).round();
}

// ── Profil ──
class ProfileSpec {
  const ProfileSpec({this.identity = const {}, this.vision = '', this.mission = '',
    this.products = const [], this.services = const [], this.milestones = const [],
    this.team = const [], this.institutional = '', this.funding = const {}});
  final Map identity, funding;
  final String vision, mission, institutional;
  final List<Map> products, milestones, team;
  final List<String> services;
  static ProfileSpec? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['spec'];
    if (raw is! Map || raw['identity'] is! Map) return null;
    return ProfileSpec(
      identity: raw['identity'] as Map, vision: _str(raw['vision']), mission: _str(raw['mission']),
      products: _maps(raw['products']), services: _strs(raw['services']),
      milestones: _maps(raw['milestones']), team: _maps(raw['team']),
      institutional: _str(raw['institutional']),
      funding: raw['funding'] is Map ? raw['funding'] as Map : const {},
    );
  }
  Map<String, dynamic> toMap() => {'identity': identity, 'vision': vision, 'mission': mission,
      'products': products, 'services': services, 'milestones': milestones, 'team': team,
      'institutional': institutional, 'funding': funding};
  String toMarkdown() {
    final b = StringBuffer('# ${_str(identity['name'], 'Company Profile')}\n${_str(identity['tagline'])}\n');
    b.writeln('\n## Vision\n$vision\n\n## Mission\n$mission');
    if (products.isNotEmpty) { b.writeln('\n## Produits'); for (final p in products) { b.writeln('- **${_str(p['name'])}** (${_str(p['status'])}) : ${_str(p['description'])}'); } }
    if (services.isNotEmpty) { b.writeln('\n## Services'); for (final s in services) { b.writeln('- $s'); } }
    if (milestones.isNotEmpty) { b.writeln('\n## Jalons'); for (final m in milestones) { b.writeln('- ${_str(m['date'])} : ${_str(m['label'])}'); } }
    if (team.isNotEmpty) { b.writeln('\n## Équipe'); for (final t in team) { b.writeln('- **${_str(t['name'])}** — ${_str(t['role'])}'); } }
    b.writeln('\n## Présentation institutionnelle\n$institutional');
    if (funding.isNotEmpty) {
      b.writeln('\n## Dossier de financement\n${_str(funding['summary'])}');
      for (final u in _maps(funding['use_of_funds'])) {
        b.writeln('- ${_str(u['label'])} : ${_str(u['amount'], _str(u['pct']))}');
      }
      b.writeln('\n**Impact :** ${_str(funding['impact'])}\n**Éligibilité :** ${_str(funding['eligibility'])}');
    }
    return b.toString();
  }
}

// ── Audit (persisté dans la ligne bp : result['audit']) ──
class AuditResult {
  const AuditResult(this.at, this.issues);
  final DateTime at; final List<CanvasIssue> issues;
  static AuditResult? tryFrom(Map<String, dynamic>? result) {
    final raw = result?['audit'];
    if (raw is! Map) return null;
    return AuditResult(DateTime.tryParse(_str(raw['at'])) ?? DateTime.now(),
        [for (final m in _maps(raw['issues'])) CanvasIssue.fromJson(m)]);
  }
  Map<String, dynamic> toMap() => {'at': at.toIso8601String(), 'issues': [for (final i in issues) i.toMap()]};
  bool get hasBlocker => issues.any((i) => i.severity == 'blocker');
}
