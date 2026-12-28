// ============================================================================
// SONA TEST LAB — Noyau partagé · Édition Ultra Avancée
// Fichier : test_lab_core.dart  (remplacement direct)
//
// Contient :
//  • La palette SONA (navy, or, mint, violet, amber, coral…) centralisée.
//  • Les référentiels : catégories, types de test, statuts, critères d’évaluation,
//    catégories sensibles (sécurité renforcée), devises africaines, canaux à
//    distance, langues, genres, visibilités.
//  • Les icônes par catégorie et par type, utilisables partout.
//  • Le modèle TlCampaign avec getters typés (dates, lieu, audience, A/B,
//    récompense, deadline…) et helpers d’affichage.
//  • Les widgets communs tlCard et tlTitle.
//
// API strictement rétrocompatible : tout le code existant (tlCategories,
// tlTypes, tlStatuses, tlSensitive, tlCriteria, TlCampaign, tlCard, tlTitle)
// fonctionne à l’identique.
// ============================================================================

import 'package:flutter/material.dart';

// ============================================================================
// PALETTE SONA — Couleurs officielles utilisées partout
// ============================================================================

abstract final class TlUi {
  // Couleurs de base (historiques, conservées pour compatibilité)
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const iris = Color(0xFF6C4CF1);
  static const coral = Color(0xFFFF6B6B);
  static const mint = Color(0xFF0FAF8F);

  // Palette étendue — SONA TEST LAB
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

// ============================================================================
// RÉFÉRENTIELS
// ============================================================================

const Map<String, String> tlCategories = <String, String>{
  'food': 'Aliments',
  'drink': 'Jus et boissons',
  'agri': 'Agriculture',
  'fashion': 'Mode et chaussures',
  'cosmetic': 'Cosmétiques',
  'home': 'Produits ménagers',
  'electronic': 'Électronique',
  'app': 'Application, web, logiciel',
  'service': 'Services',
  'concept': 'Concept ou prototype',
  'other': 'Autre',
};

const Map<String, String> tlTypes = <String, String>{
  'remote': 'À distance',
  'physical': 'En personne',
  'at_home': 'À domicile',
  'tasting': 'Dégustation',
  'b2b': 'B2B',
  'concept_price': 'Concept et prix',
};

const Map<String, String> tlStatuses = <String, String>{
  'draft': 'Brouillon',
  'pending_review': 'En modération',
  'rejected': 'Refusée',
  'recruiting': 'Recrutement ouvert',
  'testing': 'Test en cours',
  'completed': 'Terminée',
  'suspended': 'Suspendue',
};

const Map<String, String> tlCriteria = {
  'satisfaction': 'Satisfaction',
  'quality': 'Qualité perçue',
  'expectations': 'Attentes comblées',
  'buy_intent': 'Intention d’achat',
};

/// Catégories dont les informations de sécurité sont obligatoires
/// (produits ingérés, appliqués ou agricoles).
const Set<String> tlSensitive = {'food', 'drink', 'cosmetic', 'agri'};

// ── Enrichissements : devises, canaux, langues, genres, visibilités ────────

const Map<String, String> tlCurrencies = {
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

const Map<String, String> tlChannels = {
  'whatsapp': 'WhatsApp',
  'video': 'Visioconférence',
  'web': 'Lien / plateforme web',
  'phone': 'Appel téléphonique',
  'other': 'Autre canal',
};

const List<String> tlLanguages = [
  'Français',
  'Anglais',
  'Swahili',
  'Lingala',
  'Arabe',
  'Portugais',
  'Haoussa',
  'Amharique',
];

const Map<String, String> tlGenders = {
  'all': 'Tous',
  'female': 'Femmes',
  'male': 'Hommes',
};

const Map<String, String> tlVisibilities = {
  'public': 'Publique',
  'invite': 'Sur invitation',
};

const Map<String, String> tlRewardTypes = {
  'none': 'Aucune',
  'sample': 'Échantillon gratuit',
  'voucher': 'Bon d’achat',
  'cash': 'Indemnité en argent',
  'product': 'Produit offert',
  'other': 'Autre',
};

// ── Icônes officielles par catégorie et par type ───────────────────────────

const Map<String, IconData> tlCategoryIcons = {
  'food': Icons.restaurant_outlined,
  'drink': Icons.local_drink_outlined,
  'agri': Icons.agriculture_outlined,
  'fashion': Icons.checkroom_outlined,
  'cosmetic': Icons.spa_outlined,
  'home': Icons.home_outlined,
  'electronic': Icons.devices_other_outlined,
  'app': Icons.phone_android_rounded,
  'service': Icons.home_repair_service_outlined,
  'concept': Icons.lightbulb_outline_rounded,
  'other': Icons.category_outlined,
};

const Map<String, IconData> tlTypeIcons = {
  'remote': Icons.wifi_tethering_rounded,
  'physical': Icons.location_city_rounded,
  'at_home': Icons.home_work_outlined,
  'tasting': Icons.restaurant_rounded,
  'b2b': Icons.business_center_outlined,
  'concept_price': Icons.request_quote_outlined,
};

const Map<String, IconData> tlStatusIcons = {
  'draft': Icons.edit_note_outlined,
  'pending_review': Icons.hourglass_top_rounded,
  'rejected': Icons.block_rounded,
  'recruiting': Icons.person_search_rounded,
  'testing': Icons.science_outlined,
  'completed': Icons.verified_rounded,
  'suspended': Icons.gpp_bad_outlined,
};

const Map<String, Color> tlStatusColors = {
  'draft': Color(0xFF315E8C),
  'pending_review': Color(0xFFB97F1F),
  'rejected': Color(0xFFFF6B6B),
  'recruiting': Color(0xFF0E8A7B),
  'testing': Color(0xFF2E6FB7),
  'completed': Color(0xFF173B69),
  'suspended': Color(0xFFFF6B6B),
};

// ============================================================================
// MODÈLE CAMPAGNE — TlCampaign
// ============================================================================

/// Représente une campagne TEST LAB.
///
/// Le constructeur accepte une Map brute provenant du backend (Supabase).
/// Toutes les propriétés sont typées et sécurisées (valeurs par défaut
/// vides). L’API historique reste inchangée pour compatibilité descendante.
class TlCampaign {
  TlCampaign(this.m);

  /// Données brutes de la campagne.
  final Map<String, dynamic> m;

  // ── Identifiants ──

  String get id => m['id'] as String? ?? '';
  String get ownerId => m['owner_id'] as String? ?? '';

  // ── Identité ──

  String get name => m['name'] as String? ?? '';
  String get status => m['status'] as String? ?? 'draft';
  String get category => m['category'] as String? ?? 'other';
  int get seats => (m['seats'] as num?)?.toInt() ?? 0;

  /// Texte brut d’un champ quelconque — API historique.
  String text(String key) => m[key]?.toString() ?? '';

  // ── Dates ──

  DateTime? get startsOn => DateTime.tryParse(text('starts_on'));
  DateTime? get endsOn => DateTime.tryParse(text('ends_on'));

  /// Durée du test en jours (null si dates manquantes).
  int? get durationInDays {
    final s = startsOn;
    final e = endsOn;
    if (s == null || e == null) return null;
    return e.difference(s).inDays;
  }

  /// Délai avant la fin du test, en jours (négatif si terminé).
  int? get daysUntilEnd {
    final e = endsOn;
    if (e == null) return null;
    final now = DateTime.now();
    return DateTime(e.year, e.month, e.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
  }

  /// Badge de délai (« J-x », « Dernier jour », « Terminé ») avec couleur.
  ({String label, Color color})? get deadline {
    if (status != 'recruiting' && status != 'testing') return null;
    final d = daysUntilEnd;
    if (d == null) return null;
    if (d < 0) return (label: 'Terminé', color: TlUi.coral);
    if (d == 0) return (label: 'Dernier jour', color: TlUi.amber);
    if (d <= 3) return (label: 'J-$d', color: TlUi.amber);
    return (label: 'J-$d', color: TlUi.goldDeep);
  }

  // ── Lieu ──

  String get country => text('country');
  String get city => text('city');
  String get venue => text('venue');

  /// Lieu d’affichage concaténé : « ville, pays ».
  String get displayLocation =>
      [city, country].where((e) => e.isNotEmpty).join(', ');

  // ── Audience ──

  int? get ageMin => int.tryParse(text('age_min'));
  int? get ageMax => int.tryParse(text('age_max'));
  String get gender => text('gender');
  String get genderLabel => tlGenders[gender] ?? 'Tous';
  bool get adultsOnly => text('adults_only') == 'true';
  String get visibility => text('visibility');
  String get accessCode => text('access_code');
  bool get isPublic => visibility != 'invite';

  List<String> get languages {
    final raw = m['languages'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    final t = text('languages');
    return t.isEmpty ? const [] : t.split(',').map((e) => e.trim()).toList();
  }

  // ── Test & organisation ──

  String get testType => text('test_type');
  String get testTypeLabel => tlTypes[testType] ?? testType;
  IconData get testTypeIcon =>
      tlTypeIcons[testType] ?? Icons.science_outlined;
  String get remoteChannel => text('remote_channel');
  IconData get categoryIcon =>
      tlCategoryIcons[category] ?? Icons.category_outlined;
  bool get isSensitive => tlSensitive.contains(category);

  // ── Récompense ──

  String get reward => text('reward');
  String get rewardType => text('reward_type');
  String get rewardTypeLabel => tlRewardTypes[rewardType] ?? rewardType;
  String get rewardCurrency => text('reward_currency');
  int? get rewardAmount => int.tryParse(text('reward_amount'));
  bool get hasReward => rewardType != 'none' && reward.isNotEmpty;

  String get rewardDisplay {
    if (!hasReward) return '';
    final amt = rewardAmount;
    if (amt != null && amt > 0 && rewardCurrency.isNotEmpty) {
      return '$amt $rewardCurrency';
    }
    return reward;
  }

  // ── A/B ──

  String get variantA => text('variant_a');
  String get variantB => text('variant_b');
  String get variantADesc => text('variant_a_desc');
  String get variantBDesc => text('variant_b_desc');
  int? get variantSplit => int.tryParse(text('variant_split'));

  /// Vrai si un test A/B est configuré (deux versions non vides).
  bool get isAb => variantA.isNotEmpty && variantB.isNotEmpty;

  // ── Sécurité ──

  String get safetyInfo => text('safety_info');
  String get moderationNote => text('moderation_note');

  // ── Helpers d’état ──

  bool get isEditable =>
      const {'draft', 'pending_review', 'rejected'}.contains(status);

  bool get isOpen =>
      status == 'recruiting' || status == 'testing';

  bool get isFinalized =>
      status == 'completed' || status == 'suspended';

  // ── Formatage ──

  String formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  String? get displayCalendar {
    final s = startsOn;
    final e = endsOn;
    if (s == null && e == null) return null;
    final sText = s != null ? formatDate(s) : '…';
    final eText = e != null ? formatDate(e) : '…';
    final d = durationInDays;
    return '$sText → $eText${d != null ? ' ($d jours)' : ''}';
  }

  // ── Conversion Map (utile pour ré-injection côté repo) ──

  Map<String, dynamic> toMap() => Map<String, dynamic>.from(m);
}

// ============================================================================
// WIDGETS COMMUNS — API historique inchangée
// ============================================================================

Widget tlCard(Widget child) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: TlUi.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: child,
        ),
      ),
    );

Widget tlTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 0, 8),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: TlUi.ink,
        ),
      ),
    );

// ── Helpers d’affichage supplémentaires (non intrusifs) ─────────────────────

/// Carte de statut avec icône et couleur officielles.
Widget tlStatusChip(String status, {bool compact = false}) {
  final label = tlStatuses[status] ?? status;
  final icon = tlStatusIcons[status] ?? Icons.help_outline_rounded;
  final color = tlStatusColors[status] ?? TlUi.soft;

  if (compact) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ],
      ),
    );
  }

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// Pastille de catégorie avec icône officielle.
Widget tlCategoryChip(String category) {
  final label = tlCategories[category] ?? category;
  final icon = tlCategoryIcons[category] ?? Icons.category_outlined;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: TlUi.field,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: TlUi.line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: TlUi.steel),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: TlUi.ink)),
      ],
    ),
  );
}
