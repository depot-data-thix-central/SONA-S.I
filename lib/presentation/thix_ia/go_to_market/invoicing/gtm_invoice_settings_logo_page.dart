// lib/presentation/thix_ia/go_to_market/gtm_invoice_settings_logo_page.dart
// NYIKA IA — Go to Market · Logo de l'entreprise (page dédiée)
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../gtm_core.dart';
import 'gtm_invoice_settings.dart';          // ← model (GtmInvoiceSettings)
import 'gtm_invoice_settings_provider.dart'; // ← controller

class GtmInvoiceSettingsLogoPage extends ConsumerStatefulWidget {
  const GtmInvoiceSettingsLogoPage({super.key, required this.shopId});

  final String shopId;

  @override
  ConsumerState<GtmInvoiceSettingsLogoPage> createState() =>
      _GtmInvoiceSettingsLogoPageState();
}

class _GtmInvoiceSettingsLogoPageState
    extends ConsumerState<GtmInvoiceSettingsLogoPage> {
  static const Color _primary = Color(0xFF4935A8);
  static const Color _ink = Color(0xFF221B35);
  static const Color _muted = Color(0xFF766F8A);
  static const Color _line = Color(0xFFE8E5EF);
  static const Color _coral = Color(0xFFB83A46);
  static const Color _mint = Color(0xFF21865A);

  /// ⚠️ Le bucket est celui du formulaire de settings (`gtm-media`).
  /// Change-le ici ET dans `gtm_invoice_settings_form.dart` si tu veux un bucket dédié.
  static const String _bucket = 'gtm-media';
  static const String _folder = 'logos';

  final ImagePicker _picker = ImagePicker();

  Uint8List? _selectedBytes;
  String? _error;
  bool _uploading = false;
  int? _selectedSize;

  @override
  void dispose() {
    // Pas de controller à libérer ici
    super.dispose();
  }

  bool get _hasUnsaved => _selectedBytes != null;

  // ── PICK ────────────────────────────────────────────────────
  Future<void> _pickLogo({ImageSource source = ImageSource.gallery}) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (file == null) return;

      final ext = file.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
        throw Exception('Format non supporté. Utilisez JPG, PNG ou WebP.');
      }

      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        throw Exception('Le logo ne doit pas dépasser 5 Mo.');
      }

      if (!mounted) return;
      setState(() {
        _selectedBytes = bytes;
        _selectedSize = bytes.length;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _cleanError(e));
    }
  }

  // ── UPLOAD ──────────────────────────────────────────────────
  Future<void> _uploadLogo() async {
    final bytes = _selectedBytes;
    if (bytes == null) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      final user = gtmDb.auth.currentUser;
      if (user == null) throw Exception('Utilisateur non connecté.');

      final settings = await ref.read(
        gtmInvoiceSettingsProvider(widget.shopId).future,
      );
      final oldUrl = settings.logoUrl;

      // Détection extension depuis les magic bytes (plus fiable que le nom)
      final ext = _detectExtension(bytes) ?? 'png';
      final contentType = switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };

      final ts = DateTime.now().millisecondsSinceEpoch;
      final path = '$_folder/${widget.shopId}/logo_$ts.$ext';

      try {
        await gtmDb.storage.from(_bucket).uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: contentType, upsert: false),
            );
      } on StorageException catch (e) {
        // Bucket manquant ? On remonte un message actionnable
        if (e.statusCode == '404' || e.message.toLowerCase().contains('not found')) {
          throw Exception(
            'Bucket "$_bucket" introuvable. Crée-le dans Supabase Storage (public).',
          );
        }
        rethrow;
      }

      final publicUrl = gtmDb.storage.from(_bucket).getPublicUrl(path);

      // ✅ copyWith préserve TOUS les autres champs (signature, brandColor, prefixes…)
      final updated = settings.copyWith(logoUrl: publicUrl);
      await ref
          .read(gtmInvoiceSettingsProvider(widget.shopId).notifier)
          .save(updated);

      // Cleanup ancien logo (best effort)
      await _cleanupOldFile(oldUrl);

      if (!mounted) return;
      setState(() {
        _selectedBytes = null;
        _selectedSize = null;
      });
      _toast('Logo enregistré.', success: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _cleanError(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ── REMOVE ──────────────────────────────────────────────────
  Future<void> _removeLogo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Retirer le logo ?'),
        content: const Text(
          'Le logo ne sera plus affiché sur les prochains documents PDF.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      final settings = await ref.read(
        gtmInvoiceSettingsProvider(widget.shopId).future,
      );
      final oldUrl = settings.logoUrl;

      // ✅ copyWith sentinel : logoUrl: null efface proprement
      //    et conserve signatureUrl, brandColor, prefixes, defaults…
      final updated = settings.copyWith(logoUrl: null);
      await ref
          .read(gtmInvoiceSettingsProvider(widget.shopId).notifier)
          .save(updated);

      await _cleanupOldFile(oldUrl);

      if (!mounted) return;
      _toast('Logo retiré.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _cleanError(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ── CLEANUP ─────────────────────────────────────────────────
  Future<void> _cleanupOldFile(String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      final marker = '/$_bucket/';
      final idx = url.indexOf(marker);
      if (idx == -1) return;
      final path = Uri.decodeComponent(url.substring(idx + marker.length));
      if (path.isEmpty) return;
      await gtmDb.storage.from(_bucket).remove([path]);
    } catch (_) {
      // Best effort : ne bloque pas le flow si le cleanup échoue
    }
  }

  // ── HELPERS ─────────────────────────────────────────────────
  String? _detectExtension(Uint8List b) {
    if (b.length < 12) return null;
    // PNG: 89 50 4E 47
    if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return 'png';
    }
    // JPEG: FF D8 FF
    if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'jpg';
    // WebP: RIFF....WEBP
    if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
        b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
      return 'webp';
    }
    return null;
  }

  String _cleanError(Object e) {
    final s = e.toString();
    return s.replaceFirst('Exception: ', '');
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes o';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} Ko';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} Mo';
  }

  void _toast(String msg, {bool success = false, bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? _coral : (success ? _mint : _primary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── BUILD ───────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(gtmInvoiceSettingsProvider(widget.shopId));

    return PopScope(
      canPop: !_hasUnsaved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F7FC),
        appBar: AppBar(
          title: const Text('Logo de l’entreprise',
              style: TextStyle(fontWeight: FontWeight.w800)),
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          elevation: 0,
          actions: [
            if (_hasUnsaved)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _coral.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 6, color: _coral),
                        SizedBox(width: 6),
                        Text('Non enregistré',
                            style: TextStyle(
                                fontSize: 10.5,
                                color: _coral,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: settingsAsync.when(
          loading: () =>
              const Center(child: CircularProgressIndicator(color: _primary)),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline,
                      color: _coral, size: 38),
                  const SizedBox(height: 10),
                  const Text('Impossible de charger les paramètres.',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(_cleanError(e),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: _muted)),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => ref
                        .invalidate(gtmInvoiceSettingsProvider(widget.shopId)),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          ),
          data: (settings) {
            final logoUrl = settings.logoUrl ?? '';
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              children: [
                _previewCard(
                  settings: settings,
                  currentUrl: logoUrl,
                ),
                const SizedBox(height: 16),
                _actionsCard(
                  hasCurrentLogo: logoUrl.isNotEmpty,
                  hasPending: _hasUnsaved,
                ),
                if (_selectedSize != null) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Image sélectionnée · ${_formatBytes(_selectedSize!)}',
                      style: const TextStyle(
                          fontSize: 11, color: _muted),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _errorBox(_error!),
                ],
                if (_uploading) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(color: _primary),
                  const SizedBox(height: 8),
                  const Center(
                    child: Text('Traitement en cours…',
                        style: TextStyle(fontSize: 11, color: _muted)),
                  ),
                ],
                const SizedBox(height: 22),
                _hintCard(),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── WIDGETS ─────────────────────────────────────────────────
  Widget _previewCard({
    required GtmInvoiceSettings settings,
    required String currentUrl,
  }) {
    final name = settings.businessName.isEmpty
        ? 'Votre entreprise'
        : settings.businessName;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          const Text('Aperçu du logo',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              color: const Color(0xFFF4F2FA),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _line),
            ),
            clipBehavior: Clip.antiAlias,
            child: _selectedBytes != null
                ? Image.memory(
                    _selectedBytes!,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  )
                : currentUrl.isNotEmpty
                    ? Image.network(
                        currentUrl,
                        key: ValueKey(currentUrl),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => _emptyLogo(),
                      )
                    : _emptyLogo(),
          ),
          const SizedBox(height: 12),
          Text(name,
              style: const TextStyle(
                  fontSize: 14.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
            'Ce logo apparaîtra en haut de vos documents PDF.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _actionsCard({
    required bool hasCurrentLogo,
    required bool hasPending,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickLogo(source: ImageSource.gallery),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galerie',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickLogo(source: ImageSource.camera),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Caméra',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          if (hasPending) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _uploading ? null : _uploadLogo,
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: _uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.cloud_upload_outlined, size: 18),
                label: Text(_uploading ? 'Enregistrement…' : 'Enregistrer',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _uploading
                  ? null
                  : () => setState(() {
                        _selectedBytes = null;
                        _selectedSize = null;
                        _error = null;
                      }),
              child: const Text('Annuler la sélection',
                  style: TextStyle(color: _muted, fontSize: 12.5)),
            ),
          ],
          if (hasCurrentLogo && !hasPending) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _uploading ? null : _removeLogo,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Retirer le logo',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              style: TextButton.styleFrom(foregroundColor: _coral),
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorBox(String message) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _coral.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _coral.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: _coral),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message,
                  style: const TextStyle(fontSize: 12, color: _coral)),
            ),
          ],
        ),
      );

  Widget _hintCard() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _primary.withValues(alpha: 0.15)),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 16, color: _primary),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Formats acceptés : JPG, PNG, WebP · 5 Mo max · ratio recommandé 1:1.',
                style: TextStyle(fontSize: 11, color: _muted),
              ),
            ),
          ],
        ),
      );

  Widget _emptyLogo() => const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined,
              size: 46, color: Color(0xFF9A91B1)),
          SizedBox(height: 8),
          Text('Aucun logo',
              style: TextStyle(color: _muted, fontSize: 12)),
        ],
      );

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Abandonner ?'),
        content: const Text(
            'Le logo sélectionné n\'a pas été enregistré.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Abandonner',
                style: TextStyle(
                    color: _coral, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}
