// Spécifications Regulatory Intelligence — parsing tolérant.
String _s(dynamic v, [String fb = '']) => v?.toString() ?? fb;
double _d(dynamic v, [double fb = 0]) => v is num ? v.toDouble() : fb;
List<String> _ls(dynamic v) => v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [];
List<Map> _ms(dynamic v) => (v is List ? v : const []).whereType<Map>().toList();
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

class RegSource {
  const RegSource({required this.id, required this.url, required this.title, this.publisher = '',
    this.jurisdiction = '', this.publishedAt, this.accessedAt, this.effectiveDate,
    this.type = 'web', this.official = false, this.reliability = 0.5, this.excerpt = ''});
  final String id, url, title, publisher, jurisdiction, type, excerpt;
  final DateTime? publishedAt, accessedAt, effectiveDate;
  final bool official; final double reliability;
  factory RegSource.fromJson(Map m) => RegSource(
    id: _s(m['id']), url: _s(m['url']), title: _s(m['title'], _s(m['url'])),
    publisher: _s(m['publisher']), jurisdiction: _s(m['jurisdiction']),
    publishedAt: _dt(m['published_at']), accessedAt: _dt(m['accessed_at']), effectiveDate: _dt(m['effective_date']),
    type: _s(m['type'], 'web'), official: m['official'] == true,
    reliability: _d(m['reliability'], 0.5).clamp(0, 1), excerpt: _s(m['excerpt']));
}

class Obligation {
  const Obligation({required this.id, required this.title, this.category = 'other', this.authority = '',
    this.description = '', this.documents = const [], this.deadlineText = '', this.frequency = 'unknown',
    this.severity = 'medium', this.kind = 'hypothesis', this.evidence = const [],
    this.actionTitle = '', this.actionSteps = const []});
  final String id, title, category, authority, description, deadlineText, frequency, severity, kind, actionTitle;
  final List<String> documents, evidence, actionSteps;
  factory Obligation.fromJson(Map m) {
    final a = m['action'] is Map ? m['action'] as Map : const {};
    return Obligation(id: _s(m['id']), title: _s(m['title']), category: _s(m['category'], 'other'),
      authority: _s(m['authority']), description: _s(m['description']), documents: _ls(m['documents']),
      deadlineText: _s(m['deadline_text']), frequency: _s(m['frequency'], 'unknown'),
      severity: _s(m['severity'], 'medium'), kind: _s(m['kind'], 'hypothesis'), evidence: _ls(m['evidence']),
      actionTitle: _s(a['title']), actionSteps: _ls(a['steps']));
  }
}

class RegDoc {
  const RegDoc(this.label, this.done);
  final String label; final bool done;
  Map<String, dynamic> toMap() => {'label': label, 'done': done};
  factory RegDoc.fromMap(Map m) => RegDoc(_s(m['label']), m['done'] == true);
}

class RegTask {
  const RegTask({required this.id, required this.title, this.authority = '', this.documents = const [],
    this.status = 'todo', this.due, this.priority = 'medium', this.obligation = '', this.notes = ''});
  final String id, title, authority, status, priority, obligation, notes;
  final List<RegDoc> documents; final DateTime? due;
  bool get isOverdue => due != null && status != 'done' && status != 'cancelled' &&
      due!.isBefore(DateTime.now().subtract(const Duration(days: 1)));
  factory RegTask.fromMap(Map m) => RegTask(id: _s(m['id']), title: _s(m['title']), authority: _s(m['authority']),
    documents: [for (final d in _ms(m['documents'])) RegDoc.fromMap(d)],
    status: _s(m['status'], 'todo'), due: _dt(m['due']), priority: _s(m['priority'], 'medium'),
    obligation: _s(m['obligation']), notes: _s(m['notes']));
  Map<String, dynamic> toMap() => {'id': id, 'title': title, 'authority': authority,
    'documents': [for (final d in documents) d.toMap()], 'status': status,
    'due': due?.toIso8601String(), 'priority': priority, 'obligation': obligation, 'notes': notes};
  RegTask copy({String? status, DateTime? due, bool clearDue = false, List<RegDoc>? documents, String? title, String? notes}) =>
    RegTask(id: id, title: title ?? this.title, authority: authority, documents: documents ?? this.documents,
      status: status ?? this.status, due: clearDue ? null : (due ?? this.due),
      priority: priority, obligation: obligation, notes: notes ?? this.notes);
}

class RegRecord {
  const RegRecord({required this.id, required this.name, this.type = 'license', this.issuer = '',
    this.number = '', this.issuedAt, this.expiresAt, this.filePath = '', this.notes = ''});
  final String id, name, type, issuer, number, filePath, notes;
  final DateTime? issuedAt, expiresAt;
  int? get daysLeft => expiresAt?.difference(DateTime.now()).inDays;
  factory RegRecord.fromMap(Map m) => RegRecord(id: _s(m['id']), name: _s(m['name']), type: _s(m['type'], 'license'),
    issuer: _s(m['issuer']), number: _s(m['number']), issuedAt: _dt(m['issued_at']),
    expiresAt: _dt(m['expires_at']), filePath: _s(m['file_path']), notes: _s(m['notes']));
  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'type': type, 'issuer': issuer, 'number': number,
    'issued_at': issuedAt?.toIso8601String(), 'expires_at': expiresAt?.toIso8601String(),
    'file_path': filePath, 'notes': notes};
}

class RegRisk {
  const RegRisk({required this.title, this.severity = 'medium', this.likelihood = 'medium',
    this.impact = '', this.detail = '', this.mitigation = '', this.evidence = const []});
  final String title, severity, likelihood, impact, detail, mitigation;
  final List<String> evidence;
  factory RegRisk.fromJson(Map m) => RegRisk(title: _s(m['title']), severity: _s(m['severity'], 'medium'),
    likelihood: _s(m['likelihood'], 'medium'), impact: _s(m['impact']), detail: _s(m['detail']),
    mitigation: _s(m['mitigation']), evidence: _ls(m['evidence']));
}

class RiskSpec {
  const RiskSpec({required this.at, this.score = 0, this.risks = const [],
    this.missing = const [], this.uncertainties = const [], this.priorities = const []});
  final DateTime at; final int score;
  final List<RegRisk> risks; final List<String> missing, uncertainties, priorities;
  static RiskSpec? tryFrom(dynamic raw) {
    if (raw is! Map) return null;
    return RiskSpec(at: _dt(raw['at']) ?? DateTime.now(), score: _d(raw['score']).round().clamp(0, 100),
      risks: [for (final m in _ms(raw['risks'])) RegRisk.fromJson(m)],
      missing: _ls(raw['missing']), uncertainties: _ls(raw['uncertainties']), priorities: _ls(raw['priorities']));
  }
}

class RegChange {
  const RegChange({required this.title, this.type = 'uncertain', this.summary = '', this.url = '',
    this.effectiveDate, this.impact = 'medium', this.sourceIds = const []});
  final String title, type, summary, url, impact;
  final DateTime? effectiveDate; final List<String> sourceIds;
  factory RegChange.fromJson(Map m) => RegChange(title: _s(m['title']), type: _s(m['type'], 'uncertain'),
    summary: _s(m['summary']), url: _s(m['url']), effectiveDate: _dt(m['effective_date']),
    impact: _s(m['impact'], 'medium'), sourceIds: _ls(m['source_ids']));
}

class RegMonitor {
  const RegMonitor({required this.at, required this.days, this.summary = '',
    this.changes = const [], this.newSources = const []});
  final DateTime at; final int days; final String summary;
  final List<RegChange> changes; final List<String> newSources;
  factory RegMonitor.fromMap(Map m) => RegMonitor(at: _dt(m['at']) ?? DateTime.now(),
    days: _d(m['days'], 30).round(), summary: _s(m['summary']),
    changes: [for (final c in _ms(m['changes'])) RegChange.fromJson(c)], newSources: _ls(m['reliable_new_sources']));
}

class RegScan {
  const RegScan({required this.result, required this.summary, required this.obligations,
    required this.sources, this.gaps = const [], this.nextQueries = const [],
    this.tasks = const [], this.risk, this.monitors = const []});
  final Map<String, dynamic> result;
  final String summary;
  final List<Obligation> obligations; final List<RegSource> sources;
  final List<String> gaps, nextQueries;
  final List<RegTask> tasks; final RiskSpec? risk; final List<RegMonitor> monitors;

  static RegScan? tryFrom(Map<String, dynamic>? result) {
    if (result?['kind'] != 'scan') return null;
    final spec = result?['spec'];
    if (spec is! Map) return null;
    return RegScan(result: result!, summary: _s(spec['summary']),
      obligations: [for (final m in _ms(spec['obligations'])) Obligation.fromJson(m)],
      sources: [for (final m in _ms(spec['sources'])) RegSource.fromJson(m)],
      gaps: _ls(spec['gaps']), nextQueries: _ls(spec['next_queries']),
      tasks: [for (final m in _ms(result?['tasks'])) RegTask.fromMap(m)],
      risk: RiskSpec.tryFrom(result?['risk']),
      monitors: [for (final m in _ms(result?['monitors'])) RegMonitor.fromMap(m)]);
  }

  RegSource? sourceById(String id) { for (final s in sources) { if (s.id == id) return s; } return null; }
  int get overdue => tasks.where((t) => t.isOverdue).length;
}
