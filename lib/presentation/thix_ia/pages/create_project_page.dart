// SONA S.I — Création de projet (White Frosted Glass, responsive, i18n FR/EN).
// Logique préservée : quota serveur (RPC sona_check_quota + repli), createFromIdea,
// updateProject(sector/country/city/summary/name), sélecteur pays monde entier.
// Ajout : structuration de l'idée par l'IA via la même Edge Function thix_ai
// (AiService.call action analyzeIdea, jsonMode) → préremplissage ÉDITABLE.
// L'IA propose, l'utilisateur valide. Aucun chiffre/traction inventé (§1.3).
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../providers/thix_ia_provider.dart';
import '../services/ai_service.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

const List<String> kWorldCountries = [
  'Afrique du Sud','Albanie','Algérie','Allemagne','Andorre','Angola','Antigua-et-Barbuda','Arabie saoudite','Argentine','Arménie','Australie','Autriche','Azerbaïdjan','Bahamas','Bahreïn','Bangladesh','Barbade','Belgique','Belize','Bénin','Bhoutan','Biélorussie','Birmanie','Bolivie','Bosnie-Herzégovine','Botswana','Brésil','Brunei','Bulgarie','Burkina Faso','Burundi','Cambodge','Cameroun','Canada','Cap-Vert','Chili','Chine','Chypre','Colombie','Comores','Congo (Brazzaville)','Corée du Nord','Corée du Sud','Costa Rica','Côte d\'Ivoire','Croatie','Cuba','Danemark','Djibouti','Dominique','Égypte','Émirats arabes unis','Équateur','Érythrée','Espagne','Eswatini','Estonie','États-Unis','Éthiopie','Fidji','Finlande','France','Gabon','Gambie','Géorgie','Ghana','Grèce','Grenade','Guatemala','Guinée','Guinée-Bissau','Guinée équatoriale','Guyana','Haïti','Honduras','Hongrie','Inde','Indonésie','Irak','Iran','Irlande','Islande','Israël','Italie','Jamaïque','Japon','Jordanie','Kazakhstan','Kenya','Kirghizistan','Kiribati','Koweït','Laos','Lesotho','Lettonie','Liban','Liberia','Libye','Liechtenstein','Lituanie','Luxembourg','Macédoine du Nord','Madagascar','Malaisie','Malawi','Maldives','Mali','Malte','Maroc','Maurice','Mauritanie','Mexique','Micronésie','Moldavie','Monaco','Mongolie','Monténégro','Mozambique','Namibie','Nauru','Népal','Nicaragua','Niger','Nigeria','Norvège','Nouvelle-Zélande','Oman','Ouganda','Ouzbékistan','Pakistan','Palaos','Palestine','Panama','Papouasie-Nouvelle-Guinée','Paraguay','Pays-Bas','Pérou','Philippines','Pologne','Portugal','Qatar','RDC','République centrafricaine','République dominicaine','République tchèque','Roumanie','Royaume-Uni','Russie','Rwanda','Saint-Kitts-et-Nevis','Saint-Vincent-et-les-Grenadines','Sainte-Lucie','Salvador','Samoa','São Tomé-et-Principe','Sénégal','Serbie','Seychelles','Sierra Leone','Singapour','Slovaquie','Slovénie','Somalie','Soudan','Soudan du Sud','Sri Lanka','Suède','Suisse','Suriname','Syrie','Tadjikistan','Tanzanie','Tchad','Thaïlande','Timor oriental','Togo','Tonga','Trinité-et-Tobago','Tunisie','Turkménistan','Turquie','Tuvalu','Ukraine','Uruguay','Vanuatu','Vatican','Venezuela','Viêt Nam','Yémen','Zambie','Zimbabwe',
];

const List<String> _kSectors = [
  'AgriTech','Fintech','HealthTech','EdTech','Logistique','Énergie',
  'Commerce / Retail','FoodTech','Mobility / Transport','PropTech / Immobilier',
  'CleanTech / Environnement','Media & Divertissement','Tourisme & Hospitality',
  'Manufacturing / Industrie','Services aux entreprises','Inclusion financière',
  'E-commerce','SaaS / Software','Autre',
];

class CreateProjectPage extends ConsumerStatefulWidget {
  const CreateProjectPage({super.key});
  @override
  ConsumerState<CreateProjectPage> createState() => _CreateProjectPageState();
}

class _CreateProjectPageState extends ConsumerState<CreateProjectPage> {
  final _idea = TextEditingController();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _customSector = TextEditingController();

  bool _loading = false;
  bool _analyzing = false;
  bool _quotaReached = false;
  bool _checkingQuota = true;
  bool _aiApplied = false;
  String? _aiSummary;

  String _plan = 'free';
  int _limit = 1;
  int _used = 0;
  DateTime? _nextAvailable;

  String _sector = 'AgriTech';
  String _country = 'RDC';

  @override
  void initState() {
    super.initState();
    _checkQuota();
  }

  @override
  void dispose() {
    _idea.dispose();
    _name.dispose();
    _city.dispose();
    _customSector.dispose();
    super.dispose();
  }

  Future<void> _checkQuota() async {
    setState(() => _checkingQuota = true);
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      setState(() { _checkingQuota = false; _quotaReached = false; });
      return;
    }
    try {
      final res = await Supabase.instance.client.rpc('sona_check_quota', params: {'p_user': user.id});
      final m = Map<String, dynamic>.from(res as Map);
      setState(() {
        _plan = (m['plan'] ?? 'free').toString();
        _limit = (m['limit'] ?? 1) as int;
        _used = (m['used'] ?? 0) as int;
        _quotaReached = m['allowed'] != true;
        _checkingQuota = false;
      });
      return;
    } catch (_) {/* RPC indisponible → repli comptage direct */}

    try {
      final since = DateTime.now().subtract(const Duration(days: 7)).toUtc().toIso8601String();
      final rows = await Supabase.instance.client
          .from('projects')
          .select('created_at')
          .eq('user_id', user.id)
          .gte('created_at', since)
          .order('created_at', ascending: false)
          .limit(1);
      if (rows.isNotEmpty) {
        final last = DateTime.parse(rows.first['created_at'] as String);
        setState(() { _quotaReached = true; _nextAvailable = last.add(const Duration(days: 7)); _checkingQuota = false; });
      } else {
        setState(() { _quotaReached = false; _checkingQuota = false; });
      }
    } catch (_) {
      setState(() { _quotaReached = false; _checkingQuota = false; });
    }
  }

  /// Structuration IA via thix_ai (même Edge Function que les modules d'analyse).
  Future<void> _structureWithAi() async {
    final idea = _idea.text.trim();
    if (idea.isEmpty) {
      _toast(_s(context, 'Décrivez d\'abord votre idée', 'Describe your idea first'), SonaGlass.warn);
      return;
    }
    if (_analyzing) return;
    setState(() => _analyzing = true);
    HapticFeedback.selectionClick();
    try {
      final res = await ref.read(aiServiceProvider).call(
        action: ThixAiAction.analyzeIdea,
        projectCode: null,
        provider: ThixAiProvider.auto,
        jsonMode: true,
        temperature: 0.2,
        maxTokens: 800,
        systemPrompt:
            'Tu structures des idées de projets. À partir du texte fourni, renvoie UNIQUEMENT un JSON strict '
            '{"name": string (<=60 caractères, clair), "sector": string, "country": string (nom du pays en français ou null), '
            '"city": string ou null, "summary": string (2-3 phrases)}. '
            'N\'invente ni chiffres, ni traction, ni clients. Si une information est absente, mets null.',
        message: idea,
      );
      final p = res.parsed;
      if (!res.success || p == null) {
        _toast(_s(context, 'IA indisponible : ${res.error ?? "réponse vide"}. Saisie manuelle possible.', 'AI unavailable: ${res.error ?? "empty"}. Manual entry possible.'), SonaGlass.warn);
        return;
      }
      setState(() {
        final nm = (p['name'] ?? '').toString().trim();
        if (nm.isNotEmpty) _name.text = nm.length > 60 ? nm.substring(0, 60) : nm;
        final sec = (p['sector'] ?? '').toString().trim();
        if (sec.isNotEmpty) {
          final match = _kSectors.where((s) => s.toLowerCase() == sec.toLowerCase()).toList();
          if (match.isNotEmpty) { _sector = match.first; }
          else { _sector = 'Autre'; _customSector.text = sec; }
        }
        final co = (p['country'] ?? '').toString().trim();
        if (co.isNotEmpty) {
          final match = kWorldCountries.where((c) => c.toLowerCase() == co.toLowerCase()).toList();
          if (match.isNotEmpty) _country = match.first;
        }
        final ci = (p['city'] ?? '').toString().trim();
        if (ci.isNotEmpty && ci.toLowerCase() != 'null') _city.text = ci;
        final su = (p['summary'] ?? '').toString().trim();
        _aiSummary = su.isNotEmpty ? su : null;
        _aiApplied = true;
      });
      _toast(_s(context, 'Suggestion IA appliquée — vérifiez avant de créer.', 'AI suggestion applied — review before creating.'), SonaGlass.success);
    } catch (e) {
      _toast(_s(context, 'Erreur IA : $e', 'AI error: $e'), SonaGlass.danger);
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _pickCountry() async {
    final sel = await showModalBottomSheet<String>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => _CountrySheet(selected: _country),
    );
    if (sel != null && mounted) setState(() => _country = sel);
  }

  Future<void> _create() async {
    if (_loading || _quotaReached) return;
    final idea = _idea.text.trim();
    if (idea.isEmpty) {
      _toast(_s(context, 'Décrivez votre idée', 'Describe your idea'), SonaGlass.warn);
      return;
    }
    var sector = _sector;
    if (_sector == 'Autre') {
      final c = _customSector.text.trim();
      if (c.isEmpty) {
        _toast(_s(context, 'Indiquez votre secteur', 'Enter your sector'), SonaGlass.warn);
        return;
      }
      sector = c;
    }
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      final project = await ref.read(projectsProvider.notifier).createFromIdea(idea);
      final city = _city.text.trim();
      final customName = _name.text.trim();
      final name = customName.isNotEmpty
          ? (customName.length > 60 ? customName.substring(0, 60) : customName)
          : (idea.length > 60 ? '${idea.substring(0, 57)}...' : idea);
      final summary = _aiSummary ?? idea;

      await ref.read(projectRepositoryProvider).updateProject(
        project.projectCode,
        data: {
          'sector': sector,
          'country': _country,
          if (city.isNotEmpty) 'city': city,
          'summary': summary,
          'name': name,
        },
      );
      if (!mounted) return;
      context.go(ThixIARoutes.projectDetailPath(project.projectCode));
    } catch (e) {
      if (!mounted) return;
      final isQuota = e.toString().contains('QUOTA_EXCEEDED') || (e is PostgrestException && e.code == 'P0001');
      _toast(
        isQuota ? _s(context, 'Quota atteint pour votre plan $_plan.', 'Quota reached for your $_plan plan.') : _s(context, 'Erreur : $e', 'Error: $e'),
        isQuota ? SonaGlass.warn : SonaGlass.danger,
      );
      if (isQuota) await _checkQuota();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String m, Color c) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white)), backgroundColor: c, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)), margin: const EdgeInsets.all(16)));
  }

  String _fmt(DateTime? d) {
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final formMax = w >= 1024 ? 680.0 : (w >= 600 ? 640.0 : w);
    final wide = w >= 600;
    final locked = _loading || _quotaReached;

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: _glassAppBar(context, _s(context, 'Nouveau projet', 'New project')),
      body: SonaScene(
        child: _checkingQuota
            ? const Center(child: CircularProgressIndicator(color: SonaGlass.deep))
            : Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: formMax), child: ListView(padding: const EdgeInsets.all(SonaGlass.pad), children: [
                if (_quotaReached) _quotaBanner(),
                Text(_s(context, 'Décrivez votre idée', 'Describe your idea'), style: SonaGlass.display(size: 20)),
                const SizedBox(height: 6),
                Text(_s(context, 'SONA structure votre projet. L\'IA peut préremplir les champs — vous gardez le contrôle.', 'SONA structures your project. AI can prefill fields — you stay in control.'), style: SonaGlass.body()),
                const SizedBox(height: 16),
                _GlassField(controller: _idea, maxLines: 6, enabled: !locked, hint: _s(context, 'Ex : plateforme de livraison agricole reliant fermiers et restaurants…', 'e.g. agri-delivery platform connecting farmers and restaurants…')),
                const SizedBox(height: 12),
                Opacity(opacity: _analyzing ? 0.6 : 1, child: IgnorePointer(ignoring: _analyzing || locked, child: GlassButton(label: _analyzing ? _s(context, 'Analyse IA…', 'AI analyzing…') : _s(context, 'Structurer avec l\'IA', 'Structure with AI'), icon: Icons.auto_awesome_rounded, primary: false, expanded: true, onTap: _structureWithAi))),
                if (_aiApplied) ...[
                  const SizedBox(height: 10),
                  Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(SonaGlass.rSm), border: Border.all(color: SonaGlass.gold.withValues(alpha: 0.4))),
                    child: Row(children: [const Icon(Icons.auto_awesome_rounded, size: 14, color: SonaGlass.gold), const SizedBox(width: 7), Expanded(child: Text(_s(context, 'Champs préremplis par l\'IA — vérifiez et corrigez si besoin.', 'Fields prefilled by AI — review and edit if needed.'), style: SonaGlass.label(size: 10.5, c: SonaGlass.ink)))])),
                ],
                const SizedBox(height: 20),
                Text(_s(context, 'Nom du projet (optionnel)', 'Project name (optional)'), style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
                const SizedBox(height: 8),
                _GlassField(controller: _name, enabled: !locked, hint: _s(context, 'Ex : AgriLink Kinshasa', 'e.g. AgriLink Kinshasa')),
                const SizedBox(height: 20),
                Text(_s(context, 'Secteur', 'Sector'), style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in _kSectors)
                    _ChoiceChip(label: s, selected: s == _sector, enabled: !locked, onTap: () { setState(() { _sector = s; if (s != 'Autre') _customSector.clear(); }); }),
                ]),
                if (_sector == 'Autre') ...[
                  const SizedBox(height: 12),
                  _GlassField(controller: _customSector, enabled: !locked, hint: _s(context, 'Secteur personnalisé', 'Custom sector')),
                ],
                const SizedBox(height: 20),
                if (wide)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _countryTile()), const SizedBox(width: 12), Expanded(child: _cityField(locked))])
                else ...[_countryTile(), const SizedBox(height: 16), _cityField(locked)],
                const SizedBox(height: 28),
                GlassButton(
                  expanded: true,
                  icon: _quotaReached ? Icons.lock_rounded : Icons.rocket_launch_rounded,
                  label: _quotaReached ? _s(context, 'Quota atteint', 'Quota reached') : (_loading ? _s(context, 'Création…', 'Creating…') : _s(context, 'Créer le projet', 'Create project')),
                  onTap: locked ? null : _create,
                ),
                const SizedBox(height: 24),
              ]))),
      ),
    );
  }

  Widget _cityField(bool locked) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_s(context, 'Ville (optionnel)', 'City (optional)'), style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
        const SizedBox(height: 8),
        _GlassField(controller: _city, enabled: !locked, hint: _s(context, 'Ex : Kinshasa, Paris, Nairobi…', 'e.g. Kinshasa, Paris, Nairobi…')),
      ]);

  Widget _countryTile() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_s(context, 'Pays', 'Country'), style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
        const SizedBox(height: 8),
        GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14), onTap: _pickCountry,
          child: Row(children: [const Icon(Icons.public_rounded, size: 18, color: SonaGlass.deep), const SizedBox(width: 10), Expanded(child: Text(_country, style: SonaGlass.display(size: 14))), const Icon(Icons.expand_more_rounded, color: SonaGlass.soft)])),
      ]);

  Widget _quotaBanner() {
    final next = _nextAvailable;
    final fr = 'Plan $_plan : $_used/$_limit projet(s) cette semaine.${next != null ? ' Prochaine création le ${_fmt(next)}.' : ''}';
    final en = 'Plan $_plan: $_used/$_limit project(s) this week.${next != null ? ' Next creation on ${_fmt(next)}.' : ''}';
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: GlassCard(tint: SonaGlass.warn, radius: SonaGlass.rMd,
      child: Row(children: [
        const Icon(Icons.lock_clock_rounded, color: SonaGlass.warn, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_s(context, 'Quota atteint', 'Quota reached'), style: SonaGlass.display(size: 14, c: SonaGlass.warn)),
          const SizedBox(height: 2),
          Text(_s(context, fr, en), style: SonaGlass.body(size: 11.5)),
        ])),
      ])));
  }
}

PreferredSizeWidget _glassAppBar(BuildContext context, String title) => AppBar(
      backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
      flexibleSpace: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(color: Colors.white.withValues(alpha: 0.8)))),
      leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep), onPressed: () => context.pop()),
      title: Text(title, style: SonaGlass.display(size: 17)),
    );

class _GlassField extends StatelessWidget {
  const _GlassField({required this.controller, required this.hint, this.maxLines = 1, this.enabled = true});
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final bool enabled;
  @override
  Widget build(BuildContext context) => GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: TextField(controller: controller, maxLines: maxLines, enabled: enabled, style: SonaGlass.body(size: 13.5, c: SonaGlass.ink),
          decoration: InputDecoration(hintText: hint, hintStyle: SonaGlass.body(size: 13), border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(vertical: 12))));
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({required this.label, required this.selected, required this.enabled, required this.onTap});
  final String label;
  final bool selected, enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(11), onTap: enabled ? onTap : null,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: selected ? SonaGlass.deep.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(11), border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line)),
          child: Text(label, style: SonaGlass.label(size: 11.5, c: selected ? SonaGlass.deep : SonaGlass.soft, w: selected ? FontWeight.w800 : FontWeight.w600)))));
}

class _CountrySheet extends StatefulWidget {
  const _CountrySheet({required this.selected});
  final String selected;
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final list = kWorldCountries.where((c) => c.toLowerCase().contains(_q.toLowerCase())).toList();
    return DraggableScrollableSheet(initialChildSize: 0.7, minChildSize: 0.4, maxChildSize: 0.92, expand: false,
      builder: (_, ctrl) => ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Container(color: Colors.white.withValues(alpha: 0.96),
          child: Column(children: [
            const SizedBox(height: 8),
            Container(width: 38, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(3))),
            Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: TextField(onChanged: (v) => setState(() => _q = v), style: SonaGlass.body(size: 13.5, c: SonaGlass.ink),
                decoration: InputDecoration(icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft), hintText: _s(context, 'Rechercher un pays…', 'Search a country…'), hintStyle: SonaGlass.body(size: 13), border: InputBorder.none)))),
            Expanded(child: ListView.builder(controller: ctrl, itemCount: list.length, itemBuilder: (_, i) {
              final c = list[i];
              return ListTile(dense: true, title: Text(c, style: SonaGlass.body(size: 13.5, c: SonaGlass.ink)),
                trailing: c == widget.selected ? const Icon(Icons.check_circle_rounded, color: SonaGlass.deep, size: 18) : null,
                onTap: () => Navigator.pop(context, c));
            })),
          ])))));
  }
}
