// lib/presentation/thix_ia/pages/documents_page.dart
//
// SONA S.I — Studio documents (Lot 3 refonte White Frosted Glass).
// Cahier des charges : §4.10 (générer, réutiliser les données validées,
// placeholders), §1.3 / AC-13 (pas d'action non connectée), §8 (design).
//
// Logique métier préservée : import FilePicker (pdf/docx/xlsx/png/jpg),
// documentsProvider.upload/refresh, liste ProjectDocument (statut, chunks).
// Ajouts : génération PDF via DocumentGenerationService puis upload réel,
// ouverture via URL signée (bucket thix-documents), recherche/filtre, états.
// Pas de suppression : deleteDocument lève UnimplementedError (AC-13).

import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/sona_glass.dart';
import '../models/document.dart';
import '../providers/analysis_provider.dart';
import '../providers/document_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/document_generation_service.dart';

class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  static const _maxBytes = 25 * 1024 * 1024; // limite repo conservée
  static const _allowed = ['pdf', 'docx', 'xlsx', 'png', 'jpg'];

  bool _uploading = false;
  bool _generating = false;
  String _query = '';
  String _filter = 'all';
  Timer? _poll;
  List<ProjectDocument> _lastDocs = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncPolling(ref.read(documentsProvider).value ?? const []);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _syncPolling(List<ProjectDocument> docs) {
    final pending = docs.any((d) =>
        d.status == DocumentStatus.uploading || d.status == DocumentStatus.processing);
    if (pending && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 10), (_) {
        if (mounted) ref.read(documentsProvider.notifier).refresh();
      });
    } else if (!pending && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: SonaGlass.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)),
        margin: const EdgeInsets.all(16),
      ));
  }

  Future<void> _pickAndUpload() async {
    if (_uploading) return;
    final result = await FilePicker.platform.pickFiles(
      withData: true, type: FileType.custom, allowedExtensions: _allowed,
    );
    if (result == null || result.files.isEmpty || result.files.first.bytes == null) return;
    final file = result.files.first;
    if (file.bytes!.length > _maxBytes) {
      _toast('Fichier trop volumineux (max 25 Mo).', error: true);
      return;
    }
    setState(() => _uploading = true);
    try {
      await ref.read(documentsProvider.notifier).upload(
        fileName: file.name, bytes: file.bytes!, mimeType: file.extension ?? 'application/pdf',
      );
      _toast('${file.name} uploadé — indexation en cours.');
    } catch (e) {
      _toast('Erreur upload : $e', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openGenerateSheet() async {
    final project = ref.read(activeProjectProvider).value;
    if (project == null) {
      _toast('Sélectionnez un projet pour générer un document.', error: true);
      return;
    }
    final type = await showModalBottomSheet<DocumentType>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl))),
      builder: (_) => _GenerateSheet(projectCode: widget.projectCode),
    );
    if (type == null) return;
    await _generate(type);
  }

  Future<void> _generate(DocumentType type) async {
    if (_generating) return;
    final project = ref.read(activeProjectProvider).value;
    final memory = ref.read(projectMemoryProvider).value;
    if (project == null || memory == null) {
      _toast('Mémoire projet indisponible — ouvrez le projet puis réessayez.', error: true);
      return;
    }
    setState(() => _generating = true);
    try {
      final validated = (ref.read(analysesProvider).value ?? [])
          .where((a) => a.isCompleted).toList();
      final service = ref.read(documentGenerationServiceProvider);
      final Uint8List bytes = await service.generate(
        type: type, project: project, memory: memory, validatedAnalyses: validated,
      );
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await ref.read(documentsProvider.notifier).upload(
        fileName: '${type.filePrefix}_${widget.projectCode}_$stamp.pdf',
        bytes: bytes, mimeType: 'application/pdf',
      );
      _toast('${type.label} généré et ajouté aux documents.');
    } catch (e) {
      _toast('Génération impossible : $e', error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _open(ProjectDocument d) async {
    try {
      final client = ref.read(supabaseClientProvider);
      final url = await client.storage.from('thix-documents').createSignedUrl(d.filePath, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _toast('Ouverture impossible : $e', error: true);
    }
  }

  String _sizeLabel(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo'
      : '${(bytes / 1024).toStringAsFixed(1)} Ko';

  bool _matchFilter(ProjectDocument d) {
    switch (_filter) {
      case 'pdf': return d.isPdf;
      case 'docx': return d.fileType.toLowerCase() == 'docx';
      case 'xlsx': return d.isSpreadsheet;
      case 'image': return ['png', 'jpg', 'jpeg'].contains(d.fileType.toLowerCase());
      default: return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(documentsProvider);
    final project = ref.watch(activeProjectProvider).value;

    final live = docsAsync.value;
    if (live != null) _lastDocs = live;
    final docs = live ?? _lastDocs;

    ref.listen(documentsProvider, (_, next) => _syncPolling(next.value ?? const []));

    final filtered = docs.where(_matchFilter)
        .where((d) => _query.isEmpty || d.fileName.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        toolbarHeight: 64, foregroundColor: SonaGlass.ink,
        flexibleSpace: Container(decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          border: Border(bottom: BorderSide(color: SonaGlass.line)))),
        titleSpacing: 4,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Studio documents', style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser',
              onTap: () => ref.read(documentsProvider.notifier).refresh()),
          const SizedBox(width: 12),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: (_uploading || _generating) ? null : _openGenerateSheet,
        backgroundColor: SonaGlass.deep,
        icon: _generating
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.auto_awesome_rounded, color: Colors.white),
        label: Text(_generating ? 'Génération…' : 'Générer', style: SonaGlass.label(size: 12.5, c: Colors.white)),
      ),
      body: SonaScene(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(SonaGlass.rSm),
                          border: Border.all(color: SonaGlass.line)),
                        child: TextField(
                          onChanged: (v) => setState(() => _query = v),
                          style: SonaGlass.body(size: 13, c: SonaGlass.ink),
                          decoration: InputDecoration(
                            icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft),
                            hintText: 'Rechercher un document…',
                            hintStyle: SonaGlass.body(size: 12.5),
                            border: InputBorder.none, isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      icon: Icons.upload_file_rounded, label: 'Importer un document',
                      onTap: _uploading ? () {} : () { _pickAndUpload(); },
                    ),
                  ]),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final (key, label) in const [
                        ('all', 'Tous'), ('pdf', 'PDF'), ('docx', 'DOCX'),
                        ('xlsx', 'Tableurs'), ('image', 'Images'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _FilterChip(
                            label: label, selected: _filter == key,
                            onTap: () => setState(() => _filter = key),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: project == null
                ? const Center(child: Padding(padding: EdgeInsets.all(24),
                    child: EmptyGlass(icon: Icons.folder_open_rounded, title: 'Aucun projet actif',
                        subtitle: 'Sélectionnez un projet pour gérer ses documents.')))
                : docsAsync.isLoading && docs.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: SonaGlass.deep))
                    : docsAsync.hasError && docs.isEmpty
                        ? Center(child: Padding(padding: const EdgeInsets.all(24),
                            child: EmptyGlass(icon: Icons.wifi_off_rounded, title: 'Chargement impossible',
                                subtitle: 'Vérifiez votre connexion puis réessayez.',
                                actionLabel: 'Réessayer', onAction: () => ref.invalidate(documentsProvider))))
                        : filtered.isEmpty
                            ? Center(child: Padding(padding: const EdgeInsets.all(24),
                                child: EmptyGlass(
                                  icon: Icons.folder_open_rounded,
                                  title: docs.isEmpty ? 'Aucun document' : 'Aucun résultat',
                                  subtitle: docs.isEmpty
                                      ? 'Importez un PDF, DOCX, XLSX ou une image, ou générez un document à partir des données validées.'
                                      : 'Aucun document ne correspond à votre recherche.',
                                  actionLabel: docs.isEmpty ? 'Importer un document' : null,
                                  onAction: docs.isEmpty ? _pickAndUpload : null,
                                )))
                            : RefreshIndicator(
                                color: SonaGlass.deep,
                                onRefresh: () => ref.read(documentsProvider.notifier).refresh(),
                                child: ListView.builder(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                                  itemCount: filtered.length,
                                  itemBuilder: (_, i) {
                                    final d = filtered[i];
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: _DocumentCard(
                                        doc: d, sizeLabel: _sizeLabel(d.fileSize),
                                        onOpen: () => _open(d),
                                      ),
                                    );
                                  },
                                ),
                              ),
          ),
        ]),
      ),
    );
  }
}

/// ============================================================================
/// WIDGETS PRIVÉS
/// ============================================================================

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? SonaGlass.deep : Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line)),
            child: Text(label, style: SonaGlass.label(size: 11,
                c: selected ? Colors.white : SonaGlass.deep, w: FontWeight.w800)),
          ),
        ),
      );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final DocumentStatus status;
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      DocumentStatus.indexed => ('Indexé', SonaGlass.success),
      DocumentStatus.processing => ('Indexation…', SonaGlass.blue),
      DocumentStatus.uploading => ('Envoi…', SonaGlass.blue),
      DocumentStatus.failed => ('Échec', SonaGlass.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800)),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.doc, required this.sizeLabel, required this.onOpen});
  final ProjectDocument doc;
  final String sizeLabel;
  final VoidCallback onOpen;

  IconData _icon() {
    if (doc.isPdf) return Icons.picture_as_pdf_rounded;
    if (doc.isSpreadsheet) return Icons.table_chart_rounded;
    if (['png', 'jpg', 'jpeg'].contains(doc.fileType.toLowerCase())) return Icons.image_rounded;
    return Icons.description_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final date = doc.createdAt == null ? null : DateFormat('dd/MM/yyyy').format(doc.createdAt!);
    final pending = doc.status == DocumentStatus.uploading || doc.status == DocumentStatus.processing;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Icon(_icon(), size: 20, color: SonaGlass.deep)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(doc.fileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaGlass.label(size: 12.5, c: SonaGlass.ink)),
            const SizedBox(height: 3),
            Text('$sizeLabel · ${doc.chunksCount} chunks${date != null ? ' · $date' : ''}',
                style: SonaGlass.body(size: 10.5)),
          ])),
          const SizedBox(width: 8),
          if (pending)
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue))
          else
            _StatusBadge(status: doc.status),
        ]),
        if (doc.summary != null && doc.summary!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(doc.summary!, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          GlassChip(icon: Icons.open_in_new_rounded, label: 'Ouvrir', onTap: onOpen),
          const Spacer(),
          if (doc.isIndexed)
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_circle_rounded, size: 14, color: SonaGlass.success),
              const SizedBox(width: 4),
              Text('Prêt pour l’IA', style: SonaGlass.label(size: 10, c: SonaGlass.success)),
            ]),
        ]),
      ]),
    );
  }
}

class _GenerateSheet extends ConsumerWidget {
  const _GenerateSheet({required this.projectCode});
  final String projectCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memory = ref.watch(projectMemoryProvider).value;
    final validated = (ref.watch(analysesProvider).value ?? []).where((a) => a.isCompleted).length;
    final facts = memory?.facts.length ?? 0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4,
            decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Text('Générer un document', style: SonaGlass.display(size: 17)),
          const SizedBox(height: 4),
          Text('Réutilise la mémoire projet et les analyses validées. Les champs manquants '
              'deviennent des placeholders — aucun chiffre inventé.', style: SonaGlass.body(size: 11.5)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(SonaGlass.rSm)),
            child: Row(children: [
              const Icon(Icons.data_usage_rounded, size: 16, color: SonaGlass.blue),
              const SizedBox(width: 8),
              Expanded(child: Text('Données disponibles : $facts fait(s) · $validated analyse(s) validée(s)',
                  style: SonaGlass.label(size: 11, c: SonaGlass.ink))),
            ]),
          ),
          if (memory == null) ...[
            const SizedBox(height: 8),
            Text('Mémoire projet indisponible — la génération sera bloquée tant qu’elle n’est pas chargée.',
                style: SonaGlass.body(size: 10.5, c: SonaGlass.warn)),
          ],
          const SizedBox(height: 14),
          for (final type in DocumentType.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(SonaGlass.rMd),
                  onTap: () => Navigator.pop(context, type),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white,
                        borderRadius: BorderRadius.circular(SonaGlass.rMd),
                        border: Border.all(color: SonaGlass.line)),
                    child: Row(children: [
                      Container(width: 34, height: 34,
                        decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.description_rounded, size: 17, color: SonaGlass.deep)),
                      const SizedBox(width: 11),
                      Expanded(child: Text(type.label, style: SonaGlass.label(size: 12.5, c: SonaGlass.ink))),
                      const Icon(Icons.arrow_forward_rounded, size: 16, color: SonaGlass.blue),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
