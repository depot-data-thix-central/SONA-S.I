// ============================================================================
// SONA TEST LAB — Widgets partagés · Édition Ultra Avancée
// Fichier : test_lab_widgets.dart  (remplacement direct)
//
// Dépendances : flutter_riverpod, image_picker, video_player, pdf, printing,
//               url_launcher (+ vos modules core/repository)
//
// Nouveautés :
//  • TlMedia : galerie photos + vidéos, visionneuse plein écran (swipe, zoom),
//    lecteur vidéo intégré (seek, mute, buffering), ajout via bottom sheet
//    (galerie multi-photos, caméra, vidéo), validations taille/format/durée,
//    progression d’envoi, ouverture externe & copie de lien, shimmer, états
//    vides/erreur brandés. API inchangée : TlMedia(folder:, canAdd:).
//  • TlStats : formule de score STRICTEMENT identique + nouveaux indicateurs
//    (prix moyen/min/max, complétion, variantes, meneur A/B).
//  • tlSharePdf : rapport PDF professionnel navy/or — bandeau de couverture,
//    cartes KPI, barres par critère, comparaison A/B avec meneur, retours
//    qualitatifs structurés, analyse IA, limites d’interprétation.
// ============================================================================

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';

// ─────────────────────────────── Palette ────────────────────────────────────

class _C {
  static const navy = Color(0xFF173B69);
  static const navyDeep = Color(0xFF15365F);
  static const steel = Color(0xFF315E8C);
  static const teal = Color(0xFF0E8A7B);
  static const violet = Color(0xFF6C5CE7);
  static const amber = Color(0xFFB97F1F);
  static const gold = Color(0xFFE8D39A);
  static const goldDeep = Color(0xFFC9A24B);
  static const field = Color(0xFFF8F9FC);
  static const tile = Color(0xFFF2F5F9);
  static const shimmerHi = Color(0xFFE9EEF5);
  static const amberBg = Color(0xFFFFF8EA);
  static const amberLine = Color(0xFFF0DFB9);
  static const amberInk = Color(0xFF775B2A);
}

// ============================================================================
// MEDIA MANAGER — TlMedia (API compatible : folder, canAdd)
// ============================================================================

class TlMedia extends ConsumerStatefulWidget {
  const TlMedia({
    super.key,
    required this.folder,
    this.canAdd = false,
  });

  final String folder;
  final bool canAdd;

  @override
  ConsumerState<TlMedia> createState() => _MediaState();
}

class _MediaState extends ConsumerState<TlMedia> {
  late Future<List<({String name, String url})>> _items;

  bool _busy = false;
  String _busyLabel = '';

  final ImagePicker _picker = ImagePicker();

  static const _imageExt = {'jpg', 'jpeg', 'png', 'webp', 'heic'};
  static const _videoExt = {'mp4', 'mov', 'webm', 'm4v'};
  static const int _maxPhotoSize = 50 * 1024 * 1024;
  static const int _maxVideoSize = 200 * 1024 * 1024;
  static const int _maxVideoSeconds = 190;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = ref.read(tlRepoProvider).media(widget.folder);
  }

  @override
  void didUpdateWidget(covariant TlMedia oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.folder != widget.folder) _load();
  }

  Future<void> _refresh() async {
    final next = ref.read(tlRepoProvider).media(widget.folder);
    setState(() => _items = next);
    try {
      await next;
    } catch (_) {
      // L’erreur est affichée par le FutureBuilder.
    }
  }

  bool _isVideo(String name) =>
      _videoExt.contains(name.split('.').last.toLowerCase());

  String _fmtSize(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';

  void _message(String text, {Color? color, IconData? icon}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 9),
            ],
            Expanded(
                child: Text(text, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color ?? _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ── Ajout de médias ──

  void _addSheet() {
    if (_busy) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42, height: 4,
                decoration: BoxDecoration(
                    color: TlUi.line,
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Ajouter un média',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: TlUi.ink)),
              ),
              const SizedBox(height: 12),
              _sheetOption(
                Icons.photo_library_outlined,
                _C.violet,
                'Photos depuis la galerie',
                'Sélection multiple · JPG, PNG, WEBP · 50 Mo max',
                () {
                  Navigator.pop(ctx);
                  _addPhotos();
                },
              ),
              _sheetOption(
                Icons.photo_camera_outlined,
                _C.teal,
                'Prendre une photo',
                'Capture directe avec l’appareil photo',
                () {
                  Navigator.pop(ctx);
                  _takePhoto();
                },
              ),
              _sheetOption(
                Icons.videocam_outlined,
                _C.steel,
                'Vidéo de démonstration',
                'MP4, MOV, WebM · 200 Mo max · 3 minutes max',
                () {
                  Navigator.pop(ctx);
                  _addVideo();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetOption(IconData icon, Color color, String title, String sub,
      VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: _C.field,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: TlUi.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 19, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: TlUi.ink)),
                      const SizedBox(height: 2),
                      Text(sub,
                          style: const TextStyle(
                              fontSize: 10.5, color: TlUi.soft)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: TlUi.soft),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addPhotos() async {
    if (_busy) return;
    try {
      final selected = await _picker.pickMultiImage(
          imageQuality: 80, maxWidth: 1600);
      if (!mounted || selected.isEmpty) return;
      await _uploadPhotos(selected);
    } catch (e) {
      _message('Sélection impossible : $e', color: TlUi.coral);
    }
  }

  Future<void> _takePhoto() async {
    if (_busy) return;
    try {
      final shot = await _picker.pickImage(
          source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
      if (!mounted || shot == null) return;
      await _uploadPhotos([shot]);
    } catch (e) {
      _message('Caméra indisponible : $e', color: TlUi.coral);
    }
  }

  Future<void> _uploadPhotos(List<XFile> files) async {
    final valid = <XFile>[];
    for (final f in files) {
      final ext = f.name.split('.').last.toLowerCase();
      if (!_imageExt.contains(ext)) continue;
      final size = await f.length();
      if (!mounted) return;
      if (size > _maxPhotoSize) {
        _message('${f.name} dépasse 50 Mo.', color: TlUi.coral);
        continue;
      }
      valid.add(f);
    }
    if (valid.isEmpty) {
      _message('Aucune photo valide sélectionnée.', color: TlUi.coral);
      return;
    }

    setState(() => _busy = true);
    int ok = 0, failed = 0;
    try {
      for (var i = 0; i < valid.length; i++) {
        if (mounted) {
          setState(() =>
              _busyLabel = 'Envoi des photos · ${i + 1}/${valid.length}');
        }
        try {
          await ref.read(tlRepoProvider).upload(widget.folder, valid[i]);
          ok++;
        } catch (e) {
          failed++;
          debugPrint('Erreur envoi ${valid[i].name}: $e');
        }
      }
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      _message(
        failed == 0
            ? '$ok photo(s) ajoutée(s) avec succès.'
            : '$ok photo(s) ajoutée(s), $failed échec(s).',
        color: failed == 0 ? null : _C.amber,
        icon: Icons.check_circle_outline_rounded,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addVideo() async {
    if (_busy) return;
    try {
      final file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 3),
      );
      if (file == null || !mounted) return;

      final ext = file.name.split('.').last.toLowerCase();
      if (!_videoExt.contains(ext)) {
        _message('Format non pris en charge. Utilisez MP4, MOV ou WebM.',
            color: TlUi.coral);
        return;
      }
      final size = await file.length();
      if (!mounted) return;
      if (size > _maxVideoSize) {
        _message('Vidéo trop lourde : ${_fmtSize(size)} (max 200 Mo).',
            color: TlUi.coral);
        return;
      }

      setState(() {
        _busy = true;
        _busyLabel = 'Vérification de la vidéo…';
      });

      VideoPlayerController? c;
      try {
        c = VideoPlayerController.file(File(file.path));
        await c.initialize().timeout(const Duration(seconds: 15));
        if (c.value.duration.inSeconds > _maxVideoSeconds) {
          await c.dispose();
          if (mounted) {
            _message('Vidéo trop longue. Maximum : 3 minutes.',
                color: TlUi.coral);
          }
          return;
        }
        await c.dispose();
      } catch (_) {
        try {
          await c?.dispose();
        } catch (_) {}
        if (mounted) {
          _message('Vidéo illisible ou format non pris en charge.',
              color: TlUi.coral);
        }
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }

      if (!mounted) return;
      setState(() {
        _busy = true;
        _busyLabel = 'Envoi de la vidéo…';
      });
      await ref.read(tlRepoProvider).upload(widget.folder, file);
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      _message('Vidéo ajoutée avec succès.',
          icon: Icons.videocam_rounded);
    } catch (e) {
      _message('Envoi impossible : $e', color: TlUi.coral);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openExternal(String url) async {
    try {
      final opened = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!opened) _message('Impossible d’ouvrir ce média.');
    } catch (_) {
      _message('Lien du média indisponible.', color: TlUi.coral);
    }
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<({String name, String url})>>(
      future: _items,
      builder: (context, snap) {
        final loading = snap.connectionState == ConnectionState.waiting;
        final items = snap.data ?? const <({String name, String url})>[];
        final photos =
            items.where((m) => !_isVideo(m.name)).toList();
        final videos = items.where((m) => _isVideo(m.name)).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (items.isNotEmpty) ...[
              Row(
                children: [
                  _countPill(Icons.photo_library_outlined,
                      '${photos.length} photo(s)', _C.violet),
                  const SizedBox(width: 7),
                  _countPill(Icons.videocam_outlined,
                      '${videos.length} vidéo(s)', _C.teal),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Recharger',
                    visualDensity: VisualDensity.compact,
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded,
                        size: 17, color: TlUi.soft),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (var i = 0; i < photos.length; i++)
                    _photoTile(photos, i),
                  for (final video in videos) _videoTile(video),
                ],
              ),
            ],

            if (loading && items.isEmpty)
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: const [
                  _TlShimmer(width: 84, height: 84, radius: 12),
                  _TlShimmer(width: 84, height: 84, radius: 12),
                  _TlShimmer(width: 84, height: 84, radius: 12),
                ],
              ),

            if (snap.hasError)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _C.amberBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _C.amberLine),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off_outlined,
                        size: 17, color: _C.amber),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Médias momentanément indisponibles.',
                          style: TextStyle(
                              color: _C.amberInk, fontSize: 11.5)),
                    ),
                    TextButton(
                      onPressed: _refresh,
                      child: const Text('Réessayer',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _C.steel)),
                    ),
                  ],
                ),
              ),

            if (items.isEmpty && !loading && !snap.hasError)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: _C.field,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: TlUi.line),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.perm_media_outlined,
                        size: 26, color: TlUi.soft),
                    const SizedBox(height: 6),
                    Text(
                      widget.canAdd
                          ? 'Ajoutez des photos ou une vidéo de votre expérience.'
                          : 'Aucun média ajouté pour le moment.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: TlUi.soft, fontSize: 11.5),
                    ),
                  ],
                ),
              ),

            if (widget.canAdd) ...[
              const SizedBox(height: 12),
              if (_busy) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: const LinearProgressIndicator(
                    minHeight: 6,
                    backgroundColor: _C.tile,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(_C.goldDeep),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const SizedBox(
                      width: 13, height: 13,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _C.navy),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_busyLabel,
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _C.navy)),
                    ),
                  ],
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _addSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: _C.navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13)),
                    ),
                    icon: const Icon(Icons.add_photo_alternate_outlined,
                        size: 18, color: _C.gold),
                    label: const Text('Ajouter photo / vidéo',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'JPG, PNG, WEBP, HEIC · 50 Mo — MP4, MOV, WebM · 200 Mo · 3 min max.',
                  style: TextStyle(color: TlUi.soft, fontSize: 10),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _countPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _photoTile(List<({String name, String url})> photos, int index) {
    final media = photos[index];
    return InkWell(
      onTap: () => showDialog<void>(
        context: context,
        barrierColor: Colors.black.withOpacity(0.94),
        builder: (_) => _TlPhotoViewer(
          photos: photos,
          initialIndex: index,
          onExternal: _openExternal,
        ),
      ),
      borderRadius: BorderRadius.circular(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 84,
          height: 84,
          child: Stack(fit: StackFit.expand, children: [
            Image.network(
              media.url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: _C.tile,
                child: const Icon(Icons.broken_image_outlined,
                    color: TlUi.soft, size: 24),
              ),
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const _TlShimmer(width: 84, height: 84),
            ),
            const Positioned(
              right: 4, bottom: 4,
              child: Icon(Icons.zoom_in_rounded,
                  color: Colors.white,
                  size: 16,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _videoTile(({String name, String url}) media) {
    return InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) =>
            _TlVideoDialog(video: media, onExternal: _openExternal),
      ),
      borderRadius: BorderRadius.circular(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_C.navyDeep, _C.steel],
            ),
            border: Border.all(color: TlUi.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.play_circle_fill_rounded,
                  size: 28, color: Colors.white),
              SizedBox(height: 3),
              Text('VIDÉO',
                  style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: _C.gold,
                      letterSpacing: 0.8)),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Shimmer ────────────────────────────────────────

class _TlShimmer extends StatefulWidget {
  const _TlShimmer({this.width, this.height, this.radius = 0});
  final double? width;
  final double? height;
  final double radius;

  @override
  State<_TlShimmer> createState() => _TlShimmerState();
}

class _TlShimmerState extends State<_TlShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + 3.2 * t, -0.3),
              end: Alignment(-0.6 + 3.2 * t, 0.3),
              colors: const [_C.tile, _C.shimmerHi, _C.tile],
              stops: const [0.25, 0.5, 0.75],
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────── Visionneuse photos ─────────────────────────────

class _TlPhotoViewer extends StatefulWidget {
  const _TlPhotoViewer({
    required this.photos,
    required this.initialIndex,
    required this.onExternal,
  });
  final List<({String name, String url})> photos;
  final int initialIndex;
  final Future<void> Function(String url) onExternal;

  @override
  State<_TlPhotoViewer> createState() => _TlPhotoViewerState();
}

class _TlPhotoViewerState extends State<_TlPhotoViewer> {
  late final PageController _page =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.photos[_index];
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text('${_index + 1}/${widget.photos.length}',
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                tooltip: 'Copier le lien',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: current.url));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Lien copié.',
                          style: TextStyle(fontSize: 12.5)),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: _C.navyDeep,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                },
                icon: const Icon(Icons.link_rounded,
                    color: Colors.white70, size: 20),
              ),
              IconButton(
                tooltip: 'Ouvrir dans le navigateur',
                onPressed: () => widget.onExternal(current.url),
                icon: const Icon(Icons.open_in_new_rounded,
                    color: Colors.white70, size: 19),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          Flexible(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PageView.builder(
                controller: _page,
                itemCount: widget.photos.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  minScale: 0.7,
                  maxScale: 5,
                  child: Center(
                    child: Image.network(
                      widget.photos[i].url,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const SizedBox(
                              height: 260,
                              child: Center(
                                child: CircularProgressIndicator(
                                    color: _C.gold, strokeWidth: 2),
                              ),
                            ),
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 250,
                        child: Center(
                          child: Icon(Icons.broken_image_outlined,
                              color: Colors.white, size: 40),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.photos.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _index ? _C.gold : Colors.white30,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Lecteur vidéo ──────────────────────────────────

class _TlVideoDialog extends StatefulWidget {
  const _TlVideoDialog({required this.video, required this.onExternal});
  final ({String name, String url}) video;
  final Future<void> Function(String url) onExternal;

  @override
  State<_TlVideoDialog> createState() => _TlVideoDialogState();
}

class _TlVideoDialogState extends State<_TlVideoDialog> {
  late final VideoPlayerController _c =
      VideoPlayerController.networkUrl(Uri.parse(widget.video.url));
  bool _ready = false;
  bool _error = false;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().timeout(const Duration(seconds: 20)).then((_) {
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

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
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
                  const Icon(Icons.videocam_outlined,
                      color: _C.teal, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.video.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: TlUi.ink)),
                  ),
                  IconButton(
                    tooltip: 'Ouvrir dans le navigateur',
                    onPressed: () => widget.onExternal(widget.video.url),
                    icon: const Icon(Icons.open_in_new_rounded,
                        color: TlUi.soft, size: 18),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded,
                        color: TlUi.soft, size: 20),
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
                            child: Text(
                                'Lecture impossible pour cette vidéo.',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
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
                    final pos =
                        value.position.inMilliseconds.clamp(0, max(1, total));
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: _C.teal,
                            inactiveTrackColor: _C.teal.withOpacity(0.15),
                            thumbColor: _C.gold,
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
                            onChanged: (v) =>
                                _c.seekTo(Duration(milliseconds: v.round())),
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
                                    color: TlUi.soft)),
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
}

// ============================================================================
// TEST LAB STATISTICS — TlStats (formule de score INCHANGÉE + enrichissements)
// ============================================================================

/// Score exploratoire :
/// - Moyenne normalisée des quatre critères.
/// - Part des réponses sans problème signalé.
///
/// Ce score ne représente pas une probabilité de succès commercial.
class TlStats {
  TlStats(this.rows);

  final List<Map<String, dynamic>> rows;

  int get n => rows.length;

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  double avg(String key) {
    final values = rows
        .map((row) => row[key])
        .where((value) => value != null)
        .map(_number)
        .where((value) => value >= 1 && value <= 5)
        .toList();

    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  int get problems {
    return rows.where((row) => row['had_problem'] == true).length;
  }

  int get validProblemAnswers {
    return rows.where((row) => row['had_problem'] is bool).length;
  }

  double get problemRate {
    if (validProblemAnswers == 0) return 0;
    return problems / validProblemAnswers;
  }

  int get validScore {
    final criteria = tlCriteria.keys.map(avg).toList();

    if (criteria.any((value) => value == 0) ||
        validProblemAnswers == 0) {
      return 0;
    }

    final normalized = criteria.fold<double>(
      0,
      (sum, value) => sum + (value - 1) / 4,
    );

    final noProblemRate = 1 - problemRate;

    return ((normalized + noProblemRate) / 5 * 100)
        .round()
        .clamp(0, 100);
  }

  int get score => validScore;

  int get answeredCriteria {
    return tlCriteria.keys
        .where((key) => rows.any((row) {
              final value = row[key];
              return value is num && value >= 1 && value <= 5;
            }))
        .length;
  }

  List<double> get _prices {
    final values = <double>[];
    for (final row in rows) {
      final price = row['price'];
      if (price == null) continue;
      final value = _number(price);
      if (value >= 0) values.add(value);
    }
    values.sort();
    return values;
  }

  double? get medianPrice {
    final values = _prices;
    if (values.isEmpty) return null;
    final middle = values.length ~/ 2;
    if (values.length.isOdd) return values[middle];
    return (values[middle - 1] + values[middle]) / 2;
  }

  // ── Enrichissements (additifs, sans impact sur le score) ──

  List<double> get _positivePrices =>
      _prices.where((value) => value > 0).toList();

  int get priceCount => _positivePrices.length;

  double? get avgPrice {
    final values = _positivePrices;
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? get minPrice =>
      _positivePrices.isEmpty ? null : _positivePrices.first;

  double? get maxPrice =>
      _positivePrices.isEmpty ? null : _positivePrices.last;

  double get completion =>
      tlCriteria.isEmpty ? 0 : answeredCriteria / tlCriteria.length;

  Map<String, double> get criterionAverages =>
      {for (final key in tlCriteria.keys) key: avg(key)};

  TlStats variant(String letter) => TlStats(rows
      .where((row) =>
          row['variant']?.toString().toUpperCase() == letter.toUpperCase())
      .toList());

  String? get leader {
    final a = variant('A');
    final b = variant('B');
    if (a.n == 0 || b.n == 0 || a.score == b.score) return null;
    return a.score > b.score ? 'A' : 'B';
  }

  List<String> lines() {
    if (n == 0) return ['Aucune réponse enregistrée.'];

    return [
      'Score exploratoire : $score/100',
      'Réponses reçues : $n',
      'Critères renseignés : $answeredCriteria/${tlCriteria.length}',
      for (final entry in tlCriteria.entries)
        '${entry.value} : ${avg(entry.key).toStringAsFixed(1)}/5',
      'Problèmes signalés : $problems/$validProblemAnswers',
      'Taux de problèmes : ${(problemRate * 100).toStringAsFixed(1)} %',
      if (medianPrice != null)
        'Prix médian proposé : ${medianPrice!.toStringAsFixed(2)} USD',
    ];
  }
}

// ============================================================================
// PDF REPORT — Rapport brandé SONA TEST LAB (signature inchangée)
// ============================================================================

Future<void> tlSharePdf(
  TlCampaign c,
  int accepted,
  List<Map<String, dynamic>> rows,
  String? analysis,
) async {
  final regular = await PdfGoogleFonts.notoSansRegular();
  final bold = await PdfGoogleFonts.notoSansBold();

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );

  // Palette PDF
  final navy = PdfColor.fromInt(0xFF173B69);
  final navyDeep = PdfColor.fromInt(0xFF15365F);
  final steel = PdfColor.fromInt(0xFF315E8C);
  final teal = PdfColor.fromInt(0xFF0E8A7B);
  final violet = PdfColor.fromInt(0xFF6C5CE7);
  final amber = PdfColor.fromInt(0xFFB97F1F);
  final gold = PdfColor.fromInt(0xFFC9A24B);
  final ink = PdfColor.fromInt(0xFF26364B);
  final soft = PdfColor.fromInt(0xFF5B6B7F);
  final line = PdfColor.fromInt(0xFFE3E9F1);
  final tile = PdfColor.fromInt(0xFFF2F5F9);
  final lightNavy = PdfColor.fromInt(0xFFF1F5FA);
  final amberBg = PdfColor.fromInt(0xFFFFF8EA);
  final amberLine = PdfColor.fromInt(0xFFF0DFB9);
  final violetBg = PdfColor.fromInt(0xFFF3F1FD);
  final violetLine = PdfColor.fromInt(0xFFD9D2F7);
  final coral = PdfColor.fromInt(0xFFD9534F);

  final stats = TlStats(rows);
  final responseRate = accepted <= 0
      ? 0
      : (stats.n * 100 / accepted).clamp(0, 100).round();
  final scoreColor =
      stats.score < 40 ? coral : (stats.score < 70 ? amber : teal);

  String fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  final now = DateTime.now();
  final start = DateTime.tryParse(c.text('starts_on'));
  final end = DateTime.tryParse(c.text('ends_on'));

  // ── Helpers de mise en page ──

  pw.Widget sectionTitle(String number, String title, PdfColor color) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Container(
                width: 22,
                height: 22,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: color,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Text(number,
                    style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white)),
              ),
              pw.SizedBox(width: 8),
              pw.Text(title,
                  style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: navy)),
            ],
          ),
          pw.SizedBox(height: 5),
          pw.Container(height: 2, width: 60, color: gold),
        ],
      ),
    );
  }

  List<pw.Widget> paragraphSection(
      String number, String title, PdfColor color, Iterable<String> lines) {
    final content =
        lines.where((l) => l.trim().isNotEmpty).toList();
    if (content.isEmpty) return [];
    return [
      sectionTitle(number, title, color),
      for (final l in content)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Paragraph(
            text: l,
            style: pw.TextStyle(fontSize: 10, lineSpacing: 3, color: ink),
          ),
        ),
    ];
  }

  pw.Widget kpi(String label, String value, PdfColor color) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: lightNavy,
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: line),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label,
                style: pw.TextStyle(fontSize: 7.5, color: soft)),
            pw.SizedBox(height: 4),
            pw.Text(value,
                style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: color)),
          ],
        ),
      ),
    );
  }

  pw.Widget bar(String label, double value, double max, PdfColor color) {
    const barWidth = 150.0;
    final ratio = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(label,
                style: pw.TextStyle(fontSize: 9.5, color: ink)),
          ),
          pw.SizedBox(
            width: barWidth,
            height: 7,
            child: pw.Stack(
              children: [
                pw.Container(width: barWidth, height: 7, color: tile),
                pw.Container(
                    width: barWidth * ratio, height: 7, color: color),
              ],
            ),
          ),
          pw.SizedBox(width: 8),
          pw.SizedBox(
            width: 42,
            child: pw.Text(
              value == 0 ? '—' : '${value.toStringAsFixed(1)}/5',
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: value == 0 ? soft : color),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget metaChip(String text) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(right: 6, bottom: 4),
      padding:
          const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF2E5A8C),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Text(text,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.white)),
    );
  }

  pw.Widget variantBlock(String letter, PdfColor color) {
    final v = stats.variant(letter);
    final name = c.text('variant_${letter.toLowerCase()}');
    final isLeader = stats.leader == letter;
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: color, width: 1.2),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              children: [
                pw.Container(
                  width: 18,
                  height: 18,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                      color: color, shape: pw.BoxShape.circle),
                  child: pw.Text(letter,
                      style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white)),
                ),
                pw.SizedBox(width: 6),
                pw.Expanded(
                  child: pw.Text(
                      name.isEmpty ? 'Version $letter' : name,
                      maxLines: 1,
                      style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: color)),
                ),
                if (isLeader)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: pw.BoxDecoration(
                      color: gold,
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Text('EN TÊTE',
                        style: pw.TextStyle(
                            fontSize: 6.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white)),
                  ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Text('${v.n} retour(s) · Score ${v.score}/100',
                style: pw.TextStyle(fontSize: 9, color: ink)),
            if (v.medianPrice != null)
              pw.Text(
                  'Prix médian : ${v.medianPrice!.toStringAsFixed(2)} USD',
                  style: pw.TextStyle(fontSize: 9, color: ink)),
            pw.Text(
                'Taux de problèmes : ${(v.problemRate * 100).toStringAsFixed(1)} %',
                style: pw.TextStyle(fontSize: 9, color: ink)),
            pw.SizedBox(height: 5),
            for (final entry in tlCriteria.entries)
              pw.Text(
                  '${entry.value} : ${v.avg(entry.key) == 0 ? '—' : '${v.avg(entry.key).toStringAsFixed(1)}/5'}',
                  style: pw.TextStyle(fontSize: 8.5, color: soft)),
          ],
        ),
      ),
    );
  }

  // ── Contenu ──

  final methodology = <String>[
    if (tlTypes[c.text('test_type')] != null)
      'Type de test : ${tlTypes[c.text('test_type')]}',
    'Lieu : ${[c.text('city'), c.text('country')].where((e) => e.isNotEmpty).join(', ')}',
    if (c.text('venue').isNotEmpty) 'Point de test : ${c.text('venue')}',
    if (c.text('remote_channel').isNotEmpty)
      'Canal à distance : ${c.text('remote_channel')}',
    if (start != null || end != null)
      'Calendrier : ${start != null ? fmtDate(start) : '…'} → ${end != null ? fmtDate(end) : '…'}',
    if (c.text('age_min').isNotEmpty)
      'Âge ciblé : ${c.text('age_min')} – ${c.text('age_max').isEmpty ? '+' : c.text('age_max')} ans',
    c.text('instructions'),
  ];

  final limitations = [
    'Échantillon analysé : ${stats.n} réponse(s).',
    'Participants retenus : $accepted.',
    'Taux de réponse : $responseRate %.',
    'Les résultats décrivent les participants ayant répondu et ne représentent pas nécessairement l’ensemble du marché.',
    'Le score exploratoire ne constitue pas une probabilité de réussite commerciale.',
    'Une intention d’achat ne garantit pas une vente réelle.',
    'Les prix proposés sont déclaratifs et ne constituent pas une preuve de disposition réelle à payer.',
  ];

  doc.addPage(
    pw.MultiPage(
      maxPages: 100,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (context) => context.pageNumber == 1
          ? pw.SizedBox()
          : pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Text('SONA TEST LAB',
                          style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: navy,
                              letterSpacing: 1.2)),
                      pw.Spacer(),
                      pw.Text('RAPPORT DE VALIDATION',
                          style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: gold)),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(height: 1.5, color: line),
                ],
              ),
            ),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                'SONA TEST LAB · Product Testing & Market Validation',
                style: pw.TextStyle(fontSize: 7.5, color: soft),
              ),
            ),
            pw.Text(
              'Page ${context.pageNumber} / ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 7.5, color: soft),
            ),
          ],
        ),
      ),
      build: (_) => [
        // ── Bandeau de couverture ──
        pw.Container(
          padding: const pw.EdgeInsets.all(18),
          decoration: pw.BoxDecoration(
            color: navyDeep,
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('SONA TEST LAB · RAPPORT DE VALIDATION',
                  style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: gold,
                      letterSpacing: 1.4)),
              pw.SizedBox(height: 8),
              pw.Text(c.name,
                  style: pw.TextStyle(
                      fontSize: 19,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white)),
              pw.SizedBox(height: 4),
              pw.Text(c.text('product'),
                  style: pw.TextStyle(
                      fontSize: 10.5,
                      color: PdfColor.fromInt(0xFFC7D3E2))),
              pw.SizedBox(height: 10),
              pw.Wrap(
                children: [
                  metaChip(tlCategories[c.category] ?? c.category),
                  if (c.text('city').isNotEmpty) metaChip(c.text('city')),
                  metaChip(tlStatuses[c.status] ?? c.status),
                  if (c.isAb) metaChip('Test A/B'),
                  metaChip('Généré le ${fmtDate(now)}'),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),

        // ── Cartes KPI ──
        pw.Row(
          children: [
            kpi('SCORE EXPLORATOIRE', '${stats.score}/100', scoreColor),
            pw.SizedBox(width: 8),
            kpi('RÉPONSES REÇUES', '${stats.n}', navy),
            pw.SizedBox(width: 8),
            kpi('TAUX DE RÉPONSE', '$responseRate %', steel),
            pw.SizedBox(width: 8),
            kpi(
                'PRIX MÉDIAN',
                stats.medianPrice == null
                    ? '—'
                    : '${stats.medianPrice!.toStringAsFixed(2)} USD',
                gold),
          ],
        ),

        // ── 1. Présentation ──
        ...paragraphSection('1', 'Présentation du produit', steel, [
          'Produit ou service : ${c.text('product')}',
          'Catégorie : ${tlCategories[c.category] ?? c.category}',
          c.text('description'),
          if (c.text('reward').isNotEmpty)
            'Récompense proposée : ${c.text('reward')}',
          if (c.text('safety_info').isNotEmpty)
            'Informations de sécurité : ${c.text('safety_info')}',
        ]),

        // ── 2. Objectif ──
        ...paragraphSection('2', 'Objectif du test', teal, [
          c.text('objective'),
        ]),

        // ── 3. Méthodologie ──
        ...paragraphSection('3', 'Méthodologie', navy, methodology),

        // ── 4. Participation ──
        ...paragraphSection('4', 'Participation', teal, [
          'Places disponibles : ${c.seats}',
          'Participants retenus : $accepted',
          'Réponses reçues : ${stats.n}',
          'Taux de réponse : $responseRate %',
        ]),

        // ── 5. Résultats quantitatifs ──
        sectionTitle('5', 'Résultats quantitatifs', navy),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: lightNavy,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: line),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('${stats.score}',
                      style: pw.TextStyle(
                          fontSize: 26,
                          fontWeight: pw.FontWeight.bold,
                          color: scoreColor)),
                  pw.Text(' /100',
                      style: pw.TextStyle(fontSize: 11, color: soft)),
                  pw.SizedBox(width: 14),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Indice de validation exploratoire',
                            style: pw.TextStyle(
                                fontSize: 9.5,
                                fontWeight: pw.FontWeight.bold,
                                color: ink)),
                        pw.SizedBox(height: 5),
                        pw.SizedBox(
                          height: 8,
                          child: pw.Stack(
                            children: [
                              pw.Container(height: 8, color: tile),
                              pw.FractionallySizedBox(
                                alignment: pw.Alignment.centerLeft,
                                widthFactor: stats.score / 100,
                                child: pw.Container(
                                    height: 8, color: scoreColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              for (final entry in tlCriteria.entries)
                bar(entry.value, stats.avg(entry.key), 5, teal),
              pw.SizedBox(height: 6),
              pw.Text(
                'Problèmes signalés : ${stats.problems}/${stats.validProblemAnswers} '
                '(${(stats.problemRate * 100).toStringAsFixed(1)} %)',
                style: pw.TextStyle(fontSize: 9.5, color: ink),
              ),
              if (stats.avgPrice != null)
                pw.Text(
                  'Prix déclaré : moyenne ${stats.avgPrice!.toStringAsFixed(2)} USD · '
                  'médiane ${stats.medianPrice!.toStringAsFixed(2)} USD · '
                  'étendue ${stats.minPrice!.toStringAsFixed(2)} – ${stats.maxPrice!.toStringAsFixed(2)} USD '
                  '(${stats.priceCount} réponse(s))',
                  style: pw.TextStyle(fontSize: 9.5, color: ink),
                ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Score exploratoire uniquement : il ne représente pas une probabilité de réussite commerciale.',
                style: pw.TextStyle(
                    fontSize: 8, color: soft, fontItalic: regular),
              ),
            ],
          ),
        ),

        // ── 6. Comparaison A/B ──
        if (c.isAb) ...[
          sectionTitle('6', 'Comparaison A/B', violet),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              variantBlock('A', steel),
              pw.SizedBox(width: 10),
              variantBlock('B', violet),
            ],
          ),
          if (stats.leader != null)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 8),
              child: pw.Text(
                'La version ${stats.leader} obtient le score exploratoire le plus élevé. '
                'Écart indicatif : vérifiez la taille des échantillons avant toute décision.',
                style: pw.TextStyle(fontSize: 9, color: ink),
              ),
            ),
        ],

        // ── 7. Retours qualitatifs ──
        sectionTitle('7', 'Retours qualitatifs des participants', steel),
        if (rows.isEmpty)
          pw.Text('Aucun retour qualitatif enregistré.',
              style: pw.TextStyle(fontSize: 9.5, color: soft))
        else
          for (var i = 0; i < rows.length; i++)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border(
                  left: pw.BorderSide(color: gold, width: 3),
                  top: pw.BorderSide(color: line),
                  right: pw.BorderSide(color: line),
                  bottom: pw.BorderSide(color: line),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Text('Participant ${i + 1}',
                          style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: navy)),
                      pw.Spacer(),
                      if (rows[i]['variant'] != null)
                        pw.Text('Version ${rows[i]['variant']}',
                            style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: violet)),
                    ],
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    [
                      if (rows[i]['had_problem'] == true)
                        'Problème signalé : oui',
                      if (rows[i]['had_problem'] == false)
                        'Problème signalé : non',
                      if (rows[i]['price'] != null &&
                          rows[i]['price'].toString().isNotEmpty)
                        'Prix proposé : ${rows[i]['price']} USD',
                    ].join(' · '),
                    style: pw.TextStyle(fontSize: 8.5, color: soft),
                  ),
                  if ((rows[i]['liked']?.toString() ?? '').isNotEmpty) ...[
                    pw.SizedBox(height: 5),
                    pw.Text('Apprécié',
                        style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: teal)),
                    pw.Paragraph(
                      text: rows[i]['liked'].toString(),
                      style: pw.TextStyle(
                          fontSize: 9.5, lineSpacing: 2.5, color: ink),
                    ),
                  ],
                  if ((rows[i]['improve']?.toString() ?? '').isNotEmpty) ...[
                    pw.SizedBox(height: 3),
                    pw.Text('À améliorer',
                        style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: amber)),
                    pw.Paragraph(
                      text: rows[i]['improve'].toString(),
                      style: pw.TextStyle(
                          fontSize: 9.5, lineSpacing: 2.5, color: ink),
                    ),
                  ],
                ],
              ),
            ),

        // ── 8. Analyse SONA IA ──
        sectionTitle('8', 'Analyse SONA IA', violet),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: violetBg,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: violetLine),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final l in (analysis?.split('\n') ??
                  ['Analyse SONA IA non encore générée.']))
                if (l.trim().isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 4),
                    child: pw.Paragraph(
                      text: l,
                      style: pw.TextStyle(
                          fontSize: 9.5, lineSpacing: 3, color: ink),
                    ),
                  ),
            ],
          ),
        ),

        // ── 9. Limites ──
        sectionTitle('9', 'Limites et précautions d’interprétation', amber),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: amberBg,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: amberLine),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final l in limitations)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('•  ',
                          style: pw.TextStyle(
                              fontSize: 9.5,
                              fontWeight: pw.FontWeight.bold,
                              color: amber)),
                      pw.Expanded(
                        child: pw.Paragraph(
                          text: l,
                          style: pw.TextStyle(
                              fontSize: 9.5, lineSpacing: 2.5, color: ink),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        pw.SizedBox(height: 18),
        pw.Container(height: 2, color: gold),
        pw.SizedBox(height: 6),
        pw.Text(
          'SONA TEST LAB · Product Testing & Market Validation — Rapport généré le ${fmtDate(now)}.',
          style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: navy),
        ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await doc.save(),
    filename: 'testlab-${c.id}.pdf',
  );
}
