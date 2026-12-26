import 'package:flutter/material.dart';

abstract final class TlUi {
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const iris = Color(0xFF6C4CF1);
  static const coral = Color(0xFFFF6B6B);
  static const mint = Color(0xFF0FAF8F);
}

const tlCategories = <String, String>{
  'food': 'Aliments', 'drink': 'Jus et boissons', 'agri': 'Agriculture', 'fashion': 'Mode et chaussures',
  'cosmetic': 'Cosmétiques', 'home': 'Produits ménagers', 'electronic': 'Électronique',
  'app': 'Application, web, logiciel', 'service': 'Services', 'concept': 'Concept ou prototype', 'other': 'Autre',
};
const tlTypes = <String, String>{
  'remote': 'À distance', 'physical': 'En personne', 'at_home': 'À domicile', 'tasting': 'Dégustation',
  'b2b': 'B2B', 'concept_price': 'Concept et prix',
};
const tlStatuses = <String, String>{
  'draft': 'Brouillon', 'pending_review': 'En modération', 'rejected': 'Refusée',
  'recruiting': 'Recrutement ouvert', 'testing': 'Test en cours', 'completed': 'Terminée', 'suspended': 'Suspendue',
};
const tlSensitive = {'food', 'drink', 'cosmetic', 'agri'};
const tlCriteria = {
  'satisfaction': 'Satisfaction', 'quality': 'Qualité perçue',
  'expectations': 'Attentes comblées', 'buy_intent': 'Intention d’achat',
};

class TlCampaign {
  TlCampaign(this.m);
  final Map<String, dynamic> m;
  String get id => m['id'] as String;
  String get ownerId => m['owner_id'] as String;
  String get name => m['name'] as String? ?? '';
  String get status => m['status'] as String? ?? 'draft';
  String get category => m['category'] as String? ?? 'other';
  int get seats => (m['seats'] as num?)?.toInt() ?? 0;
  bool get isAb => text('variant_a').isNotEmpty && text('variant_b').isNotEmpty;
  String text(String key) => m[key]?.toString() ?? '';
}

Widget tlCard(Widget child) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: TlUi.line)),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.all(14), child: child),
      ),
    );

Widget tlTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 0, 8),
      child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: TlUi.ink)),
    );


class TestLabCreatePage extends StatelessWidget {
  const TestLabCreatePage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Text("Test Lab Create")));
}
