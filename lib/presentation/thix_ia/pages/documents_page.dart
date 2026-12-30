// lib/presentation/thix_ia/pages/documents_page.dart
// NYIKA IA — Studio documents v2 · Document Intelligence Center (charte violette).
// Fondations préservées : import FilePicker (25 Mo), upload + indexation + polling 10 s,
// génération PDF legacy (DocumentGenerationService), URLs signées, PAS de suppression (AC-13).
// ★ v2 : 4 onglets (Bibliothèque · Intelligence · Questions · Génération),
// extraction IA par document, faits → Mémoire, obligations → Exécution, Q&R RAG persistée.
// Correctif technique : vrai mimeType à l'upload (l'extension n'est plus passée comme mime).
import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sona_violet.dart';
import '../models/document.dart';
import '../providers/analysis_provider.dart';
import '../providers/document_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/document_generation_service.dart';
import '../services/document_intelligence_service.dart';
import 'documents_tabs.dart';

class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  static const _maxBytes = 25 * 1024 * 1024; // limite repo conservée
  static const _allowed = ['pdf', 'docx', 'xlsx', 'png', 'jpg'];
  static const _mimes = {
    'pdf': 'application/pdf',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'png': 'image/png',
    'jpg': 'image/jpeg',
  };

  bool _uploading = false, _generating = false;
  Timer? _poll;
  List<ProjectDocument> _lastDocs = const [];
  late final DocumentIntelController ctrl;

  // Q&R : doc ciblé (null = tous) + brouillon de question partagé entre onglets.
  String? _askDocId;
  final askDraft = TextEditingController();

  @override
  void initState() {
    super.initState();
    ctrl = DocumentIntelController(ref, widget.projectCode, toast);
    ctrl.busy.addListener(_onBusy);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      if (!mounted) return;
      syncPolling(ref.read(documentsProvider).value ?? const []);
    });
  }

  void _onBusy() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    ctrl.busy.removeListener(_onBusy);
    ctrl.busy.dispose();
    _poll?.cancel();
    askDraft.dispose();
    super.dispose();
  }

  void syncPolling(List<ProjectDocument> docs) {
    final pending = docs.any((d) =>
        d.status == DocumentStatus.uploading || d.status == DocumentStatus.processing);
    if (pending && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 10), (_) {
        if (mounted) ref.read(documentsProvider.notifier).refresh();
      });
    } else if (!pending && _poll != null) { _poll!.cancel(); _poll = null; }
  }

  void toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: SonaViolet.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaViolet.danger : SonaViolet.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaViolet.rSm)),
        margin: const EdgeInsets.all(16)));
  }

  // ── Import legacy (mime corrigé) ──
  Future<void> pickAndUpload() async {
    if (_uploading) return;
    final result = await FilePicker.platform.pickFiles(
      withData: true, type: FileType.custom, allowedExtensions: _allowed);
    if (result == null || result.files.isEmpty || result.files.first.bytes == null) return;
    final file = result.files.first;
    if (file.bytes!.length > _maxBytes) { toast('Fichier trop volumineux (max 25 Mo).', error: true); return; }
    setState(() => _uploading = true);
    try {
      final ext = (file.extension ?? 'pdf').toLowerCase();
      await ref.read(documentsProvider.notifier).upload(
        fileName: file.name, bytes: file.bytes!,
        mimeType: _mimes[ext] ?? 'application/octet-stream');
      HapticFeedback.selectionClick();
      toast('${file.name} uploadé — indexation en cours.');
    } catch (e) {
      toast('Erreur upload : $e', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ── Génération legacy préservée ──
  Future<void> generate(DocumentType type) async {
    if (_generating) return;
    final project = ref.read(activeProjectProvider).value;
    final memory = ref.read(projectMemoryProvider).value;
    if (project == null || memory == null) {
      toast('Mémoire projet indisponible — ouvrez le projet puis réessayez.', error: true);
      return;
    }
    setState(() => _generating = true);
    try {
      final validated = (ref.read(analysesProvider).value ?? []).where((a) => a.isCompleted).toList();
      final bytes = await ref.read(documentGenerationServiceProvider).generate(
        type: type, project: project, memory: memory, validatedAnalyses: validated);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await ref.read(documentsProvider.notifier).upload(
        fileName: '${type.filePrefix}_${widget.projectCode}_$stamp.pdf',
        bytes: bytes, mimeType: 'application/pdf');
      toast('${type.label} généré et ajouté aux documents.');
    } catch (e) {
      toast('Génération impossible : $e', error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> openDoc(ProjectDocument d) async {
    try {
      final url = await ref.read(supabaseClientProvider).storage
          .from('thix-documents').createSignedUrl(d.filePath, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) { toast('Ouverture impossible : $e', error: true); }
  }

  void goAsk({ProjectDocument? doc, String? question}) {
    setState(() {
      _askDocId = doc?.id;
      if (question != null) askDraft.text = question;
    });
    DefaultTabController.of(context).animateTo(2);
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(documentsProvider);
    final project = ref.watch(activeProjectProvider).value;
    final live = docsAsync.value;
    if (live != null) _lastDocs = live;
    final docs = live ?? _lastDocs;
    ref.listen(documentsProvider, (_, n) => syncPolling(n.value ?? const []));
    final busyLabel = ctrl.busy.value;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: SonaViolet.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
          toolbarHeight: 60, foregroundColor: SonaViolet.ink,
          flexibleSpace: Container(decoration: const BoxDecoration(
            color: Colors.white, border: Border(bottom: BorderSide(color: SonaViolet.line)))),
          titleSpacing: 4,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Studio documents', style: SonaViolet.display(size: 16)),
            Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaViolet.body(size: 10.5)),
          ]),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 20, color: SonaViolet.primary),
              onPressed: () => ref.read(documentsProvider.notifier).refresh()),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            isScrollable: true, tabAlignment: TabAlignment.start,
            labelColor: SonaViolet.primary, unselectedLabelColor: SonaViolet.soft,
            indicatorColor: SonaViolet.primary, indicatorSize: TabBarIndicatorSize.label,
            labelStyle: SonaViolet.label(size: 12, w: FontWeight.w800),
            unselectedLabelStyle: SonaViolet.label(size: 12),
            tabs: const [
              Tab(text: 'Bibliothèque'), Tab(text: 'Intelligence'),
              Tab(text: 'Questions'), Tab(text: 'Génération'),
            ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: (_uploading || _generating) ? null : () => DefaultTabController.of(context).animateTo(3),
          backgroundColor: SonaViolet.primary,
          icon: _generating
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.auto_awesome_rounded, color: Colors.white),
          label: Text(_generating ? 'Génération…' : 'Générer',
              style: SonaViolet.label(size: 12.5, c: Colors.white)),
        ),
        body: Column(children: [
          if (busyLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: SonaViolet.maxW),
                child: VCard(tint: SonaViolet.primary, padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    const SizedBox(width: 15, height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2, color: SonaViolet.primary)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(busyLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: SonaViolet.body(size: 12, c: SonaViolet.ink))),
                    VChip(icon: Icons.close_rounded, label: 'Annuler', onTap: ctrl.cancel),
                  ]))))),
          Expanded(
            child: project == null
                ? const Center(child: Padding(padding: EdgeInsets.all(24),
                    child: VEmpty(icon: Icons.folder_open_rounded, title: 'Aucun projet actif',
                        subtitle: 'Sélectionnez un projet pour gérer ses documents.')))
                : TabBarView(children: [
                    DocLibraryTab(
                      docs: docs, loading: docsAsync.isLoading, hasError: docsAsync.hasError,
                      uploading: _uploading, onUpload: pickAndUpload,
                      onOpen: openDoc, onAnalyze: (d) => ctrl.extract(d),
                      onAsk: (d) => goAsk(doc: d), busy: ctrl.isBusy,
                      onRefresh: () => ref.read(documentsProvider.notifier).refresh()),
                    DocIntelTab(ctrl: ctrl, docs: docs, onAsk: goAsk, onOpen: openDoc),
                    DocAskTab(ctrl: ctrl, docs: docs,
                      selectedDocId: _askDocId, draft: askDraft,
                      onSelectDoc: (id) => setState(() => _askDocId = id)),
                    DocGenerateTab(generating: _generating, onGenerate: generate),
                  ]),
          ),
        ]),
      ),
    );
  }
}
