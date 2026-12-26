

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';

class TestLabCreatePage extends ConsumerStatefulWidget {
  const TestLabCreatePage({super.key});

  @override
  ConsumerState<TestLabCreatePage> createState() =>
      _TestLabCreatePageState();
}

class _TestLabCreatePageState
    extends ConsumerState<TestLabCreatePage> {
  final _formKey = GlobalKey<FormState>();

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

  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _photos = [];

  static const int _maxPhotos = 6;
  static const int _maxPhotoSize = 50 * 1024 * 1024;

  String _category = 'food';
  String _testType = 'remote';

  DateTime? _endsOn;

  bool _loading = false;
  bool _showAdvanced = false;

  final Map<String, String> _testTypes = tlTypes;

  TlRepository get _repo => ref.read(tlRepoProvider);

  bool get _sensitive => tlSensitive.contains(_category);

  bool get _hasVariantA => _variantA.text.trim().isNotEmpty;

  bool get _hasVariantB => _variantB.text.trim().isNotEmpty;

  bool get _hasAb => _hasVariantA && _hasVariantB;

  @override
  void dispose() {
    _name.dispose();
    _product.dispose();
    _description.dispose();
    _objective.dispose();
    _instructions.dispose();
    _city.dispose();
    _country.dispose();
    _seats.dispose();
    _reward.dispose();
    _safety.dispose();
    _variantA.dispose();
    _variantB.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _endsOn ?? now.add(const Duration(days: 14)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
      helpText: 'Date de fin du test',
      cancelText: 'Annuler',
      confirmText: 'Confirmer',
    );

    if (selected != null && mounted) {
      setState(() => _endsOn = selected);
    }
  }

  Future<void> _pickPhotos() async {
    if (_loading) return;

    if (_photos.length >= _maxPhotos) {
      _message('Vous pouvez ajouter au maximum $_maxPhotos photos.');
      return;
    }

    try {
      final selected = await _imagePicker.pickMultiImage(
        imageQuality: 85,
      );

      if (!mounted || selected.isEmpty) return;

      final remaining = _maxPhotos - _photos.length;
      final candidates = selected.take(remaining).toList();

      final validPhotos = <XFile>[];

      for (final photo in candidates) {
        final extension = photo.name.split('.').last.toLowerCase();

        if (!{'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
          continue;
        }

        final size = await photo.length();

        if (size > _maxPhotoSize) {
          _message('${photo.name} dépasse la limite de 50 Mo.');
          continue;
        }

        validPhotos.add(photo);
      }

      if (!mounted) return;

      setState(() => _photos.addAll(validPhotos));

      if (selected.length > remaining) {
        _message('Maximum de $_maxPhotos photos atteint.');
      }

      if (validPhotos.isEmpty && selected.isNotEmpty) {
        _message('Aucune photo valide sélectionnée.');
      }
    } catch (e) {
      if (mounted) {
        _message('Impossible de sélectionner les photos : $e');
      }
    }
  }

  void _removePhoto(int index) {
    if (_loading) return;
    setState(() => _photos.removeAt(index));
  }

  Widget _photoPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Photos du produit (facultatif)'),

        const Text(
          'Présentez votre produit aux futurs testeurs avec des photos réelles.',
          style: TextStyle(
            color: TlUi.soft,
            fontSize: 11.5,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 12),

        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ...List.generate(_photos.length, (index) {
              final photo = _photos[index];

              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.file(
                      File(photo.path),
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 96,
                        height: 96,
                        color: const Color(0xFFF2F5F9),
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),

                  if (index == 0)
                    Positioned(
                      left: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF173B69),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Principale',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                  if (!_loading)
                    Positioned(
                      right: 3,
                      top: 3,
                      child: GestureDetector(
                        onTap: () => _removePhoto(index),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.black87,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }),

            if (_photos.length < _maxPhotos)
              GestureDetector(
                onTap: _loading ? null : _pickPhotos,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F5F9),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color(0xFFCBD7E5),
                    ),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        color: Color(0xFF315E8C),
                        size: 27,
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Ajouter',
                        style: TextStyle(
                          color: Color(0xFF315E8C),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 8),

        Text(
          '${_photos.length}/$_maxPhotos photos sélectionnées • JPG, PNG, WEBP',
          style: const TextStyle(
            color: TlUi.soft,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_endsOn == null) {
      _message('Veuillez sélectionner la date de fin du test.');
      return;
    }

    if (_sensitive && _safety.text.trim().length < 10) {
      _message(
        'Les informations de sécurité sont obligatoires pour cette catégorie.',
      );
      return;
    }

    if ((_hasVariantA && !_hasVariantB) ||
        (!_hasVariantA && _hasVariantB)) {
      _message('Pour un test A/B, renseignez les deux versions.');
      return;
    }

    final uid = _repo.uid;

    if (uid == null) {
      _message('Vous devez être connecté pour créer une campagne.');
      return;
    }

    setState(() => _loading = true);

    String? campaignId;
    int uploaded = 0;
    int failed = 0;

    try {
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
        'seats': int.parse(_seats.text.trim()),
        'ends_on': _endsOn!.toIso8601String().split('T').first,
        'reward': _reward.text.trim(),
        'safety_info': _safety.text.trim(),
        'status': 'recruiting',
        'variant_a': _hasAb ? _variantA.text.trim() : '',
        'variant_b': _hasAb ? _variantB.text.trim() : '',
      };

      campaignId = await _repo.create(data);

      for (final photo in _photos) {
        try {
          await _repo.upload(
            '$campaignId/product',
            photo,
          );
          uploaded++;
        } catch (e) {
          failed++;
          debugPrint('Erreur chargement ${photo.name}: $e');
        }
      }

      if (!mounted) return;

      final message = failed == 0
          ? 'Campagne publiée avec succès. $uploaded photo(s) chargée(s).'
          : 'Campagne publiée. $uploaded photo(s) chargée(s), $failed échec(s).';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;

      if (campaignId != null) {
        _message(
          'Campagne créée, mais une erreur est survenue : $e',
        );
      } else {
        _message('Erreur lors de la création : $e');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value),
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
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: TlUi.ink,
          ),
        ),
        title: const Text(
          'Créer une campagne',
          style: TextStyle(
            color: TlUi.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
          children: [
            _hero(),

            const SizedBox(height: 22),

            _sectionTitle(
              '01',
              'Présentation',
              'Présentez votre produit ou votre service.',
            ),

            _card(
              children: [
                _label('Nom de la campagne *'),
                _input(
                  _name,
                  'Ex. Test de lancement de mon nouveau jus',
                  icon: Icons.campaign_outlined,
                  maxLength: 90,
                  validator: (v) => _required(v, 'Le nom de la campagne'),
                ),

                _label('Produit ou service *'),
                _input(
                  _product,
                  'Ex. Jus naturel à base de mangue',
                  icon: Icons.inventory_2_outlined,
                  validator: (v) => _required(v, 'Le produit ou service'),
                ),

                _label('Catégorie *'),
                _dropdown(
                  value: _category,
                  items: tlCategories,
                  icon: Icons.category_outlined,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _category = v);
                    }
                  },
                ),

                _label('Description du produit ou service *'),
                _input(
                  _description,
                  'Décrivez votre produit, ses caractéristiques, son fonctionnement et ce qui le rend intéressant...',
                  icon: Icons.description_outlined,
                  lines: 5,
                  maxLength: 1500,
                  validator: (v) => _required(v, 'La description'),
                ),

                _photoPicker(),

                _label('Objectif du test *'),
                _input(
                  _objective,
                  'Quelles informations souhaitez-vous obtenir auprès des testeurs ?',
                  icon: Icons.track_changes_outlined,
                  lines: 3,
                  maxLength: 800,
                  validator: (v) => _required(v, 'L’objectif du test'),
                ),
              ],
            ),

            const SizedBox(height: 22),

            _sectionTitle(
              '02',
              'Organisation du test',
              'Définissez comment les participants vont tester votre produit.',
            ),

            _card(
              children: [
                _label('Type de test *'),
                _dropdown(
                  value: _testType,
                  items: _testTypes,
                  icon: Icons.science_outlined,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _testType = v);
                    }
                  },
                ),

                const SizedBox(height: 8),

                _infoLine(
                  Icons.info_outline_rounded,
                  _testTypeDescription(_testType),
                ),

                _label('Pays *'),
                _input(
                  _country,
                  'Ex. République démocratique du Congo',
                  icon: Icons.public_outlined,
                  validator: (v) => _required(v, 'Le pays'),
                ),

                _label('Ville ou zone géographique *'),
                _input(
                  _city,
                  'Ex. Kinshasa, Lubumbashi, Dar es Salaam...',
                  icon: Icons.location_on_outlined,
                  validator: (v) => _required(v, 'La ville'),
                ),

                _label('Nombre de testeurs recherchés *'),
                _input(
                  _seats,
                  '10',
                  icon: Icons.groups_outlined,
                  keyboard: TextInputType.number,
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n < 1 || n > 10000) {
                      return 'Choisissez un nombre entre 1 et 10 000.';
                    }
                    return null;
                  },
                ),

                _label('Date de fin du test *'),
                InkWell(
                  onTap: _loading ? null : _selectDate,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F9FC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: TlUi.line),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_outlined,
                          color: TlUi.soft,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _endsOn == null
                                ? 'Sélectionner une date'
                                : '${_endsOn!.day.toString().padLeft(2, '0')}/${_endsOn!.month.toString().padLeft(2, '0')}/${_endsOn!.year}',
                            style: TextStyle(
                              color: _endsOn == null
                                  ? TlUi.soft
                                  : TlUi.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: TlUi.soft,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 15),

                _label('Instructions pour les testeurs *'),
                _input(
                  _instructions,
                  'Expliquez les étapes à suivre, les conditions du test et les éléments à observer...',
                  icon: Icons.assignment_outlined,
                  lines: 4,
                  maxLength: 1200,
                  validator: (v) => _required(v, 'Les instructions'),
                ),
              ],
            ),

            const SizedBox(height: 22),

            _sectionTitle(
              '03',
              'Récompenses',
              'Précisez si une récompense est prévue.',
            ),

            _card(
              children: [
                _label('Récompense proposée (facultatif)'),
                _input(
                  _reward,
                  'Ex. Échantillon gratuit, bon d’achat, indemnité de transport...',
                  icon: Icons.card_giftcard_outlined,
                  lines: 2,
                  maxLength: 300,
                ),
                _infoLine(
                  Icons.verified_user_outlined,
                  'La récompense ne doit jamais dépendre d’un avis positif. '
                  'Les testeurs doivent pouvoir donner un retour honnête.',
                ),
              ],
            ),

            const SizedBox(height: 22),

            _sectionTitle(
              '04',
              'Sécurité du produit',
              'Protégez les participants pendant les tests.',
            ),

            _card(
              children: [
                if (_sensitive)
                  _safetyWarning()
                else
                  _infoLine(
                    Icons.shield_outlined,
                    'Renseignez les précautions particulières si votre produit '
                    'présente des conditions d’utilisation spécifiques.',
                  ),

                _label(
                  _sensitive
                      ? 'Informations de sécurité *'
                      : 'Informations de sécurité (facultatif)',
                ),

                _input(
                  _safety,
                  'Ingrédients, allergènes, traçabilité, lot, conservation, '
                  'date de péremption, précautions et éventuelles restrictions...',
                  icon: Icons.health_and_safety_outlined,
                  lines: 4,
                  maxLength: 1200,
                  validator: (v) {
                    if (_sensitive &&
                        (v == null || v.trim().length < 10)) {
                      return 'Ajoutez les informations de sécurité nécessaires.';
                    }
                    return null;
                  },
                ),
              ],
            ),

            const SizedBox(height: 22),

            _sectionTitle(
              '05',
              'Expérimentation A/B',
              'Comparez deux variantes de votre produit.',
            ),

            _card(
              children: [
                _infoLine(
                  Icons.compare_arrows_rounded,
                  'Vous pouvez comparer deux versions pour identifier '
                  'celle qui répond le mieux aux attentes des utilisateurs.',
                ),

                _label('Version A (facultatif)'),
                _input(
                  _variantA,
                  'Ex. Jus mangue classique',
                  icon: Icons.looks_one_outlined,
                  maxLength: 100,
                  onChanged: (_) => setState(() {}),
                ),

                _label('Version B (facultatif)'),
                _input(
                  _variantB,
                  'Ex. Jus mangue avec moins de sucre',
                  icon: Icons.looks_two_outlined,
                  maxLength: 100,
                  onChanged: (_) => setState(() {}),
                ),

                if (_hasVariantA != _hasVariantB)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Pour activer le test A/B, renseignez les deux versions.',
                      style: TextStyle(
                        color: TlUi.coral,
                        fontSize: 12,
                      ),
                    ),
                  ),

                if (_hasAb)
                  _statusLine(
                    'Comparaison A/B configurée',
                    TlUi.mint,
                    Icons.check_circle_outline,
                  ),
              ],
            ),

            const SizedBox(height: 24),

            _reviewCard(),

            const SizedBox(height: 20),

            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF173B69),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.blueGrey.shade200,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send_rounded, size: 19),
                          SizedBox(width: 10),
                          Text(
                            'Publier ma campagne',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Votre campagne sera immédiatement accessible aux testeurs. '
              'SONA conserve la possibilité de contrôler et suspendre '
              'les campagnes non conformes.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: TlUi.soft,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF15365F),
            Color(0xFF28618D),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF173B69).withOpacity(0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.biotech_outlined,
                color: Color(0xFFE8D39A),
                size: 28,
              ),
              SizedBox(width: 9),
              Text(
                'SONA TEST LAB',
                style: TextStyle(
                  color: Color(0xFFE8D39A),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
          SizedBox(height: 18),
          Text(
            'Votre produit mérite d’être testé dans le monde réel.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          SizedBox(height: 9),
          Text(
            'Créez une campagne, recrutez des testeurs et '
            'transformez leurs retours en décisions concrètes.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(
    String number,
    String title,
    String subtitle,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF0F7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Color(0xFF173B69),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: TlUi.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: TlUi.soft,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: TlUi.line),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF182B45).withOpacity(0.025),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _label(String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 13, bottom: 7),
      child: Text(
        value,
        style: const TextStyle(
          color: TlUi.ink,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController controller,
    String hint, {
    IconData? icon,
    int lines = 1,
    int? maxLength,
    TextInputType? keyboard,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: lines,
      minLines: lines == 1 ? 1 : lines,
      maxLength: maxLength,
      keyboardType: keyboard,
      textCapitalization: TextCapitalization.sentences,
      validator: validator,
      onChanged: onChanged,
      style: const TextStyle(
        color: TlUi.ink,
        fontSize: 13,
        height: 1.5,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: TlUi.soft,
          fontSize: 12,
        ),
        counterText: '',
        prefixIcon: icon == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: Icon(
                  icon,
                  color: TlUi.soft,
                  size: 19,
                ),
              ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 43,
          minHeight: 44,
        ),
        filled: true,
        fillColor: const Color(0xFFF8F9FC),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 14,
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
            color: Color(0xFF315E8C),
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: TlUi.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: TlUi.coral),
        ),
      ),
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
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: TlUi.soft, size: 19),
        filled: true,
        fillColor: const Color(0xFFF8F9FC),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 12,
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
            color: Color(0xFF315E8C),
            width: 1.4,
          ),
        ),
      ),
      items: items.entries.map((e) {
        return DropdownMenuItem<String>(
          value: e.key,
          child: Text(
            e.value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: TlUi.ink,
              fontSize: 12.5,
            ),
          ),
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
            child: Text(
              text,
              style: const TextStyle(
                color: TlUi.soft,
                fontSize: 11.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _safetyWarning() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EA),
        borderRadius: BorderRadius.circular(13),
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
              'Cette catégorie nécessite une attention particulière. '
              'Indiquez les ingrédients, allergènes, conditions de conservation, '
              'numéro de lot et date de péremption lorsque cela est applicable. '
              'Les produits dangereux ou non conformes ne doivent pas être testés.',
              style: TextStyle(
                color: Color(0xFF775B2A),
                fontSize: 11.5,
                height: 1.5,
              ),
            ),
          ),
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
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FA),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE0E8F0)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.fact_check_outlined,
                color: Color(0xFF173B69),
                size: 20,
              ),
              SizedBox(width: 9),
              Text(
                'Avant la publication',
                style: TextStyle(
                  color: Color(0xFF173B69),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Text(
            '• Vérifiez que la description est exacte.\n'
            '• Donnez des instructions claires aux testeurs.\n'
            '• Déclarez les risques et précautions applicables.\n'
            '• Ne conditionnez jamais une récompense à un avis positif.\n'
            '• Assurez-vous de pouvoir fournir le produit ou service annoncé.',
            style: TextStyle(
              color: TlUi.soft,
              fontSize: 11.5,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label est obligatoire.';
    }

    if (value.trim().length < 3) {
      return 'Veuillez fournir une information plus détaillée.';
    }

    return null;
  }

  String _testTypeDescription(String type) {
    const descriptions = {
      'remote': 'Les testeurs réalisent le test à distance.',
      'physical': 'Les participants se retrouvent dans un lieu défini.',
      'at_home': 'Les participants testent le produit à domicile.',
      'tasting': 'Test sensoriel ou dégustation de produits.',
      'b2b': 'Test destiné aux entreprises et professionnels.',
      'concept_price': 'Évaluation d’un concept, d’une offre ou d’un prix.',
    };

    return descriptions[type] ?? '';
  }
}
