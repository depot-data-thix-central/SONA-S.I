// Spécifications Document Intelligence — parsing tolérant du JSON IA.
String _s(dynamic v, [String fb = '']) => v?.toString() ?? fb;
double _d(dynamic v, [double fb = 0]) => v is num ? v.toDouble() : fb;
List<String> _ls(dynamic v) =>
    v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [];
List<Map> _ms(dynamic v) => (v is List ? v : const []).whereType<Map>().toList();

class DocFact {
  const DocFact({required this.id, required this.text, this.kind = 'fact',
    this.confidence = 0.6, this.evidence = const [], this.validated = false});
  final String id, text, kind;
  final double confidence;
  final List<String> evidence;
  final bool validated;
  factory DocFact.fromMap(Map m) => DocFact(
      id: _s(m['id']), text: _s(m['text']), kind: _s(m['kind'], 'fact'),
      confidence: _d(m['confidence'], 0.6).clamp(0, 1),
      evidence: _ls(m['evidence']), validated: m['validated'] == true);
  Map<String, dynamic> toMap() => {'id': id, 'text': text, 'kind': kind,
      'confidence': confidence, 'evidence': evidence, 'validated': validated};
}

class DocObligation {
  const DocObligation({required this.title, this.party = '', this.dueText = '',
    this.severity = 'medium', this.evidence = const []});
  final String title, party, dueText, severity;
  final List<String> evidence;
  factory DocObligation.fromMap(Map m) => DocObligation(
      title: _s(m['title']), party: _s(m['party']), dueText: _s(m['due_text']),
      severity: _s(m['severity'], 'medium'), evidence: _ls(m['evidence']));
}

class DocChunkRef {
  const DocChunkRef(this.id, this.chunkId, this.excerpt);
  final String id, chunkId, excerpt;
  factory DocChunkRef.fromMap(Map m) =>
      DocChunkRef(_s(m['id']), _s(m['chunk_id']), _s(m['excerpt']));
}

class DocIntel {
  const DocIntel({
    required this.documentId, required this.fileName, required this.at,
    this.docType = 'other', this.summary = '', this.parties = const [],
    this.amounts = const [], this.dates = const [], this.facts = const [],
    this.obligations = const [], this.risks = const [], this.missing = const [],
    this.actions = const [], this.questions = const [], this.chunks = const [],
    this.provider = '', this.model = '',
  });
  final String documentId, fileName, docType, summary, provider, model;
  final DateTime at;
  final List<Map> parties, amounts, dates, risks, actions;
  final List<DocFact> facts;
  final List<DocObligation> obligations;
  final List<String> missing, questions;
  final List<DocChunkRef> chunks;

  static DocIntel? tryFrom(Map<String, dynamic>? result) {
    if (result?['kind'] != 'extract' || result?['spec'] is! Map) return null;
    final sp = result!['spec'] as Map;
    return DocIntel(
      documentId: _s(result['document_id']), fileName: _s(result['file_name']),
      at: DateTime.tryParse(_s(result['updated_at'])) ?? DateTime.now(),
      docType: _s(sp['doc_type'], 'other'), summary: _s(sp['summary']),
      parties: _ms(sp['parties']), amounts: _ms(sp['amounts']), dates: _ms(sp['dates']),
      facts: [for (final m in _ms(sp['facts'])) DocFact.fromMap(m)],
      obligations: [for (final m in _ms(sp['obligations'])) DocObligation.fromMap(m)],
      risks: _ms(sp['risks']), missing: _ls(sp['missing']), actions: _ms(sp['actions']),
      questions: _ls(sp['questions']),
      chunks: [for (final m in _ms(result['chunks'])) DocChunkRef.fromMap(m)],
      provider: _s(result['provider']), model: _s(result['model']),
    );
  }

  String? excerptOf(String cid) {
    for (final c in chunks) { if (c.id == cid) return c.excerpt; }
    return null;
  }

  String get typeLabel => switch (docType) {
    'business_plan' => 'Business Plan', 'contract' => 'Contrat', 'invoice' => 'Facture',
    'report' => 'Rapport', 'legal' => 'Juridique', 'financial' => 'Financier', _ => 'Document',
  };
}

class DocQa {
  const DocQa({required this.q, required this.a, required this.at,
    this.documentId, this.fileName = '', this.sources = const [], this.provider = ''});
  final String q, a, fileName, provider;
  final DateTime at;
  final String? documentId;
  final List<Map> sources;
  factory DocQa.fromMap(Map m) => DocQa(
      q: _s(m['q']), a: _s(m['a']),
      at: DateTime.tryParse(_s(m['at'])) ?? DateTime.now(),
      documentId: m['document_id']?.toString(), fileName: _s(m['file_name']),
      sources: _ms(m['sources']), provider: _s(m['provider']));
  Map<String, dynamic> toMap() => {'q': q, 'a': a, 'at': at.toIso8601String(),
      'document_id': documentId, 'file_name': fileName, 'sources': sources, 'provider': provider};
}
