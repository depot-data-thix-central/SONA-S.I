
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';

class TestLabCreatePage extends ConsumerStatefulWidget {
  const TestLabCreatePage({super.key});

  @override
  ConsumerState<TestLabCreatePage> createState() => _TestLabCreatePageState();
}

class _TestLabCreatePageState extends ConsumerState<TestLabCreatePage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  final _seatsController = TextEditingController(text: '10');

  String _category = 'food';
  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _seatsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final repo = ref.read(tlRepoProvider);
    final uid = repo.uid;

    if (uid == null) {
      _showMessage('Vous devez être connecté pour créer une campagne.');
      return;
    }

    setState(() => _loading = true);

    try {
      await repo.create({
        'owner_id': uid,
        'name': _nameController.text.trim(),
        'category': _category,
        'city': _cityController.text.trim(),
        'seats': int.parse(_seatsController.text.trim()),
        'status': 'pending_review',
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Votre campagne a été envoyée pour modération.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _showMessage('Impossible de créer la campagne : $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TlUi.bg,
      appBar: AppBar(
        backgroundColor: TlUi.bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: TlUi.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Nouvelle campagne',
          style: TextStyle(
            color: TlUi.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              _hero(),
              const SizedBox(height: 22),

              tlTitle('Informations générales'),
              tlCard(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Nom de votre campagne'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 90,
                      decoration: _decoration(
                        hint: 'Ex. Test de mon nouveau jus naturel',
                        icon: Icons.science_outlined,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 3) {
                          return 'Entrez un nom de campagne valide.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    _label('Catégorie du produit ou service'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _category,
                      isExpanded: true,
                      decoration: _decoration(
                        hint: 'Sélectionner une catégorie',
                        icon: Icons.category_outlined,
                      ),
                      items: tlCategories.entries.map((entry) {
                        return DropdownMenuItem<String>(
                          value: entry.key,
                          child: Text(
                            entry.value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _category = value);
                        }
                      },
                    ),
                  ],
                ),
              ),

              tlTitle('Zone de test'),
              tlCard(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Ville ou zone géographique'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _cityController,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration(
                        hint: 'Ex. Kinshasa, Lubumbashi...',
                        icon: Icons.location_on_outlined,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Indiquez la ville ou la zone du test.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),

              tlTitle('Participants'),
              tlCard(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Nombre de testeurs recherchés'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _seatsController,
                      keyboardType: TextInputType.number,
                      decoration: _decoration(
                        hint: 'Ex. 10',
                        icon: Icons.groups_outlined,
                      ),
                      validator: (value) {
                        final seats = int.tryParse(value ?? '');
                        if (seats == null || seats < 1 || seats > 10000) {
                          return 'Entrez un nombre entre 1 et 10 000.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Vous pourrez définir les critères de sélection des testeurs dans les prochaines étapes.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: TlUi.soft,
                      ),
                    ),
                  ],
                ),
              ),

              if (tlSensitive.contains(_category)) ...[
                const SizedBox(height: 8),
                _safetyNotice(),
              ],

              const SizedBox(height: 18),

              _submitButton(),

              const SizedBox(height: 12),

              const Text(
                'En envoyant votre campagne, vous acceptez qu’elle soit examinée '
                'avant sa publication dans SONA TEST LAB.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: TlUi.soft,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF173B69),
            Color(0xFF245A91),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF173B69).withOpacity(0.15),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.biotech_outlined,
            color: Color(0xFFE8D39A),
            size: 30,
          ),
          SizedBox(height: 14),
          Text(
            'Transformez votre idée en produit validé.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Présentez votre produit ou service et recueillez '
            'les retours de véritables utilisateurs.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: TlUi.ink,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
    );
  }

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: TlUi.soft, size: 19),
      filled: true,
      fillColor: const Color(0xFFF8F9FC),
      counterText: '',
      hintStyle: const TextStyle(
        color: TlUi.soft,
        fontSize: 13,
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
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
        borderSide: const BorderSide(
          color: TlUi.iris,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: TlUi.coral),
      ),
    );
  }

  Widget _safetyNotice() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EA),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFF0DFB9)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.health_and_safety_outlined,
            color: Color(0xFF9A7026),
            size: 21,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Cette catégorie peut nécessiter des contrôles supplémentaires. '
              'Pour les produits alimentaires, boissons, cosmétiques et agricoles, '
              'prévoyez les informations sur les ingrédients, allergènes, '
              'conditions de conservation et dates de péremption, selon le produit.',
              style: TextStyle(
                color: Color(0xFF775B2A),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _submitButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed: _loading ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF173B69),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF9AA8B8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: _loading
            ? const SizedBox(
                width: 21,
                height: 21,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.send_rounded, size: 18),
                  SizedBox(width: 10),
                  Text(
                    'Envoyer pour modération',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
