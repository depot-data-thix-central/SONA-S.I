// ============================================================================
// SONA TEST LAB — Création de campagne · Édition Ultra Avancée
// Fichier : test_lab_create_page.dart  (remplacement direct de l’ancienne page)
//
// Dépendances requises dans pubspec.yaml :
//   flutter_riverpod, image_picker, video_player
//
// Nouveautés : assistant en 9 étapes, photos (galerie + caméra, réordonnancement,
// photo principale, zoom), vidéos (lecture, durée, vignettes, limites), ciblage
// audience, questionnaire intégré, récompenses typées + devises africaines,
// champs conditionnels selon le type de test, A/B avec répartition, brouillon,
// validation live, anneau de complétion, annulation (undo), envoi progressif.
// ============================================================================

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ─────────────────────────────── Palette ────────────────────────────────────

class _C {
  static const navy = Color(0xFF173B69);
  static const navyDeep = Color(0xFF15365F);
  static const steel = Color(0xFF315E8C);
  static const blue = Color(0xFF2E6FB7);
  static const teal = Color(0xFF0E8A7B);
  static const violet = Color(0xFF6C5CE7);
  static const amber = Color(0xFFB97F1F);
  static const gold = Color(0xFFE8D39A);
  static const goldDeep = Color(0xFFC9A24B);
  static const field = Color(0xFFF8F9FC);
  static const tile = Color(0xFFF2F5F9);
  static const amberBg = Color(0xFFFFF8EA);
  static const amberLine = Color(0xFFF0DFB9);
  static const amberInk = Color(0xFF775B2A);
}

// ─────────────────────────────── Modèles ────────────────────────────────────

class _VideoItem {
  _VideoItem(this.file, this.size, this.duration, this.controller);
  final XFile file;
  final int size;
  final Duration duration;
  final VideoPlayerController? controller;
  bool _disposed = false;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    controller?.dispose();
  }
}

class _Question {
  _Question({
    required this.id,
    required this.text,
    required this.type,
    required this.options,
    required this.required,
  });
  final String id;
  String text;
  String type;
  List<String> options;
  bool required;

  Map<String, dynamic> toMap() => {
        'id': id,
        'text': text,
        'type': type,
        'options': options,
        'required': required,
      };
}

class _Check {
  const _Check(this.ok, this.label, this.step);
  final bool ok;
  final String label;
  final int step;
}

class _StepMeta {
  const _StepMeta(this.icon, this.short, this.title, this.subtitle, this.color);
  final IconData icon;
  final String short;
  final String title;
  final String subtitle;
  final Color color;
}

const List<_StepMeta> _steps = [
  _StepMeta(Icons.edit_note_outlined, 'Infos', 'Présentation',
      'Décrivez votre produit et l’objectif du test.', _C.blue),
  _StepMeta(Icons.perm_media_outlined, 'Médias', 'Photos & vidéos',
      'Montrez le produit sous son meilleur jour.', _C.violet),
  _StepMeta(Icons.science_outlined, 'Test', 'Organisation du test',
      'Type, lieu, places et calendrier.', _C.teal),
  _StepMeta(Icons.diversity_3_outlined, 'Audience', 'Ciblage des testeurs',
      'Définissez le profil recherché.', _C.blue),
  _StepMeta(Icons.card_giftcard_outlined, 'Récompense', 'Récompenses',
      'Motivez les participants, en toute honnêteté.', _C.goldDeep),
  _StepMeta(Icons.health_and_safety_outlined, 'Sécurité', 'Sécurité du produit',
      'Protégez les participants pendant le test.', _C.amber),
  _StepMeta(Icons.compare_arrows_rounded, 'A/B', 'Expérimentation A/B',
      'Comparez deux variantes du produit.', _C.steel),
  _StepMeta(Icons.quiz_outlined, 'Questions', 'Questionnaire',
      'Structurez les retours des testeurs.', _C.teal),
  _StepMeta(Icons.fact_check_outlined, 'Récap', 'Vérification & publication',
      'Relisez, engagez-vous, publiez.', _C.navy),
];

const Map<String, IconData> _typeIcons = {
  'remote': Icons.wifi_tethering_rounded,
  'physical': Icons.location_city_rounded,
  'at_home': Icons.home_work_outlined,
  'tasting': Icons.restaurant_rounded,
  'b2b': Icons.business_center_outlined,
  'concept_price': Icons.request_quote_outlined,
};

const Map<String, IconData> _categoryIcons = {
  'food': Icons.restaurant_outlined,
  'drink': Icons.local_drink_outlined,
  'beauty': Icons.spa_outlined,
  'cosmetics': Icons.spa_outlined,
  'tech': Icons.devices_other_outlined,
  'app': Icons.phone_android_rounded,
  'fashion': Icons.checkroom_outlined,
  'health': Icons.medical_services_outlined,
  'agriculture': Icons.agriculture_outlined,
  'education': Icons.school_outlined,
  'finance': Icons.payments_outlined,
  'service': Icons.home_repair_service_outlined,
  'craft': Icons.handyman_outlined,
};

const Map<String, Map<String, dynamic>> _qTypes = {
  'rating': {'icon': Icons.star_rounded, 'label': 'Note 1–5', 'color': _C.amber},
  'single': {'icon': Icons.radio_button_checked, 'label': 'Choix unique', 'color': _C.blue},
  'multi': {'icon': Icons.check_box_outlined, 'label': 'Choix multiple', 'color': _C.teal},
  'text': {'icon': Icons.notes_rounded, 'label': 'Texte libre', 'color': _C.steel},
  'yesno': {'icon': Icons.thumbs_up_down_outlined, 'label': 'Oui / Non', 'color': _C.violet},
};

const Map<String, String> _rewardTypes = {
  'none': 'Aucune',
  'sample': 'Échantillon gratuit',
  'voucher': 'Bon d’achat',
  'cash': 'Indemnité en argent',
  'product': 'Produit offert',
  'other': 'Autre',
};

const Map<String, IconData> _rewardIcons = {
  'none': Icons.block_rounded,
  'sample': Icons.redeem_rounded,
  'voucher': Icons.confirmation_number_outlined,
  'cash': Icons.payments_outlined,
  'product': Icons.inventory_2_outlined,
  'other': Icons.more_horiz_rounded,
};

const Map<String, String> _currencies = {
  'USD': 'Dollar US (\$)',
  'CDF': 'Franc congolais (FC)',
  'XAF': 'Franc CFA (FCFA)',
  'XOF': 'Franc CFA (FCFA)',
  'KES': 'Shilling kényan (KSh)',
  'TZS': 'Shilling tanzanien (TSh)',
  'NGN': 'Naira (₦)',
  'GHS': 'Cedi (₵)',
  'ZAR': 'Rand (R)',
  'EUR': 'Euro (€)',
};

const Map<String, String> _channels = {
  'whatsapp': 'WhatsApp',
  'video': 'Visioconférence',
  'web': 'Lien / plateforme web',
  'phone': 'Appel téléphonique',
  'other': 'Autre canal',
};

const List<String> _languages = [
  'Français', 'Anglais', 'Swahili', 'Lingala',
  'Arabe', 'Portugais', 'Haoussa', 'Amharique',
];

// ─────────────────────────────── Page ───────────────────────────────────────

class TestLabCreatePage extends ConsumerStatefulWidget {
  const TestLabCreatePage({super.key, this.campaignId});

  /// Si non null → mode édition (formulaire pré-rempli).
  final String? campaignId;

  @override
  ConsumerState<TestLabCreatePage> createState() => _TestLabCreatePageState();
}

class _TestLabCreatePageState extends ConsumerState<TestLabCreatePage> {
  // Contrôleurs
  final _name = TextEditingController();
  final _product = TextEditingController();
  final _description = TextEditingController();
  final _objective = TextEditingController();
  final _instructions = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController();
  final _seats = TextEditingController(text: '10');
  final _reward = TextEditingController();
  final _safety = TextEditingController();
  final _variantA = TextEditingController();
  final _variantB = TextEditingController();
  final _variantADesc = TextEditingController();
  final _variantBDesc = TextEditingController();
  final _amount = TextEditingController();
  final _venue = TextEditingController();
  final _company = TextEditingController();
  final _audienceNotes = TextEditingController();

  late final List<TextEditingController> _allControllers = [
    _name, _product, _description, _objective, _instructions, _city, _country,
    _seats, _reward, _safety, _variantA, _variantB, _variantADesc, _variantBDesc,
    _amount, _venue, _company, _audienceNotes,
  ];

  final Map<int, GlobalKey<FormState>> _formKeys = {
    0: GlobalKey<FormState>(),
    2: GlobalKey<FormState>(),
    4: GlobalKey<FormState>(),
    5: GlobalKey<FormState>(),
  };

  final Map<int, ScrollController> _scrolls = {};
  final List<GlobalKey> _chipKeys = List.generate(_steps.length, (_) => GlobalKey());
  final ScrollController _chipScroll = ScrollController();

  final ImagePicker _picker = ImagePicker();
  final List<XFile> _photos = [];
  final List<_VideoItem> _videos = [];
  final List<_VideoItem> _pendingVideos = [];
  final List<_Question> _questions = [];

  static const int _maxPhotos = 8;
  static const int _maxPhotoSize = 50 * 1024 * 1024;
  static const int _maxVideos = 3;
  static const int _maxVideoSize = 200 * 1024 * 1024;
  static const int _maxVideoSeconds = 190;

  // État
  int _step = 0;
  int _slideDir = 1;
  String _category = 'food';
  String _testType = 'remote';
  String _channel = 'whatsapp';
  String _visibility = 'public';
  String _gender = 'all';
  String _rewardType = 'none';
  String _currency = 'USD';
  RangeValues _age = const RangeValues(18, 45);
  final Set<String> _langs = {'Français'};
  int _split = 50;
  bool _adultsOnly = false;
  bool _c1 = false, _c2 = false, _c3 = false;
  bool _consentError = false;
  bool _loading = false;
  bool _busyVideo = false;

  // ── Mode édition ──
  bool _loadingExisting = false;
  String _currentStatus = 'draft';
  Map<String, dynamic> _existingMedia = {};

  bool get _isEdit => widget.campaignId != null;
  double? _progressValue;
  String _progressLabel = '';
  String _accessCode = _genCode();

  DateTime _startsOn = DateTime.now();
  DateTime? _endsOn;

  static String _genCode() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final r = Random();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  TlRepository get _repo => ref.read(tlRepoProvider);
  bool get _sensitive => tlSensitive.contains(_category);
  bool get _hasA => _variantA.text.trim().isNotEmpty;
  bool get _hasB => _variantB.text.trim().isNotEmpty;
  bool get _hasAb => _hasA && _hasB;
  bool get _abMismatch => _hasA != _hasB;
  bool get _venueRequired => _testType == 'physical' || _testType == 'tasting';
  bool get _needsAmount => _rewardType == 'cash' || _rewardType == 'voucher';
  bool get _consentsOk => _c1 && _c2 && _c3;

  bool get _dirty =>
      _allControllers.any((c) =>
          c.text.trim().isNotEmpty && !(c == _seats && c.text.trim() == '10')) ||
      _photos.isNotEmpty || _videos.isNotEmpty || _questions.isNotEmpty;

  @override
  void initState() {
    super.initState();
    for (final c in _allControllers) {
      c.addListener(_touch);
    }
    final now = DateTime.now();
    _startsOn = DateTime(now.year, now.month, now.day);
    if (_isEdit) _loadExisting();
  }

  Future<void> _loadExisting() async {
    setState(() => _loadingExisting = true);
    try {
      final row = await Supabase.instance.client
          .from('test_lab_campaigns')
          .select()
          .eq('id', widget.campaignId!)
          .maybeSingle();

      if (row == null) {
        if (mounted) {
          _msg('Campagne introuvable.', color: TlUi.coral);
          Navigator.of(context).pop();
        }
        return;
      }

      final c = TlCampaign(row);

      _name.text = c.name;
      _product.text = c.text('product');
      _description.text = c.text('description');
      _objective.text = c.text('objective');
      _instructions.text = c.text('instructions');
      _city.text = c.city;
      _country.text = c.country;
      _seats.text = (c.seats > 0 ? c.seats : 10).toString();
      _reward.text = c.reward;
      _safety.text = c.safetyInfo;
      _variantA.text = c.variantA;
      _variantB.text = c.variantB;
      _variantADesc.text = c.variantADesc;
      _variantBDesc.text = c.variantBDesc;
      _amount.text = (c.rewardAmount ?? 0) > 0 ? '${c.rewardAmount}' : '';
      _venue.text = c.venue;
      _company.text = c.text('company_target');
      _audienceNotes.text = c.text('audience_notes');

      final mediaRaw = row['media'];
      if (mediaRaw is Map) {
        _existingMedia = Map<String, dynamic>.from(mediaRaw);
      }

      _questions.clear();
      final rawQ = row['questions'];
      if (rawQ is List) {
        for (final q in rawQ) {
          if (q is Map) {
            _questions.add(_Question(
              id: (q['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
              text: (q['text'] ?? '').toString(),
              type: (q['type'] ?? 'text').toString(),
              options: (q['options'] as List?)
                      ?.map((e) => e.toString()).toList() ??
                  const [],
              required: q['required'] == true,
            ));
          }
        }
      }

      setState(() {
        _currentStatus = c.status;
        _category = tlCategories.containsKey(c.category) ? c.category : 'food';
        _testType = tlTypes.containsKey(c.testType) ? c.testType : 'remote';
        _channel = c.remoteChannel.isNotEmpty ? c.remoteChannel : 'whatsapp';
        _visibility = c.visibility.isNotEmpty ? c.visibility : 'public';
        _gender = tlGenders.containsKey(c.gender) ? c.gender : 'all';
        _rewardType = c.rewardType.isNotEmpty ? c.rewardType : 'none';
        _currency = c.rewardCurrency.isNotEmpty ? c.rewardCurrency : 'USD';
        _age = RangeValues(
          (c.ageMin ?? 18).toDouble().clamp(16, 70),
          (c.ageMax ?? 45).toDouble().clamp(16, 70),
        );
        _langs
          ..clear()
          ..addAll(c.languages.isEmpty ? ['Français'] : c.languages);
        _split = c.variantSplit ?? 50;
        _adultsOnly = c.adultsOnly;
        _accessCode = c.accessCode.isNotEmpty ? c.accessCode : _genCode();
        _startsOn = c.startsOn ?? _startsOn;
        _endsOn = c.endsOn;
      });
    } catch (e) {
      if (mounted) _msg('Chargement impossible : $e', color: TlUi.coral);
    } finally {
      if (mounted) setState(() => _loadingExisting = false);
    }
  }

  void _touch() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _allControllers) {
      c.removeListener(_touch);
      c.dispose();
    }
    for (final s in _scrolls.values) {
      s.dispose();
    }
    _chipScroll.dispose();
    for (final v in _videos) {
      v.dispose();
    }
    for (final v in _pendingVideos) {
      v.dispose();
    }
    super.dispose();
  }

  // ─────────────────────────── Utilitaires ──────────────────────────────────

  void _msg(String text, {Color? color, IconData? icon}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 9),
            ],
            Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color ?? _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _fmtSize(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';

  String _fmtDur(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int? get _seatsValue {
    final n = int.tryParse(_seats.text.trim());
    if (n == null || n < 1 || n > 10000) return null;
    return n;
  }

  int? get _amountValue {
    final n = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (n == null || n <= 0) return null;
    return n.round();
  }

  String _typeDesc(String t) {
    const d = {
      'remote': 'Les testeurs réalisent le test à distance.',
      'physical': 'Les participants se retrouvent dans un lieu défini.',
      'at_home': 'Les participants testent le produit à domicile.',
      'tasting': 'Test sensoriel ou dégustation de produits.',
      'b2b': 'Test destiné aux entreprises et professionnels.',
      'concept_price': 'Évaluation d’un concept, d’une offre ou d’un prix.',
    };
    return d[t] ?? '';
  }

  // ─────────────────────────── Navigation ───────────────────────────────────

  void _go(int i) {
    FocusScope.of(context).unfocus();
    setState(() {
      _slideDir = i > _step ? 1 : -1;
      _step = i.clamp(0, _steps.length - 1);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[_step].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: 0.5);
      }
    });
  }

  void _next() {
    final key = _formKeys[_step];
    final formOk = key?.currentState?.validate() ?? true;
    final custom = _customStepIssue(_step);
    if (!formOk || custom != null) {
      if (custom != null) _msg(custom, color: TlUi.coral, icon: Icons.error_outline);
      else _msg('Veuillez corriger les champs signalés.', color: TlUi.coral, icon: Icons.error_outline);
      return;
    }
    HapticFeedback.selectionClick();
    _go(_step + 1);
  }

  String? _customStepIssue(int i) {
    if (i == 2) {
      if (_endsOn == null) return 'Sélectionnez la date de fin du test.';
      if (!_endsOn!.isAfter(_startsOn)) {
        return 'La date de fin doit être postérieure à la date de début.';
      }
    }
    if (i == 3 && (_sensitive || _adultsOnly) && _age.start < 18) {
      return 'Cette campagne exige un âge minimum de 18 ans.';
    }
    if (i == 6 && _abMismatch) {
      return 'Pour un test A/B, renseignez les deux versions.';
    }
    return null;
  }

  Future<void> _confirmDiscard() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          _isEdit ? 'Abandonner les modifications ?' : 'Abandonner la création ?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TlUi.ink),
        ),
        content: Text(
          _isEdit
              ? 'Les modifications non enregistrées seront perdues.'
              : 'Les informations non publiées seront perdues. Vous pouvez aussi enregistrer un brouillon depuis l’icône de sauvegarde.',
          style: const TextStyle(fontSize: 12.5, height: 1.5, color: TlUi.soft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer la création',
                style: TextStyle(color: _C.steel, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Abandonner',
                style: TextStyle(color: TlUi.coral, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.of(context).pop();
  }

  void _helpSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42, height: 4,
                  decoration: BoxDecoration(
                      color: TlUi.line, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Bien créer votre campagne',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TlUi.ink)),
              const SizedBox(height: 14),
              _helpRow(Icons.photo_camera_outlined, 'Des médias réels',
                  'Photos nettes et vidéo courte de démonstration : les testeurs s’engagent davantage.'),
              _helpRow(Icons.track_changes_outlined, 'Un objectif précis',
                  'Une question claire vaut mieux que dix vagues. Le questionnaire intégré vous aide.'),
              _helpRow(Icons.health_and_safety_outlined, 'La sécurité d’abord',
                  'Allergènes, lots, conservation : déclarez tout ce qui protège le testeur.'),
              _helpRow(Icons.verified_user_outlined, 'Un avis honnête',
                  'La récompense ne dépend jamais d’un avis positif. C’est la règle SONA.'),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.navy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Text('Compris', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _helpRow(IconData icon, String title, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(
                color: _C.tile, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: _C.steel),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w800, color: TlUi.ink)),
                const SizedBox(height: 2),
                Text(text,
                    style: const TextStyle(fontSize: 11.5, height: 1.45, color: TlUi.soft)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── Dates ────────────────────────────────────────

  Future<DateTime?> _pickDate({
    required DateTime initial,
    required DateTime first,
    required String help,
  }) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: first,
      lastDate: DateTime(now.year + 3),
      helpText: help,
      cancelText: 'Annuler',
      confirmText: 'Confirmer',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.fromSeed(seedColor: _C.navy).copyWith(
            primary: _C.navy,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
  }

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final d = await _pickDate(
      initial: _startsOn,
      first: DateTime(now.year, now.month, now.day),
      help: 'Date de début du test',
    );
    if (d == null || !mounted) return;
    setState(() {
      _startsOn = d;
      if (_endsOn != null && !_endsOn!.isAfter(d)) {
        _endsOn = d.add(const Duration(days: 14));
      }
    });
  }

  Future<void> _pickEnd() async {
    final d = await _pickDate(
      initial: _endsOn ?? _startsOn.add(const Duration(days: 14)),
      first: _startsOn.add(const Duration(days: 1)),
      help: 'Date de fin du test',
    );
    if (d == null || !mounted) return;
    setState(() => _endsOn = d);
  }

  void _setDuration(int days) {
    HapticFeedback.selectionClick();
    setState(() => _endsOn = _startsOn.add(Duration(days: days)));
  }

  // ─────────────────────────── Photos ───────────────────────────────────────

  Future<void> _pickPhotos() async {
    if (_loading) return;
    if (_photos.length >= _maxPhotos) {
      _msg('Maximum de $_maxPhotos photos atteint.');
      return;
    }
    try {
      final selected = await _picker.pickMultiImage(imageQuality: 85);
      if (!mounted || selected.isEmpty) return;
      await _addPhotoFiles(selected);
    } catch (e) {
      if (mounted) _msg('Sélection impossible : $e', color: TlUi.coral);
    }
  }

  Future<void> _takePhoto() async {
    if (_loading) return;
    if (_photos.length >= _maxPhotos) {
      _msg('Maximum de $_maxPhotos photos atteint.');
      return;
    }
    try {
      final shot = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
      if (!mounted || shot == null) return;
      await _addPhotoFiles([shot]);
    } catch (e) {
      if (mounted) _msg('Caméra indisponible : $e', color: TlUi.coral);
    }
  }

  Future<void> _addPhotoFiles(List<XFile> selected) async {
    final remaining = _maxPhotos - _photos.length;
    final candidates = selected.take(remaining).toList();
    final valid = <XFile>[];
    for (final p in candidates) {
      final ext = p.name.split('.').last.toLowerCase();
      if (!{'jpg', 'jpeg', 'png', 'webp', 'heic'}.contains(ext)) continue;
      final size = await p.length();
      if (size > _maxPhotoSize) {
        if (mounted) _msg('${p.name} dépasse 50 Mo.');
        continue;
      }
      valid.add(p);
    }
    if (!mounted) return;
    setState(() => _photos.addAll(valid));
    if (selected.length > remaining) _msg('Maximum de $_maxPhotos photos atteint.');
    if (valid.isEmpty && selected.isNotEmpty) {
      _msg('Aucune photo valide (JPG, PNG, WEBP, HEIC · ≤ 50 Mo).');
    } else if (valid.isNotEmpty) {
      HapticFeedback.selectionClick();
    }
  }

  void _removePhoto(int i) {
    if (_loading) return;
    final photo = _photos.removeAt(i);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Photo retirée.', style: TextStyle(fontSize: 12.5)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'Annuler',
          textColor: _C.gold,
          onPressed: () {
            if (!mounted) return;
            setState(() => _photos.insert(min(i, _photos.length), photo));
          },
        ),
      ),
    );
  }

  void _makePrimary(int i) {
    if (i == 0) return;
    setState(() {
      final p = _photos.removeAt(i);
      _photos.insert(0, p);
    });
    _msg('Photo définie comme principale.', icon: Icons.star_rounded);
  }

  void _movePhoto(int i, int delta) {
    final j = i + delta;
    if (j < 0 || j >= _photos.length) return;
    setState(() {
      final p = _photos.removeAt(i);
      _photos.insert(j, p);
    });
  }

  void _photoPreview(int index) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.92),
      builder: (ctx) {
        final photo = _photos[index];
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('Photo ${index + 1}/${_photos.length}',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              Flexible(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: Image.file(
                      File(photo.path),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Container(
                        width: 260, height: 260,
                        color: _C.tile,
                        child: const Icon(Icons.broken_image_outlined, size: 42),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _previewAction(Icons.star_rounded, 'Principale',
                        index == 0 ? null : () {
                      Navigator.pop(ctx);
                      _makePrimary(index);
                    }, color: _C.gold),
                    _previewAction(Icons.chevron_left_rounded, 'Gauche',
                        index == 0 ? null : () {
                      Navigator.pop(ctx);
                      _movePhoto(index, -1);
                    }),
                    _previewAction(Icons.chevron_right_rounded, 'Droite',
                        index == _photos.length - 1 ? null : () {
                      Navigator.pop(ctx);
                      _movePhoto(index, 1);
                    }),
                    _previewAction(Icons.delete_outline_rounded, 'Retirer', () {
                      Navigator.pop(ctx);
                      _removePhoto(index);
                    }, color: TlUi.coral),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _previewAction(IconData icon, String label, VoidCallback? onTap, {Color? color}) {
    final c = onTap == null ? Colors.white24 : (color ?? Colors.white);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c, size: 20),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: c, fontSize: 9.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── Vidéos ───────────────────────────────────────

  Future<void> _addVideo() async {
    if (_loading || _busyVideo) return;
    if (_videos.length >= _maxVideos) {
      _msg('Maximum de $_maxVideos vidéos atteint.');
      return;
    }
    final f = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 3),
    );
    if (f == null || !mounted) return;

    final ext = f.name.split('.').last.toLowerCase();
    if (!{'mp4', 'mov', 'webm', 'm4v'}.contains(ext)) {
      _msg('Format non pris en charge. Utilisez MP4, MOV ou WebM.', color: TlUi.coral);
      return;
    }
    final size = await f.length();
    if (!mounted) return;
    if (size > _maxVideoSize) {
      _msg('Vidéo trop lourde : ${_fmtSize(size)} (max 200 Mo).', color: TlUi.coral);
      return;
    }

    setState(() => _busyVideo = true);
    VideoPlayerController? c;
    try {
      c = VideoPlayerController.file(File(f.path));
      await c.initialize().timeout(const Duration(seconds: 15));
      final d = c.value.duration;
      if (d.inSeconds > _maxVideoSeconds) {
        await c.dispose();
        if (mounted) {
          _msg('Vidéo trop longue (${_fmtDur(d)}). Maximum : 3 minutes.', color: TlUi.coral);
        }
        return;
      }
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _videos.add(_VideoItem(f, size, d, c)));
      HapticFeedback.selectionClick();
      _msg('Vidéo ajoutée (${_fmtDur(d)}).', icon: Icons.videocam_rounded);
    } catch (_) {
      try {
        await c?.dispose();
      } catch (_) {}
      if (mounted) {
        _msg('Vidéo illisible ou format non pris en charge.', color: TlUi.coral);
      }
    } finally {
      if (mounted) setState(() => _busyVideo = false);
    }
  }

  void _removeVideo(int i) {
    if (_loading) return;
    final item = _videos.removeAt(i);
    setState(() {});
    _pendingVideos.add(item);
    final ctl = ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Vidéo retirée.', style: TextStyle(fontSize: 12.5)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'Annuler',
          textColor: _C.gold,
          onPressed: () {
            if (!mounted) return;
            _pendingVideos.remove(item);
            setState(() => _videos.insert(min(i, _videos.length), item));
          },
        ),
      ),
    );
    ctl.closed.then((reason) {
      if (reason != SnackBarClosedReason.action) {
        _pendingVideos.remove(item);
        item.dispose();
      }
    });
  }

  void _videoPreview(_VideoItem item) {
    showDialog(
      context: context,
      builder: (_) => _VideoDialog(item: item),
    );
  }

  // ─────────────────────────── Questionnaire ────────────────────────────────

  Future<void> _openQuestionEditor({_Question? existing, int? index}) async {
    final q = await showModalBottomSheet<_Question>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _QuestionEditor(initial: existing),
    );
    if (q == null || !mounted) return;
    setState(() {
      if (index != null) {
        _questions[index] = q;
      } else {
        _questions.add(q);
      }
    });
    HapticFeedback.selectionClick();
  }

  void _addSuggestion(String text, String type, List<String> options) {
    setState(() => _questions.add(_Question(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          text: text,
          type: type,
          options: options,
          required: true,
        )));
    _msg('Question ajoutée au questionnaire.', icon: Icons.quiz_outlined);
  }

  void _removeQuestion(int i) {
    final q = _questions.removeAt(i);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Question supprimée.', style: TextStyle(fontSize: 12.5)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'Annuler',
          textColor: _C.gold,
          onPressed: () {
            if (!mounted) return;
            setState(() => _questions.insert(min(i, _questions.length), q));
          },
        ),
      ),
    );
  }

  void _moveQuestion(int i, int delta) {
    final j = i + delta;
    if (j < 0 || j >= _questions.length) return;
    setState(() {
      final q = _questions.removeAt(i);
      _questions.insert(j, q);
    });
  }

  // ─────────────────────────── Validation ───────────────────────────────────

  String? _required(String? v, String label, {int min = 3}) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return '$label est obligatoire.';
    if (t.length < min) return 'Minimum $min caractères pour une information utile.';
    return null;
  }

  List<_Check> _checks() {
    final seatsOk = _seatsValue != null;
    final datesOk = _endsOn != null && _endsOn!.isAfter(_startsOn);
    return [
      _Check(_name.text.trim().length >= 3, 'Nom de la campagne', 0),
      _Check(_product.text.trim().length >= 3, 'Produit ou service', 0),
      _Check(_description.text.trim().length >= 20, 'Description détaillée (20 caractères min.)', 0),
      _Check(_objective.text.trim().length >= 10, 'Objectif du test', 0),
      _Check(_country.text.trim().length >= 2, 'Pays', 2),
      _Check(_city.text.trim().length >= 2, 'Ville ou zone géographique', 2),
      if (_venueRequired)
        _Check(_venue.text.trim().length >= 3, 'Lieu du test', 2),
      _Check(seatsOk, 'Nombre de testeurs (1 à 10 000)', 2),
      _Check(_endsOn != null, 'Date de fin du test', 2),
      if (_endsOn != null) _Check(datesOk, 'Date de fin après la date de début', 2),
      _Check(_instructions.text.trim().length >= 10, 'Instructions pour les testeurs', 2),
      if (_needsAmount)
        _Check(_amountValue != null, 'Montant de la récompense', 4),
      if (_rewardType != 'none')
        _Check(_reward.text.trim().length >= 3, 'Détails de la récompense', 4),
      if (_sensitive)
        _Check(_safety.text.trim().length >= 10, 'Informations de sécurité', 5),
      if ((_sensitive || _adultsOnly) && _age.start < 18)
        const _Check(false, 'Âge minimum 18 ans requis pour cette campagne', 3),
      _Check(!_abMismatch, 'Complétez les deux versions A et B', 6),
    ];
  }

  List<_Check> get _issues => _checks().where((c) => !c.ok).toList();

  double _completion() {
    final checks = _checks();
    final done = checks.where((c) => c.ok).length + (_c1 ? 1 : 0) + (_c2 ? 1 : 0) + (_c3 ? 1 : 0);
    return done / (checks.length + 3);
  }

  bool _stepDone(int i) {
    final stepIssues = _issues.where((c) => c.step == i).isEmpty;
    switch (i) {
      case 0:
      case 2:
      case 3:
      case 4:
      case 5:
      case 6:
        return stepIssues;
      case 1:
        return _photos.isNotEmpty || _videos.isNotEmpty;
      case 7:
        return _questions.isNotEmpty;
      case 8:
        return _issues.isEmpty && _consentsOk;
    }
    return false;
  }

  // ─────────────────────────── Publication ──────────────────────────────────

  Map<String, dynamic> _buildData(String uid, String? status) {
    final photosManifest = _photos.map((p) => p.name).toList();
    final videosManifest = _videos
        .map((v) => {'name': v.file.name, 'size': v.size, 'duration_s': v.duration.inSeconds})
        .toList();
    final data = <String, dynamic>{
      'owner_id': uid,
      'name': _name.text.trim(),
      'product': _product.text.trim(),
      'category': _category,
      'description': _description.text.trim(),
      'objective': _objective.text.trim(),
      'instructions': _instructions.text.trim(),
      'test_type': _testType,
      'city': _city.text.trim(),
      'country': _country.text.trim(),
      'seats': _seatsValue ?? 10,
      'starts_on': _startsOn.toIso8601String().split('T').first,
      'ends_on': (_endsOn ?? _startsOn.add(const Duration(days: 14)))
          .toIso8601String().split('T').first,
      'reward': _reward.text.trim(),
      'reward_type': _rewardType,
      'reward_amount': _needsAmount ? (_amountValue ?? 0) : 0,
      'reward_currency': _needsAmount ? _currency : '',
      'safety_info': _safety.text.trim(),
      'adults_only': _adultsOnly,
      'variant_a': _hasAb ? _variantA.text.trim() : '',
      'variant_b': _hasAb ? _variantB.text.trim() : '',
      'variant_a_desc': _hasAb ? _variantADesc.text.trim() : '',
      'variant_b_desc': _hasAb ? _variantBDesc.text.trim() : '',
      'variant_split': _hasAb ? _split : 50,
      'visibility': _visibility,
      'access_code': _visibility == 'invite' ? _accessCode : '',
      'age_min': _age.start.round(),
      'age_max': _age.end.round(),
      'gender': _gender,
      'languages': _langs.toList(),
      'audience_notes': _audienceNotes.text.trim(),
      'remote_channel': _testType == 'remote' ? _channel : '',
      'venue': _venue.text.trim(),
      'company_target': _testType == 'b2b' ? _company.text.trim() : '',
      'questions': _questions.map((q) => q.toMap()).toList(),
      'media': {'photos': photosManifest, 'videos': videosManifest},
    };
    if (status != null) {
      data['status'] = status;
      data['rules_accepted'] = status == 'recruiting';
    }
    return data;
  }

  Future<void> _submit({required bool draft}) async {
    if (_loading) return;
    FocusScope.of(context).unfocus();

    if (draft) {
      if (_name.text.trim().length < 3) {
        _msg('Donnez un nom à la campagne (3 caractères min.) pour enregistrer un brouillon.',
            color: TlUi.coral, icon: Icons.error_outline);
        _go(0);
        return;
      }
    } else {
      final issues = _issues;
      if (issues.isNotEmpty) {
        final first = issues.first;
        _msg('À compléter : ${first.label}', color: TlUi.coral, icon: Icons.error_outline);
        _go(first.step);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _formKeys[first.step]?.currentState?.validate();
        });
        return;
      }
      if (!_consentsOk) {
        setState(() => _consentError = true);
        _msg('Acceptez les trois engagements avant de publier.',
            color: TlUi.coral, icon: Icons.error_outline);
        return;
      }
    }

    final uid = _repo.uid;
    if (uid == null) {
      _msg('Vous devez être connecté pour créer une campagne.', color: TlUi.coral);
      return;
    }

    if (_isEdit) {
      await _submitEdit(uid: uid, draft: draft);
      return;
    }

    setState(() {
      _loading = true;
      _progressValue = null;
      _progressLabel = draft ? 'Enregistrement du brouillon…' : 'Publication de la campagne…';
    });

    String? campaignId;
    int uploaded = 0, failed = 0;

    try {
      campaignId = (await _repo.create(
        _buildData(uid, draft ? 'draft' : 'recruiting'),
      )).toString();

      final total = _photos.length + _videos.length;
      var done = 0;

      for (final photo in _photos) {
        if (mounted) {
          setState(() {
            _progressValue = total == 0 ? null : done / total;
            _progressLabel = 'Envoi des photos · ${done + 1}/$total';
          });
        }
        try {
          await _repo.upload('$campaignId/product', photo);
          uploaded++;
        } catch (e) {
          failed++;
          debugPrint('Erreur chargement ${photo.name}: $e');
        }
        done++;
      }

      for (final video in _videos) {
        if (mounted) {
          setState(() {
            _progressValue = total == 0 ? null : done / total;
            _progressLabel = 'Envoi des vidéos · ${done + 1}/$total';
          });
        }
        try {
          await _repo.upload('$campaignId/video', video.file);
          uploaded++;
        } catch (e) {
          failed++;
          debugPrint('Erreur chargement ${video.file.name}: $e');
        }
        done++;
      }

      if (!mounted) return;
      setState(() {
        _progressValue = null;
        _progressLabel = 'Finalisation…';
      });

      await _resultDialog(
        id: campaignId,
        draft: draft,
        uploaded: uploaded,
        failed: failed,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      if (campaignId != null) {
        _msg('Campagne créée, mais une erreur est survenue : $e', color: TlUi.coral);
      } else {
        _msg('Erreur lors de la création : $e', color: TlUi.coral);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitEdit({required String uid, required bool draft}) async {
    setState(() {
      _loading = true;
      _progressValue = null;
      _progressLabel = draft ? 'Enregistrement du brouillon…' : 'Mise à jour…';
    });

    try {
      final targetStatus = draft
          ? 'draft'
          : (const {'draft', 'rejected', 'pending_review'}.contains(_currentStatus)
              ? 'recruiting'
              : _currentStatus);

      final payload = _buildData(uid, targetStatus);
      payload.remove('owner_id');

      final existingPhotos =
          ((_existingMedia['photos'] as List?) ?? const [])
              .map((e) => e.toString()).toList();
      final existingVideos = (_existingMedia['videos'] as List?) ?? const [];

      payload['media'] = {
        'photos': [...existingPhotos, ..._photos.map((p) => p.name).toList()],
        'videos': [
          ...existingVideos,
          ..._videos.map((v) => {
                'name': v.file.name,
                'size': v.size,
                'duration_s': v.duration.inSeconds,
              }),
        ],
      };

      await Supabase.instance.client
          .from('test_lab_campaigns')
          .update(payload)
          .eq('id', widget.campaignId!);

      final total = _photos.length + _videos.length;
      var done = 0;
      for (final photo in _photos) {
        if (mounted) {
          setState(() {
            _progressValue = total == 0 ? null : done / total;
            _progressLabel = 'Envoi des photos · ${done + 1}/$total';
          });
        }
        try {
          await _repo.upload('${widget.campaignId}/product', photo);
        } catch (e) {
          debugPrint('Erreur upload ${photo.name}: $e');
        }
        done++;
      }
      for (final video in _videos) {
        if (mounted) {
          setState(() {
            _progressValue = total == 0 ? null : done / total;
            _progressLabel = 'Envoi des vidéos · ${done + 1}/$total';
          });
        }
        try {
          await _repo.upload('${widget.campaignId}/video', video.file);
        } catch (e) {
          debugPrint('Erreur upload ${video.file.name}: $e');
        }
        done++;
      }

      if (!mounted) return;
      await _resultDialog(
        id: widget.campaignId!,
        draft: draft,
        uploaded: _photos.length + _videos.length,
        failed: 0,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _msg('Erreur lors de la mise à jour : $e', color: TlUi.coral);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resultDialog({
    required String id,
    required bool draft,
    required int uploaded,
    required int failed,
  }) {
    final partial = failed > 0;
    final color = draft ? _C.steel : (partial ? _C.amber : _C.teal);
    final icon = draft
        ? Icons.bookmark_added_outlined
        : (partial ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded);
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 550),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 74, height: 74,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: color.withOpacity(0.4), width: 2),
                  ),
                  child: Icon(icon, color: color, size: 38),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                draft
                    ? (_isEdit ? 'Modifications enregistrées (brouillon)' : 'Brouillon enregistré')
                    : (_isEdit ? 'Campagne mise à jour' : 'Campagne publiée !'),
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: TlUi.ink),
              ),
              const SizedBox(height: 7),
              Text(
                draft
                    ? 'Retrouvez cette campagne dans vos brouillons pour la compléter et la publier.'
                    : partial
                        ? '$uploaded média(s) chargé(s), $failed échec(s). Vous pourrez ajouter les médias manquants depuis la campagne.'
                        : 'Votre campagne est visible des testeurs. $uploaded média(s) chargé(s).',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.55, color: TlUi.soft),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8, runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _statPill(Icons.photo_library_outlined, '${_photos.length} photo(s)'),
                  _statPill(Icons.videocam_outlined, '${_videos.length} vidéo(s)'),
                  _statPill(Icons.quiz_outlined, '${_questions.length} question(s)'),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Réf. ${id.substring(0, min(8, id.length))}',
                style: const TextStyle(
                    fontSize: 10.5, color: TlUi.soft, letterSpacing: 0.6),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.navy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Terminer',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _C.tile,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TlUi.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _C.steel),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w700, color: TlUi.ink)),
        ],
      ),
    );
  }

  // ─────────────────────────── Build racine ─────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loadingExisting) {
      return Scaffold(
        backgroundColor: TlUi.bg,
        appBar: AppBar(
          backgroundColor: TlUi.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 52,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: TlUi.ink),
          ),
          title: const Text('Chargement…',
              style: TextStyle(color: TlUi.ink, fontSize: 17, fontWeight: FontWeight.w800)),
        ),
        body: const Center(child: CircularProgressIndicator(color: _C.navy)),
      );
    }

    return PopScope(
      canPop: !_loading && !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_loading) _confirmDiscard();
      },
      child: Scaffold(
        backgroundColor: TlUi.bg,
        appBar: AppBar(
          backgroundColor: TlUi.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 52,
          leading: IconButton(
            onPressed: _loading ? null : _confirmDiscard,
            icon: const Icon(Icons.arrow_back_rounded, color: TlUi.ink),
          ),
          title: Text(
            _isEdit ? 'Modifier la campagne' : 'Nouvelle campagne',
            style: const TextStyle(color: TlUi.ink, fontSize: 17, fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: 'Enregistrer comme brouillon',
              onPressed: _loading ? null : () => _submit(draft: true),
              icon: const Icon(Icons.bookmark_add_outlined, color: _C.steel, size: 22),
            ),
            IconButton(
              tooltip: 'Aide',
              onPressed: _helpSheet,
              icon: const Icon(Icons.help_outline_rounded, color: _C.steel, size: 22),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            _hero(),
            _chipsRow(),
            Expanded(child: _stepBody()),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── En-tête ──────────────────────────────────────

  Widget _hero() {
    final meta = _steps[_step];
    final pct = _completion();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_C.navyDeep, Color(0xFF28618D)],
        ),
        boxShadow: [
          BoxShadow(
            color: _C.navy.withOpacity(0.18),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30, top: -40,
            child: Container(
              width: 130, height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.05),
              ),
            ),
          ),
          Positioned(
            left: -20, bottom: -50,
            child: Container(
              width: 100, height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _C.gold.withOpacity(0.08),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.biotech_outlined, color: _C.gold, size: 16),
                            SizedBox(width: 6),
                            Text('SONA TEST LAB',
                                style: TextStyle(
                                    color: _C.gold,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.6)),
                          ],
                        ),
                        const SizedBox(height: 9),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          child: Text(
                            meta.title,
                            key: ValueKey(_step),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                height: 1.2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Étape ${_step + 1}/${_steps.length} · ${meta.subtitle}',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.72),
                              fontSize: 11,
                              height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: pct),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => SizedBox(
                      width: 72, height: 72,
                      child: CustomPaint(
                        painter: _RingPainter(v),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${(v * 100).round()}%',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800)),
                              Text('prêt',
                                  style: TextStyle(
                                      color: Colors.white.withOpacity(0.6),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 7, runSpacing: 7,
                children: [
                  _heroPill(Icons.photo_library_outlined, '${_photos.length} photo(s)'),
                  _heroPill(Icons.videocam_outlined, '${_videos.length} vidéo(s)'),
                  _heroPill(Icons.quiz_outlined, '${_questions.length} question(s)'),
                  if (_hasAb) _heroPill(Icons.compare_arrows_rounded, 'A/B actif'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _C.gold),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _chipsRow() {
    return SizedBox(
      height: 56,
      child: Scrollbar(
        controller: _chipScroll,
        thickness: 4,
        radius: const Radius.circular(4),
        child: ListView.separated(
          controller: _chipScroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          itemCount: _steps.length,
          separatorBuilder: (_, __) => const SizedBox(width: 7),
          itemBuilder: (_, i) {
            final meta = _steps[i];
            final selected = i == _step;
            final done = _stepDone(i);
            return InkWell(
              key: _chipKeys[i],
              onTap: _loading ? null : () => _go(i),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? _C.navy : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected
                        ? _C.navy
                        : done
                            ? TlUi.mint.withOpacity(0.6)
                            : TlUi.line,
                    width: selected ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18, height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done
                            ? TlUi.mint
                            : selected
                                ? Colors.white.withOpacity(0.18)
                                : _C.tile,
                      ),
                      child: done
                          ? const Icon(Icons.check_rounded, size: 12, color: Colors.white)
                          : Text('${i + 1}',
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : _C.steel)),
                    ),
                    const SizedBox(width: 6),
                    Text(meta.short,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : TlUi.ink)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ─────────────────────────── Corps d’étape ────────────────────────────────

  ScrollController _scrollFor(int i) =>
      _scrolls.putIfAbsent(i, () => ScrollController());

  Widget _stepBody() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => SlideTransition(
        position: Tween(
          begin: Offset(0.07 * _slideDir, 0),
          end: Offset.zero,
        ).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, if (current != null) current],
      ),
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _buildStep(_step),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(int i) {
    final children = switch (i) {
      0 => _stepInfos(),
      1 => _stepMedia(),
      2 => _stepOrganisation(),
      3 => _stepAudience(),
      4 => _stepReward(),
      5 => _stepSafety(),
      6 => _stepAb(),
      7 => _stepQuestions(),
      _ => _stepRecap(),
    };

    final list = Scrollbar(
      controller: _scrollFor(i),
      thickness: 6,
      radius: const Radius.circular(8),
      child: ListView(
        controller: _scrollFor(i),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 26),
        children: [
          for (var k = 0; k < children.length; k++) _reveal(k, children[k]),
        ],
      ),
    );

    final key = _formKeys[i];
    if (key == null) return list;
    return Form(
      key: key,
      autovalidateMode: AutovalidateMode.onUnfocus,
      child: list,
    );
  }

  Widget _reveal(int i, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + i * 70),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c),
      ),
      child: child,
    );
  }

  // ── Étape 0 : Présentation ──

  List<Widget> _stepInfos() => [
        _card(children: [
          _label('Nom de la campagne *'),
          _input(_name, 'Ex. Test de lancement de mon nouveau jus',
              icon: Icons.campaign_outlined,
              maxLength: 90,
              validator: (v) => _required(v, 'Le nom de la campagne')),
          _label('Produit ou service *'),
          _input(_product, 'Ex. Jus naturel à base de mangue',
              icon: Icons.inventory_2_outlined,
              maxLength: 80,
              validator: (v) => _required(v, 'Le produit ou service')),
          _label('Catégorie *'),
          const SizedBox(height: 2),
          _categoryChips(),
          _label('Description du produit ou service *'),
          _input(_description,
              'Décrivez votre produit, ses caractéristiques, son fonctionnement et ce qui le rend intéressant…',
              icon: Icons.description_outlined,
              lines: 5, maxLength: 1500, showCounter: true,
              validator: (v) => _required(v, 'La description', min: 20)),
          _label('Objectif du test *'),
          _input(_objective,
              'Quelles informations souhaitez-vous obtenir auprès des testeurs ?',
              icon: Icons.track_changes_outlined,
              lines: 3, maxLength: 800, showCounter: true,
              validator: (v) => _required(v, 'L’objectif du test', min: 10)),
        ]),
      ];

  Widget _categoryChips() {
    return Wrap(
      spacing: 8, runSpacing: 8,
      children: tlCategories.entries.map((e) {
        final selected = e.key == _category;
        final sensitive = tlSensitive.contains(e.key);
        final icon = _categoryIcons[e.key] ?? Icons.category_outlined;
        return InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _category = e.key);
          },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? _C.navy : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: selected ? _C.navy : TlUi.line, width: selected ? 1.4 : 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: selected ? _C.gold : _C.steel),
                const SizedBox(width: 6),
                Text(e.value,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : TlUi.ink)),
                if (sensitive) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.shield_outlined,
                      size: 12, color: selected ? _C.gold : _C.amber),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Étape 1 : Médias ──

  List<Widget> _stepMedia() => [
        _card(children: [
          Row(
            children: [
              const Icon(Icons.photo_library_outlined, color: _C.violet, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Photos du produit',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800, color: TlUi.ink)),
              ),
              _countBadge('${_photos.length}/$_maxPhotos', _C.violet),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'La première photo devient la photo principale de la campagne. Touchez une photo pour la zoomer, la déplacer ou la définir comme principale.',
            style: TextStyle(color: TlUi.soft, fontSize: 11.5, height: 1.5),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10, runSpacing: 10,
            children: [
              for (var i = 0; i < _photos.length; i++) _photoTile(i),
              if (_photos.length < _maxPhotos) _addPhotoTile(),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _smallButton(Icons.photo_library_outlined, 'Galerie',
                    _loading ? null : _pickPhotos),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _smallButton(Icons.photo_camera_outlined, 'Appareil photo',
                    _loading ? null : _takePhoto),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('JPG, PNG, WEBP, HEIC · 50 Mo max par photo',
              style: TextStyle(color: TlUi.soft, fontSize: 10.5)),
        ]),
        const SizedBox(height: 14),
        _card(children: [
          Row(
            children: [
              const Icon(Icons.videocam_outlined, color: _C.teal, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Vidéos de démonstration',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800, color: TlUi.ink)),
              ),
              _countBadge('${_videos.length}/$_maxVideos', _C.teal),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Une courte vidéo montre le produit en action : utilisation, texture, résultat. Les testeurs s’engagent bien plus.',
            style: TextStyle(color: TlUi.soft, fontSize: 11.5, height: 1.5),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _videos.length; i++) _videoCard(i),
          if (_videos.length < _maxVideos)
            InkWell(
              onTap: (_loading || _busyVideo) ? null : _addVideo,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: _C.tile,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFCBD7E5)),
                ),
                child: _busyVideo
                    ? const Center(
                        child: SizedBox(
                          width: 22, height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: _C.teal),
                        ),
                      )
                    : const Column(
                        children: [
                          Icon(Icons.video_call_outlined, color: _C.teal, size: 26),
                          SizedBox(height: 5),
                          Text('Ajouter une vidéo',
                              style: TextStyle(
                                  color: _C.teal,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
              ),
            ),
          const SizedBox(height: 8),
          const Text('MP4, MOV, WebM · 200 Mo max · 3 minutes max par vidéo',
              style: TextStyle(color: TlUi.soft, fontSize: 10.5)),
        ]),
        const SizedBox(height: 14),
        _infoCard(Icons.lightbulb_outline_rounded, 'Conseils médias',
            '• Photographiez le produit réel, sur fond neutre et bien éclairé.\n'
            '• Montrez l’emballage, l’étiquette et le produit en usage.\n'
            '• Vidéo courte et stable : 30 à 90 secondes suffisent.\n'
            '• Aucune image trompeuse : elle fausse les retours des testeurs.'),
      ];

  Widget _countBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(text,
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
    );
  }

  Widget _photoTile(int i) {
    final photo = _photos[i];
    return Stack(
      children: [
        GestureDetector(
          onTap: () => _photoPreview(i),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Image.file(
              File(photo.path),
              width: 96, height: 96, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 96, height: 96,
                color: _C.tile,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
        ),
        Positioned(
          left: 4, bottom: 4,
          child: GestureDetector(
            onTap: () => _makePrimary(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: i == 0 ? _C.goldDeep : Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(i == 0 ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 11, color: Colors.white),
                  const SizedBox(width: 3),
                  Text(i == 0 ? 'Principale' : '${i + 1}',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
        if (!_loading)
          Positioned(
            right: 3, top: 3,
            child: GestureDetector(
              onTap: () => _removePhoto(i),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                    color: Colors.black87, shape: BoxShape.circle),
                child: const Icon(Icons.close, color: Colors.white, size: 14),
              ),
            ),
          ),
      ],
    );
  }

  Widget _addPhotoTile() {
    return GestureDetector(
      onTap: _loading ? null : _pickPhotos,
      child: Container(
        width: 96, height: 96,
        decoration: BoxDecoration(
          color: _C.tile,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFFCBD7E5)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined, color: _C.steel, size: 27),
            SizedBox(height: 5),
            Text('Ajouter',
                style: TextStyle(
                    color: _C.steel, fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _videoCard(int i) {
    final v = _videos[i];
    final c = v.controller;
    final ready = c != null && c.value.isInitialized;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: _C.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TlUi.line),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _videoPreview(v),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 118, height: 70,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (ready)
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: c.value.size.width == 0 ? 16 : c.value.size.width,
                          height: c.value.size.height == 0 ? 9 : c.value.size.height,
                          child: VideoPlayer(c),
                        ),
                      )
                    else
                      Container(color: _C.navyDeep),
                    Container(color: Colors.black.withOpacity(0.22)),
                    const Center(
                      child: Icon(Icons.play_circle_fill_rounded,
                          color: Colors.white, size: 30),
                    ),
                    Positioned(
                      right: 4, bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(_fmtDur(v.duration),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: TlUi.ink)),
                const SizedBox(height: 3),
                Text('${_fmtSize(v.size)} · ${_fmtDur(v.duration)}',
                    style: const TextStyle(fontSize: 10.5, color: TlUi.soft)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _miniAction(Icons.play_arrow_rounded, 'Lire', () => _videoPreview(v)),
                    const SizedBox(width: 8),
                    _miniAction(Icons.delete_outline_rounded, 'Retirer',
                        _loading ? null : () => _removeVideo(i),
                        color: TlUi.coral),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniAction(IconData icon, String label, VoidCallback? onTap, {Color? color}) {
    final c = color ?? _C.steel;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: c.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c)),
          ],
        ),
      ),
    );
  }

  // ── Étape 2 : Organisation ──

  List<Widget> _stepOrganisation() => [
        _card(children: [
          _label('Type de test *'),
          _typeGrid(),
          const SizedBox(height: 8),
          _infoLine(Icons.info_outline_rounded, _typeDesc(_testType)),
          if (_testType == 'remote') ...[
            _label('Canal du test à distance *'),
            _dropdown(
              value: _channel,
              items: _channels,
              icon: Icons.forum_outlined,
              onChanged: (v) {
                if (v != null) setState(() => _channel = v);
              },
            ),
          ],
          if (_testType == 'b2b') ...[
            _label('Entreprises ou profils visés (facultatif)'),
            _input(_company, 'Ex. Restaurants, pharmacies, PME agroalimentaires…',
                icon: Icons.business_center_outlined, maxLength: 120),
          ],
          if (_venueRequired || _testType == 'at_home') ...[
            _label(_venueRequired
                ? 'Lieu du test (adresse ou point de rendez-vous) *'
                : 'Zone de livraison / rendez-vous (facultatif)'),
            _input(_venue, 'Ex. Marché central de Kinshasa, Gombe…',
                icon: Icons.place_outlined,
                maxLength: 160,
                validator: (v) =>
                    _venueRequired ? _required(v, 'Le lieu du test') : null),
          ],
          _label('Pays *'),
          _input(_country, 'Ex. République démocratique du Congo',
              icon: Icons.public_outlined,
              validator: (v) => _required(v, 'Le pays', min: 2)),
          _label(_testType == 'remote' || _testType == 'concept_price'
              ? 'Ville ou zone de ciblage *'
              : 'Ville ou zone géographique *'),
          _input(_city, 'Ex. Kinshasa, Lubumbashi, Dar es Salaam…',
              icon: Icons.location_on_outlined,
              validator: (v) => _required(v, 'La ville', min: 2)),
          _label('Nombre de testeurs recherchés *'),
          _seatsField(),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7, runSpacing: 7,
            children: [5, 10, 25, 50, 100].map((n) {
              final selected = _seats.text.trim() == '$n';
              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _seats.text = '$n';
                },
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? _C.teal : _C.tile,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? _C.teal : TlUi.line),
                  ),
                  child: Text('$n',
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : _C.steel)),
                ),
              );
            }).toList(),
          ),
          _label('Calendrier du test *'),
          LayoutBuilder(builder: (_, box) {
            final wide = box.maxWidth > 480;
            final start = _dateTile('Début', _fmtDate(_startsOn), _pickStart, true);
            final end = _dateTile(
                'Fin', _endsOn == null ? 'Choisir une date' : _fmtDate(_endsOn!),
                _pickEnd, _endsOn != null);
            return wide
                ? Row(children: [
                    Expanded(child: start),
                    const SizedBox(width: 10),
                    Expanded(child: end),
                  ])
                : Column(children: [start, const SizedBox(height: 8), end]);
          }),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7, runSpacing: 7,
            children: [7, 14, 30, 60].map((d) {
              final selected = _endsOn != null &&
                  _endsOn!.difference(_startsOn).inDays == d;
              return InkWell(
                onTap: () => _setDuration(d),
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? _C.navy : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? _C.navy : TlUi.line),
                  ),
                  child: Text('$d jours',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : _C.steel)),
                ),
              );
            }).toList(),
          ),
          if (_endsOn != null)
            _statusLine(
              'Durée du test : ${_endsOn!.difference(_startsOn).inDays} jour(s)',
              _endsOn!.isAfter(_startsOn) ? TlUi.mint : TlUi.coral,
              _endsOn!.isAfter(_startsOn)
                  ? Icons.timelapse_rounded
                  : Icons.error_outline,
            ),
          _label('Instructions pour les testeurs *'),
          _input(_instructions,
              'Expliquez les étapes à suivre, les conditions du test et les éléments à observer…',
              icon: Icons.assignment_outlined,
              lines: 4, maxLength: 1200, showCounter: true,
              validator: (v) => _required(v, 'Les instructions', min: 10)),
        ]),
      ];

  Widget _typeGrid() {
    return LayoutBuilder(builder: (_, box) {
      final cols = box.maxWidth > 560 ? 3 : 2;
      final w = (box.maxWidth - 10 * (cols - 1)) / cols;
      return Wrap(
        spacing: 10, runSpacing: 10,
        children: tlTypes.entries.map((e) {
          final selected = e.key == _testType;
          final icon = _typeIcons[e.key] ?? Icons.science_outlined;
          return InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _testType = e.key);
            },
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              width: w,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: selected ? _C.teal.withOpacity(0.07) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: selected ? _C.teal : TlUi.line, width: selected ? 1.6 : 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 18, color: selected ? _C.teal : _C.steel),
                      const Spacer(),
                      AnimatedOpacity(
                        opacity: selected ? 1 : 0,
                        duration: const Duration(milliseconds: 150),
                        child: const Icon(Icons.check_circle_rounded,
                            size: 16, color: _C.teal),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(e.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: selected ? _C.teal : TlUi.ink)),
                  const SizedBox(height: 3),
                  Text(_typeDesc(e.key),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 9.5, height: 1.35, color: TlUi.soft)),
                ],
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _seatsField() {
    return Container(
      decoration: BoxDecoration(
        color: _C.field,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: TlUi.line),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              final n = (_seatsValue ?? 10) - 1;
              _seats.text = '${max(1, n)}';
            },
            icon: const Icon(Icons.remove_circle_outline_rounded, color: _C.steel),
          ),
          Expanded(
            child: TextFormField(
              controller: _seats,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 5,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: TlUi.ink),
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
                hintText: '10',
                hintStyle: TextStyle(color: TlUi.soft),
              ),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null || n < 1 || n > 10000) {
                  return 'Choisissez un nombre entre 1 et 10 000.';
                }
                return null;
              },
            ),
          ),
          IconButton(
            onPressed: () {
              final n = (_seatsValue ?? 10) + 1;
              _seats.text = '${min(10000, n)}';
            },
            icon: const Icon(Icons.add_circle_outline_rounded, color: _C.steel),
          ),
        ],
      ),
    );
  }

  Widget _dateTile(String label, String value, VoidCallback onTap, bool filled) {
    return InkWell(
      onTap: _loading ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: _C.field,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: filled ? _C.steel.withOpacity(0.5) : TlUi.line),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_month_outlined,
                color: filled ? _C.steel : TlUi.soft, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: TlUi.soft,
                          letterSpacing: 0.5)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: filled ? TlUi.ink : TlUi.soft)),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: TlUi.soft, size: 20),
          ],
        ),
      ),
    );
  }

  // ── Étape 3 : Audience ──

  List<Widget> _stepAudience() => [
        _card(children: [
          _label('Visibilité de la campagne *'),
          Row(
            children: [
              Expanded(child: _visibilityCard('public', Icons.public_rounded,
                  'Publique', 'Visible par tous les testeurs')),
              const SizedBox(width: 10),
              Expanded(child: _visibilityCard('invite', Icons.lock_outline_rounded,
                  'Sur invitation', 'Accessible avec un code')),
            ],
          ),
          if (_visibility == 'invite') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: _C.navy.withOpacity(0.05),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _C.navy.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.vpn_key_outlined, color: _C.navy, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Code d’accès',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: TlUi.soft)),
                        Text(_accessCode,
                            style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: _C.navy,
                                letterSpacing: 3)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Régénérer',
                    onPressed: () => setState(() => _accessCode = _genCode()),
                    icon: const Icon(Icons.refresh_rounded, color: _C.steel, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Copier',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _accessCode));
                      _msg('Code copié dans le presse-papiers.', icon: Icons.copy_rounded);
                    },
                    icon: const Icon(Icons.copy_rounded, color: _C.steel, size: 18),
                  ),
                ],
              ),
            ),
          ],
          _label('Tranche d’âge'),
          Row(
            children: [
              const Icon(Icons.cake_outlined, size: 17, color: TlUi.soft),
              const SizedBox(width: 8),
              Text(
                '${_age.start.round()} – ${_age.end >= 70 ? '70+' : _age.end.round()} ans',
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: _C.navy),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _C.navy,
              inactiveTrackColor: _C.navy.withOpacity(0.12),
              overlayColor: _C.gold.withOpacity(0.2),
              rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 9),
            ),
            child: RangeSlider(
              values: _age,
              min: 16, max: 70, divisions: 54,
              labels: RangeLabels('${_age.start.round()} ans',
                  _age.end >= 70 ? '70+ ans' : '${_age.end.round()} ans'),
              onChanged: (v) => setState(() => _age = v),
            ),
          ),
          if ((_sensitive || _adultsOnly) && _age.start < 18)
            _statusLine('Âge minimum 18 ans requis pour cette campagne.',
                TlUi.coral, Icons.error_outline),
          _label('Genre ciblé'),
          _segmented(
            {'all': 'Tous', 'female': 'Femmes', 'male': 'Hommes'},
            _gender,
            (v) => setState(() => _gender = v),
          ),
          _label('Langues des testeurs'),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _languages.map((l) {
              final selected = _langs.contains(l);
              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (selected) {
                      if (_langs.length > 1) _langs.remove(l);
                    } else {
                      _langs.add(l);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: selected ? _C.blue : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? _C.blue : TlUi.line),
                  ),
                  child: Text(l,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : TlUi.ink)),
                ),
              );
            }).toList(),
          ),
          _label('Profil ou critères particuliers (facultatif)'),
          _input(_audienceNotes,
              'Ex. Parents d’enfants, sportifs, propriétaires de smartphone, commerçants…',
              icon: Icons.person_search_outlined,
              lines: 2, maxLength: 300),
        ]),
      ];

  Widget _visibilityCard(String value, IconData icon, String title, String sub) {
    final selected = _visibility == value;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _visibility = value);
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? _C.navy.withOpacity(0.06) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? _C.navy : TlUi.line, width: selected ? 1.6 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: selected ? _C.navy : _C.steel),
            const SizedBox(height: 7),
            Text(title,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected ? _C.navy : TlUi.ink)),
            const SizedBox(height: 2),
            Text(sub,
                style: const TextStyle(fontSize: 9.5, height: 1.35, color: TlUi.soft)),
          ],
        ),
      ),
    );
  }

  Widget _segmented(Map<String, String> items, String value, ValueChanged<String> onTap) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _C.tile,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: TlUi.line),
      ),
      child: Row(
        children: items.entries.map((e) {
          final selected = e.key == value;
          return Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap(e.key);
              },
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? _C.navy : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(e.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : _C.steel)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Étape 4 : Récompenses ──

  List<Widget> _stepReward() => [
        _card(children: [
          _label('Type de récompense'),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _rewardTypes.entries.map((e) {
              final selected = e.key == _rewardType;
              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _rewardType = e.key);
                },
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? _C.goldDeep : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: selected ? _C.goldDeep : TlUi.line,
                        width: selected ? 1.4 : 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_rewardIcons[e.key] ?? Icons.redeem,
                          size: 14, color: selected ? Colors.white : _C.steel),
                      const SizedBox(width: 6),
                      Text(e.value,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : TlUi.ink)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          if (_needsAmount) ...[
            _label('Montant par testeur *'),
            LayoutBuilder(builder: (_, box) {
              final wide = box.maxWidth > 440;
              final amount = _input(_amount, 'Ex. 5000',
                  icon: Icons.payments_outlined,
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    if (!_needsAmount) return null;
                    final n = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                    if (n == null || n <= 0) return 'Indiquez un montant valide.';
                    return null;
                  });
              final currency = _dropdown(
                value: _currency,
                items: _currencies,
                icon: Icons.currency_exchange_rounded,
                onChanged: (v) {
                  if (v != null) setState(() => _currency = v);
                },
              );
              return wide
                  ? Row(children: [
                      Expanded(child: amount),
                      const SizedBox(width: 10),
                      Expanded(child: currency),
                    ])
                  : Column(children: [amount, const SizedBox(height: 8), currency]);
            }),
          ],
          _label(_rewardType == 'none'
              ? 'Récompense proposée (facultatif)'
              : 'Détails de la récompense *'),
          _input(_reward,
              'Ex. Échantillon gratuit, bon d’achat, indemnité de transport…',
              icon: Icons.card_giftcard_outlined,
              lines: 2, maxLength: 300, showCounter: true,
              validator: (v) => _rewardType != 'none'
                  ? _required(v, 'La description de la récompense')
                  : null),
          _infoLine(Icons.verified_user_outlined,
              'La récompense ne doit jamais dépendre d’un avis positif. Les testeurs doivent pouvoir donner un retour honnête.'),
        ]),
      ];

  // ── Étape 5 : Sécurité ──

  List<Widget> _stepSafety() => [
        _card(children: [
          if (_sensitive)
            _safetyWarning()
          else
            _infoLine(Icons.shield_outlined,
                'Renseignez les précautions particulières si votre produit présente des conditions d’utilisation spécifiques.'),
          const SizedBox(height: 6),
          SwitchListTile(
            value: _adultsOnly,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() {
                _adultsOnly = v;
                if (v && _age.start < 18) {
                  _age = RangeValues(18, max(18, _age.end));
                }
              });
            },
            activeColor: _C.navy,
            contentPadding: EdgeInsets.zero,
            title: const Text('Produit réservé aux adultes (18+)',
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700, color: TlUi.ink)),
            subtitle: const Text('L’âge minimum de l’audience sera fixé à 18 ans.',
                style: TextStyle(fontSize: 10.5, color: TlUi.soft)),
          ),
          _label(_sensitive
              ? 'Informations de sécurité *'
              : 'Informations de sécurité (facultatif)'),
          Wrap(
            spacing: 7, runSpacing: 7,
            children: [
              'Allergènes : ',
              'Conservation : ',
              'N° de lot : ',
              'Date de péremption : ',
              'Précautions : ',
            ].map((t) {
              return InkWell(
                onTap: () {
                  final txt = _safety.text;
                  _safety.text = txt.isEmpty
                      ? t
                      : '${txt.trimRight()}\n$t';
                  _safety.selection =
                      TextSelection.collapsed(offset: _safety.text.length);
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _C.amberBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _C.amberLine),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_rounded, size: 12, color: _C.amber),
                      const SizedBox(width: 3),
                      Text(t.trim(),
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _C.amberInk)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          _input(_safety,
              'Ingrédients, allergènes, traçabilité, lot, conservation, date de péremption, précautions et éventuelles restrictions…',
              icon: Icons.health_and_safety_outlined,
              lines: 5, maxLength: 1200, showCounter: true,
              validator: (v) {
                if (_sensitive && (v == null || v.trim().length < 10)) {
                  return 'Ajoutez les informations de sécurité nécessaires.';
                }
                return null;
              }),
        ]),
      ];

  Widget _safetyWarning() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _C.amberBg,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _C.amberLine),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.health_and_safety_outlined, color: Color(0xFF9A7026), size: 21),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Cette catégorie nécessite une attention particulière. Indiquez les ingrédients, allergènes, conditions de conservation, numéro de lot et date de péremption lorsque cela est applicable. Les produits dangereux ou non conformes ne doivent pas être testés.',
              style: TextStyle(color: _C.amberInk, fontSize: 11.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // ── Étape 6 : A/B ──

  List<Widget> _stepAb() => [
        _card(children: [
          _infoLine(Icons.compare_arrows_rounded,
              'Comparez deux versions pour identifier celle qui répond le mieux aux attentes des utilisateurs. Étape facultative.'),
          _variantCard('A', _C.steel, _variantA, _variantADesc,
              'Ex. Jus mangue classique'),
          const SizedBox(height: 12),
          _variantCard('B', _C.violet, _variantB, _variantBDesc,
              'Ex. Jus mangue avec moins de sucre'),
          if (_abMismatch)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Pour activer le test A/B, renseignez les deux versions.',
                style: TextStyle(color: TlUi.coral, fontSize: 12),
              ),
            ),
          if (_hasAb) ...[
            const SizedBox(height: 14),
            _label('Répartition des testeurs'),
            LayoutBuilder(builder: (_, box) {
              final w = box.maxWidth;
              return ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  height: 28,
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: w * _split / 100,
                        color: _C.steel,
                        alignment: Alignment.center,
                        child: Text('A · $_split%',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800)),
                      ),
                      Expanded(
                        child: Container(
                          color: _C.violet,
                          alignment: Alignment.center,
                          child: Text('B · ${100 - _split}%',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: _C.steel,
                inactiveTrackColor: _C.violet.withOpacity(0.3),
                overlayColor: _C.gold.withOpacity(0.2),
              ),
              child: Slider(
                value: _split.toDouble(),
                min: 10, max: 90, divisions: 16,
                label: 'A $_split% · B ${100 - _split}%',
                onChanged: (v) => setState(() => _split = v.round()),
              ),
            ),
            _statusLine('Comparaison A/B configurée', TlUi.mint,
                Icons.check_circle_outline),
          ],
        ]),
      ];

  Widget _variantCard(String letter, Color color, TextEditingController name,
      TextEditingController desc, String hint) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26, height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Text(letter,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 9),
              Text('Version $letter (facultatif)',
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
          const SizedBox(height: 10),
          _input(name, hint, maxLength: 100),
          const SizedBox(height: 8),
          _input(desc, 'Ce qui distingue cette version (facultatif)',
              lines: 2, maxLength: 300),
        ],
      ),
    );
  }

  // ── Étape 7 : Questionnaire ──

  List<Widget> _stepQuestions() => [
        _card(children: [
          Row(
            children: [
              const Icon(Icons.quiz_outlined, color: _C.teal, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Questions posées aux testeurs',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800, color: TlUi.ink)),
              ),
              _countBadge('${_questions.length}', _C.teal),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Structurez les retours : notes, choix, oui/non ou texte libre. Les réponses alimentent directement vos statistiques de campagne.',
            style: TextStyle(color: TlUi.soft, fontSize: 11.5, height: 1.5),
          ),
          const SizedBox(height: 12),
          const Text('Suggestions rapides',
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w800, color: _C.steel)),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7, runSpacing: 7,
            children: [
              _suggestionChip('Note de satisfaction', 'rating', const []),
              _suggestionChip('Recommanderiez-vous ce produit ?', 'yesno', const []),
              _suggestionChip('Qu’amélioreriez-vous en priorité ?', 'text', const []),
              _suggestionChip('Le prix vous semble-t-il juste ?', 'single',
                  const ['Trop bas', 'Juste', 'Trop élevé']),
            ],
          ),
          const SizedBox(height: 14),
          if (_questions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 26),
              decoration: BoxDecoration(
                color: _C.field,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: TlUi.line),
              ),
              child: const Column(
                children: [
                  Icon(Icons.forum_outlined, size: 34, color: TlUi.soft),
                  SizedBox(height: 8),
                  Text('Aucune question pour le moment',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700, color: TlUi.soft)),
                  SizedBox(height: 3),
                  Text('Ajoutez une suggestion ou créez votre propre question.',
                      style: TextStyle(fontSize: 10.5, color: TlUi.soft)),
                ],
              ),
            ),
          for (var i = 0; i < _questions.length; i++) _questionCard(i),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => _openQuestionEditor(),
              style: OutlinedButton.styleFrom(
                foregroundColor: _C.teal,
                side: const BorderSide(color: _C.teal, width: 1.3),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('Ajouter une question',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
            ),
          ),
        ]),
      ];

  Widget _suggestionChip(String text, String type, List<String> options) {
    final meta = _qTypes[type]!;
    return InkWell(
      onTap: () => _addSuggestion(text, type, options),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: (meta['color'] as Color).withOpacity(0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: (meta['color'] as Color).withOpacity(0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(meta['icon'] as IconData, size: 13, color: meta['color'] as Color),
            const SizedBox(width: 5),
            Text(text,
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: meta['color'] as Color)),
          ],
        ),
      ),
    );
  }

  Widget _questionCard(int i) {
    final q = _questions[i];
    final meta = _qTypes[q.type] ?? _qTypes['text']!;
    final color = meta['color'] as Color;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TlUi.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26, height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${i + 1}',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800, color: color)),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(q.text,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: TlUi.ink,
                        height: 1.35)),
              ),
              if (q.required)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: TlUi.coral.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('Requise',
                      style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          color: TlUi.coral)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(meta['icon'] as IconData, size: 13, color: color),
              const SizedBox(width: 4),
              Text(meta['label'] as String,
                  style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: color)),
              const Spacer(),
              _iconMini(Icons.arrow_upward_rounded, i == 0 ? null : () => _moveQuestion(i, -1)),
              _iconMini(Icons.arrow_downward_rounded,
                  i == _questions.length - 1 ? null : () => _moveQuestion(i, 1)),
              _iconMini(Icons.edit_outlined,
                  () => _openQuestionEditor(existing: q, index: i)),
              _iconMini(Icons.delete_outline_rounded, () => _removeQuestion(i),
                  color: TlUi.coral),
            ],
          ),
          if (q.options.isNotEmpty && (q.type == 'single' || q.type == 'multi'))
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Wrap(
                spacing: 6, runSpacing: 6,
                children: q.options
                    .map((o) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _C.tile,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(o,
                              style: const TextStyle(
                                  fontSize: 10, color: TlUi.ink)),
                        ))
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _iconMini(IconData icon, VoidCallback? onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Icon(icon, size: 16, color: onTap == null ? TlUi.line : (color ?? _C.steel)),
      ),
    );
  }

  // ── Étape 8 : Récapitulatif ──

  List<Widget> _stepRecap() {
    final issues = _issues;
    final catLabel = tlCategories[_category] ?? _category;
    final typeLabel = tlTypes[_testType] ?? _testType;
    final days = _endsOn?.difference(_startsOn).inDays;
    return [
      if (issues.isEmpty)
        _banner(TlUi.mint, Icons.verified_outlined, 'Tout est prêt',
            'Tous les éléments requis sont renseignés. Acceptez les engagements puis publiez.')
      else
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _C.amberBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _C.amberLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.pending_actions_rounded, color: _C.amber, size: 19),
                  const SizedBox(width: 8),
                  Text('${issues.length} élément(s) à compléter',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: _C.amberInk)),
                ],
              ),
              const SizedBox(height: 8),
              for (final issue in issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, size: 14, color: TlUi.coral),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(issue.label,
                            style: const TextStyle(
                                fontSize: 11.5, color: _C.amberInk)),
                      ),
                      TextButton(
                        onPressed: () => _go(issue.step),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                        ),
                        child: const Text('Corriger',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: _C.steel)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 14),
      _recapCard(Icons.campaign_outlined, 'Présentation', 0, [
        _kv('Campagne', _name.text.trim().isEmpty ? '—' : _name.text.trim()),
        _kv('Produit', _product.text.trim().isEmpty ? '—' : _product.text.trim()),
        _kv('Catégorie', catLabel),
        if (_description.text.trim().isNotEmpty)
          _kv('Description',
              '${_description.text.trim().substring(0, min(110, _description.text.trim().length))}${_description.text.trim().length > 110 ? '…' : ''}'),
      ]),
      _recapCard(Icons.perm_media_outlined, 'Médias', 1, [
        _kv('Photos', '${_photos.length} (principale : ${_photos.isEmpty ? '—' : _photos.first.name})'),
        _kv('Vidéos', '${_videos.length} · ${_fmtDur(_videos.fold(Duration.zero, (a, v) => a + v.duration))} au total'),
      ]),
      _recapCard(Icons.science_outlined, 'Organisation', 2, [
        _kv('Type', typeLabel),
        _kv('Lieu', '${_city.text.trim().isEmpty ? '—' : _city.text.trim()}, ${_country.text.trim().isEmpty ? '—' : _country.text.trim()}'),
        if (_venue.text.trim().isNotEmpty) _kv('Point de test', _venue.text.trim()),
        _kv('Testeurs', '${_seatsValue ?? '—'} places'),
        _kv('Calendrier',
            '${_fmtDate(_startsOn)} → ${_endsOn == null ? '—' : _fmtDate(_endsOn!)}${days != null ? ' ($days j)' : ''}'),
      ]),
      _recapCard(Icons.diversity_3_outlined, 'Audience', 3, [
        _kv('Visibilité', _visibility == 'public' ? 'Publique' : 'Sur invitation ($_accessCode)'),
        _kv('Âge', '${_age.start.round()} – ${_age.end >= 70 ? '70+' : _age.end.round()} ans'),
        _kv('Genre', {'all': 'Tous', 'female': 'Femmes', 'male': 'Hommes'}[_gender]!),
        _kv('Langues', _langs.join(', ')),
      ]),
      _recapCard(Icons.card_giftcard_outlined, 'Récompense', 4, [
        _kv('Type', _rewardTypes[_rewardType]!),
        if (_needsAmount)
          _kv('Montant', '${_amount.text.trim().isEmpty ? '—' : _amount.text.trim()} $_currency / testeur'),
        if (_reward.text.trim().isNotEmpty) _kv('Détails', _reward.text.trim()),
      ]),
      _recapCard(Icons.health_and_safety_outlined, 'Sécurité', 5, [
        _kv('Catégorie sensible', _sensitive ? 'Oui — informations requises' : 'Non'),
        _kv('Public 18+', _adultsOnly ? 'Oui' : 'Non'),
        _kv('Informations', _safety.text.trim().isEmpty ? 'Non renseignées' : '${_safety.text.trim().length} caractères'),
      ]),
      _recapCard(Icons.compare_arrows_rounded, 'Expérimentation A/B', 6, [
        _kv('Statut', _hasAb ? 'Active' : 'Désactivée'),
        if (_hasAb) ...[
          _kv('Version A', _variantA.text.trim()),
          _kv('Version B', _variantB.text.trim()),
          _kv('Répartition', 'A $_split% · B ${100 - _split}%'),
        ],
      ]),
      _recapCard(Icons.quiz_outlined, 'Questionnaire', 7, [
        _kv('Questions', '${_questions.length} dont ${_questions.where((q) => q.required).length} requise(s)'),
        for (final q in _questions.take(3))
          _kv('•', q.text),
        if (_questions.length > 3) _kv('…', '+${_questions.length - 3} autre(s)'),
      ]),
      const SizedBox(height: 4),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
              color: _consentError && !_consentsOk ? TlUi.coral : TlUi.line,
              width: _consentError && !_consentsOk ? 1.4 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.gavel_rounded, color: _C.navy, size: 19),
                SizedBox(width: 8),
                Text('Mes engagements',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: _C.navy)),
              ],
            ),
            const SizedBox(height: 6),
            _consentTile(_c1,
                'Les informations de la campagne sont exactes et le produit est conforme à la description.',
                (v) => setState(() => _c1 = v)),
            _consentTile(_c2,
                'J’ai déclaré les risques et précautions applicables pour protéger les testeurs.',
                (v) => setState(() => _c2 = v)),
            _consentTile(_c3,
                'La récompense ne dépend jamais d’un avis positif, et je peux fournir le produit ou service annoncé.',
                (v) => setState(() => _c3 = v)),
            if (_consentError && !_consentsOk)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Les trois engagements sont requis pour publier.',
                    style: TextStyle(fontSize: 11, color: TlUi.coral)),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      const Text(
        'Votre campagne sera immédiatement accessible aux testeurs. SONA conserve la possibilité de contrôler et suspendre les campagnes non conformes.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, height: 1.5, color: TlUi.soft),
      ),
    ];
  }

  Widget _banner(Color color, IconData icon, String title, String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800, color: color)),
                const SizedBox(height: 3),
                Text(text,
                    style: const TextStyle(
                        fontSize: 11.5, height: 1.45, color: TlUi.soft)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recapCard(IconData icon, String title, int step, List<Widget> rows) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: TlUi.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: _steps[step].color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: TlUi.ink)),
              ),
              TextButton(
                onPressed: () => _go(step),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 28),
                ),
                child: const Text('Modifier',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _C.steel)),
              ),
            ],
          ),
          ...rows,
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(k,
                style: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w700, color: TlUi.soft)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w600, color: TlUi.ink, height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _consentTile(bool value, String text, ValueChanged<bool> onChanged) {
    final error = _consentError && !value;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22, height: 22,
              decoration: BoxDecoration(
                color: value ? _C.teal : Colors.white,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                    color: value ? _C.teal : (error ? TlUi.coral : TlUi.line),
                    width: 1.5),
              ),
              child: value
                  ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 11.5, height: 1.45, color: TlUi.ink)),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── Barre d’action ───────────────────────────────

  Widget _bottomBar() {
    final last = _step == _steps.length - 1;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: TlUi.line)),
        boxShadow: [
          BoxShadow(
            color: _C.navy.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: _loading
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _progressValue,
                        minHeight: 7,
                        backgroundColor: _C.navy.withOpacity(0.1),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(_C.goldDeep),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 14, height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: _C.navy),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(_progressLabel,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _C.navy)),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (_step > 0)
                          SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: () => _go(_step - 1),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _C.steel,
                                side: const BorderSide(color: TlUi.line, width: 1.3),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.arrow_back_rounded, size: 16),
                              label: const Text('Retour',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                          )
                        else
                          SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: () => _submit(draft: true),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _C.goldDeep,
                                side: const BorderSide(color: _C.goldDeep, width: 1.3),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                              label: const Text('Brouillon',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _gradientButton(
                            label: last
                                ? (_isEdit ? 'Enregistrer' : 'Publier ma campagne')
                                : 'Continuer',
                            icon: last ? Icons.send_rounded : Icons.arrow_forward_rounded,
                            onTap: last ? () => _submit(draft: false) : _next,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: (_step + 1) / _steps.length),
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, __) => LinearProgressIndicator(
                                value: v,
                                minHeight: 4,
                                backgroundColor: _C.navy.withOpacity(0.08),
                                valueColor: const AlwaysStoppedAnimation<Color>(_C.teal),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text('${_step + 1}/${_steps.length}',
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: TlUi.soft)),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _gradientButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(colors: [_C.navy, Color(0xFF28618D)]),
        boxShadow: [
          BoxShadow(
            color: _C.navy.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
              const SizedBox(width: 9),
              Icon(icon, color: _C.gold, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _smallButton(IconData icon, String label, VoidCallback? onTap) {
    return SizedBox(
      height: 42,
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: _C.steel,
          side: const BorderSide(color: Color(0xFFCBD7E5), width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
      ),
    );
  }

  // ─────────────────────────── Widgets communs ──────────────────────────────

  Widget _card({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: TlUi.line),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF182B45).withOpacity(0.03),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _label(String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 13, bottom: 7),
      child: Text(value,
          style: const TextStyle(
              color: TlUi.ink, fontSize: 12.5, fontWeight: FontWeight.w700)),
    );
  }

  InputDecoration _dec({String? hint, IconData? icon, bool showCounter = false}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: TlUi.soft, fontSize: 12),
      counterText: showCounter ? null : '',
      counterStyle: const TextStyle(color: TlUi.soft, fontSize: 10),
      prefixIcon: icon == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: Icon(icon, color: TlUi.soft, size: 19),
            ),
      prefixIconConstraints:
          const BoxConstraints(minWidth: 43, minHeight: 44),
      filled: true,
      fillColor: _C.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: TlUi.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: TlUi.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _C.steel, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: TlUi.coral),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: TlUi.coral, width: 1.4),
      ),
    );
  }

  Widget _input(
    TextEditingController controller,
    String hint, {
    IconData? icon,
    int lines = 1,
    int? maxLength,
    bool showCounter = false,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: lines,
      minLines: lines,
      maxLength: maxLength,
      keyboardType: keyboard,
      textCapitalization: TextCapitalization.sentences,
      validator: validator,
      style: const TextStyle(color: TlUi.ink, fontSize: 13, height: 1.5),
      decoration: _dec(hint: hint, icon: icon, showCounter: showCounter),
    );
  }

  Widget _dropdown({
    required String value,
    required Map<String, String> items,
    required IconData icon,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(14),
      menuMaxHeight: 340,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: TlUi.soft),
      decoration: _dec(icon: icon),
      items: items.entries.map((e) {
        return DropdownMenuItem<String>(
          value: e.key,
          child: Text(e.value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: TlUi.ink, fontSize: 12.5)),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF54718F), size: 17),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: TlUi.soft, fontSize: 11.5, height: 1.5)),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(IconData icon, String title, String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE0E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _C.navy, size: 18),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      color: _C.navy, fontWeight: FontWeight.w800, fontSize: 12.5)),
            ],
          ),
          const SizedBox(height: 8),
          Text(text,
              style: const TextStyle(
                  color: TlUi.soft, fontSize: 11.5, height: 1.7)),
        ],
      ),
    );
  }

  Widget _statusLine(String text, Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: color, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Anneau de progression ──────────────────────────

class _RingPainter extends CustomPainter {
  _RingPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 5;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..color = Colors.white.withOpacity(0.16);
    canvas.drawCircle(center, r, track);
    if (v <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: r);
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: [_C.gold, _C.goldDeep, _C.gold],
        transform: GradientRotation(-pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -pi / 2, 2 * pi * v.clamp(0.0, 1.0), false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}

// ─────────────────────────── Lecteur vidéo ──────────────────────────────────

class _VideoDialog extends StatefulWidget {
  const _VideoDialog({required this.item});
  final _VideoItem item;

  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  late final VideoPlayerController _c;
  bool _ready = false;
  bool _error = false;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _c = VideoPlayerController.file(File(widget.item.file.path));
    _c.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _c.play();
    }).catchError((_) {
      if (mounted) setState(() => _error = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.videocam_outlined, color: _C.teal, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.item.file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: TlUi.ink)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: TlUi.soft, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  color: Colors.black,
                  child: _error
                      ? const SizedBox(
                          height: 200,
                          child: Center(
                            child: Text('Lecture impossible pour cette vidéo.',
                                style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ),
                        )
                      : !_ready
                          ? const SizedBox(
                              height: 200,
                              child: Center(
                                child: CircularProgressIndicator(
                                    color: _C.gold, strokeWidth: 2),
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: _c.value.aspectRatio == 0
                                  ? 16 / 9
                                  : _c.value.aspectRatio,
                              child: VideoPlayer(_c),
                            ),
                ),
              ),
              if (_ready)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _c,
                  builder: (_, value, __) {
                    final total = value.duration.inMilliseconds;
                    final pos = value.position.inMilliseconds.clamp(0, max(1, total));
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: _C.teal,
                            inactiveTrackColor: _C.teal.withOpacity(0.15),
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7),
                            overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14),
                          ),
                          child: Slider(
                            value: pos.toDouble(),
                            min: 0,
                            max: max(1, total).toDouble(),
                            onChanged: (v) => _c.seekTo(
                                Duration(milliseconds: v.round())),
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: () =>
                                  value.isPlaying ? _c.pause() : _c.play(),
                              icon: Icon(
                                value.isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_fill_rounded,
                                color: _C.navy,
                                size: 34,
                              ),
                            ),
                            Text(
                              '${_fmt(value.position)} / ${_fmt(value.duration)}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: TlUi.soft),
                            ),
                            const Spacer(),
                            if (value.isBuffering)
                              const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: SizedBox(
                                  width: 14, height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: _C.teal),
                                ),
                              ),
                            IconButton(
                              onPressed: () {
                                setState(() => _muted = !_muted);
                                _c.setVolume(_muted ? 0 : 1);
                              },
                              icon: Icon(
                                _muted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: _C.steel,
                                size: 21,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ─────────────────────────── Éditeur de question ────────────────────────────

class _QuestionEditor extends StatefulWidget {
  const _QuestionEditor({this.initial});
  final _Question? initial;

  @override
  State<_QuestionEditor> createState() => _QuestionEditorState();
}

class _QuestionEditorState extends State<_QuestionEditor> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial?.text ?? '');
  late String _type = widget.initial?.type ?? 'rating';
  late bool _required = widget.initial?.required ?? true;
  late final List<TextEditingController> _options;
  String? _error;

  bool get _isChoice => _type == 'single' || _type == 'multi';

  @override
  void initState() {
    super.initState();
    final existing = widget.initial?.options ?? const [];
    _options = [
      for (final o in existing) TextEditingController(text: o),
    ];
    while (_options.length < 2) {
      _options.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _text.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.length < 3) {
      setState(() => _error = 'Formulez la question (3 caractères minimum).');
      return;
    }
    final options = _options
        .map((o) => o.text.trim())
        .where((o) => o.isNotEmpty)
        .toList();
    if (_isChoice && options.length < 2) {
      setState(() => _error = 'Ajoutez au moins deux options de réponse.');
      return;
    }
    Navigator.pop(
      context,
      _Question(
        id: widget.initial?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        text: text,
        type: _type,
        options: _isChoice ? options : const [],
        required: _required,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42, height: 4,
                  decoration: BoxDecoration(
                      color: TlUi.line, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.initial == null ? 'Nouvelle question' : 'Modifier la question',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: TlUi.ink),
              ),
              const SizedBox(height: 14),
              const Text('Type de réponse',
                  style: TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w800, color: _C.steel)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: _qTypes.entries.map((e) {
                  final selected = e.key == _type;
                  final color = e.value['color'] as Color;
                  return InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _type = e.key);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? color : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: selected ? color : TlUi.line,
                            width: selected ? 1.4 : 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(e.value['icon'] as IconData,
                              size: 14, color: selected ? Colors.white : color),
                          const SizedBox(width: 6),
                          Text(e.value['label'] as String,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : TlUi.ink)),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text('Question *',
                  style: TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w800, color: _C.steel)),
              const SizedBox(height: 7),
              TextField(
                controller: _text,
                maxLines: 2,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 13, color: TlUi.ink, height: 1.4),
                decoration: InputDecoration(
                  hintText: 'Ex. Comment évaluez-vous le goût du produit ?',
                  hintStyle: const TextStyle(color: TlUi.soft, fontSize: 12),
                  counterStyle: const TextStyle(fontSize: 10, color: TlUi.soft),
                  filled: true,
                  fillColor: _C.field,
                  contentPadding: const EdgeInsets.all(13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: TlUi.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: TlUi.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: _C.steel, width: 1.4),
                  ),
                ),
              ),
              if (_isChoice) ...[
                const SizedBox(height: 6),
                const Text('Options de réponse (2 minimum) *',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _C.steel)),
                const SizedBox(height: 7),
                for (var i = 0; i < _options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        Container(
                          width: 24, height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _C.tile,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text('${i + 1}',
                              style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: _C.steel)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _options[i],
                            maxLength: 60,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(fontSize: 12.5, color: TlUi.ink),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: 'Option ${i + 1}',
                              hintStyle:
                                  const TextStyle(color: TlUi.soft, fontSize: 11.5),
                              filled: true,
                              fillColor: _C.field,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: const BorderSide(color: TlUi.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide: const BorderSide(color: TlUi.line),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(11),
                                borderSide:
                                    const BorderSide(color: _C.steel, width: 1.3),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _options.length <= 2
                              ? null
                              : () {
                                  setState(() {
                                    _options.removeAt(i).dispose();
                                  });
                                },
                          icon: Icon(Icons.remove_circle_outline_rounded,
                              size: 19,
                              color: _options.length <= 2 ? TlUi.line : TlUi.coral),
                        ),
                      ],
                    ),
                  ),
                if (_options.length < 8)
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _options.add(TextEditingController())),
                    icon: const Icon(Icons.add_rounded, size: 16, color: _C.teal),
                    label: const Text('Ajouter une option',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _C.teal)),
                  ),
              ],
              SwitchListTile(
                value: _required,
                onChanged: (v) => setState(() => _required = v),
                activeColor: _C.teal,
                contentPadding: EdgeInsets.zero,
                title: const Text('Réponse obligatoire',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: TlUi.ink)),
                subtitle: const Text(
                    'Le testeur devra répondre avant de valider son retour.',
                    style: TextStyle(fontSize: 10.5, color: TlUi.soft)),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, size: 15, color: TlUi.coral),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(_error!,
                            style:
                                const TextStyle(fontSize: 11.5, color: TlUi.coral)),
                      ),
                    ],
                  ),
                ),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.navy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    widget.initial == null
                        ? 'Ajouter la question'
                        : 'Enregistrer les modifications',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
