import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/bp_provider.dart';
import 'bp_editor_controller.dart';
import 'bp_editor_state.dart';

// --------------------------------------------------------------------- design

const _kPrimary = Color(0xFF2563EB);
const _kSuccess = Color(0xFF16A34A);
const _kWarn = Color(0xFFD97706);
const _kDanger = Color(0xFFDC2626);
const _kInk = Color(0xFF0F172A);
const _kMuted = Color(0xFF64748B);
const _kBg = Color(0xFFF6F8FC);
const _kBorder = Color(0xFFE7ECF3);
const _kMaxWidth = 880.0;

IconData _iconFor(String key) => switch (key) {
      'executive_summary' => Icons.summarize_outlined,
      'value_proposition' => Icons.diamond_outlined,
      'market' => Icons.insights_outlined,
      'strategy' => Icons.flag_outlined,
      'team' => Icons.groups_outlined,
      'financials' => Icons.payments_outlined,
      'risks' => Icons.shield_outlined,
      'roadmap' => Icons.route_outlined,
      _ => Icons.article_outlined,
    };

// ----------------------------------------------------------------------- page

class BpDocumentEditorPage extends ConsumerStatefulWidget {
  const BpDocumentEditorPage({
    super.key,
    required this.projectCode,
    this.onOpenPdf,
  });

  final String projectCode;

  /// Branche ici url_launcher / ton viewer PDF interne.
  final void Function(String url)? onOpenPdf;

  @override
  ConsumerState<BpDocumentEditorPage> createState() =>
      _BpDocumentEditorPageState();
}

class _BpDocumentEditorPageState extends ConsumerState<BpDocumentEditorPage>
    with TickerProviderStateMixin {
  final _controllers = <String, TextEditingController>{};
  final _focus = <String, FocusNode>{};
  final _sectionKeys = <String, GlobalKey>{};
  late final AnimationController _shimmer;
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    for (final s in kBpSections) {
      _controllers[s.key] = TextEditingController();
      _focus[s.key] = FocusNode(debugLabel: 'bp_${s.key}');
      _sectionKeys[s.key] = GlobalKey();
    }
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant BpDocumentEditorPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectCode != widget.projectCode) {
      _bootstrapped = false;
      for (final c in _controllers.values) {
        c.clear();
      }
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _ensureBootstrapped(Map<String, dynamic> sections) {
    if (_bootstrapped) return;
    _bootstrapped = true;
    final es = ref.read(bpEditorControllerProvider(widget.projectCode));
    final source =
        es.hydrated ? es.draft : BpEditorState.draftFrom(sections);
    for (final s in kBpSections) {
      _controllers[s.key]!.text = source[s.key] ?? '';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(bpEditorControllerProvider(widget.projectCode).notifier)
          .onRemoteUpdate(sections);
    });
  }

  // ------------------------------------------------------------------ actions

  Future<void> _manualSave() async {
    final p = bpEditorControllerProvider(widget.projectCode);
    final state = ref.read(p);
    if (!state.hydrated || state.status == BpOpStatus.saving) return;
    if (state.hasConflict) {
      _showSnack('Résous d\'abord le conflit de versions.', error: true);
      return;
    }
    final ok = await ref.read(p.notifier).save();
    if (!mounted) return;
    if (ok) {
      HapticFeedback.lightImpact();
      _showSnack('Enregistré • PDF recompilé');
    } else {
      _showSnack(
        ref.read(p).error ?? 'Échec de l\'enregistrement.',
        error: true,
        actionLabel: 'Réessayer',
        onAction: _manualSave,
      );
    }
  }

  Future<void> _handleExit() async {
    final ctrl =
        ref.read(bpEditorControllerProvider(widget.projectCode).notifier);
    if (ctrl.state.status == BpOpStatus.saving) {
      await ctrl.waitUntilIdle();
      if (!mounted) return;
      return _handleExit();
    }
    if (!ctrl.state.isDirty) {
      Navigator.of(context).pop();
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Quitter sans enregistrer ?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: const Text(
          'Tes modifications non enregistrées seront perdues.',
          style: TextStyle(color: _kMuted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'leave'),
            style: TextButton.styleFrom(foregroundColor: _kDanger),
            child: const Text('Quitter'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('Enregistrer et quitter'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'leave') {
      Navigator.of(context).pop();
      return;
    }
    final ok = await ctrl.save();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      _showSnack(ctrl.state.error ?? 'Échec — réessaie.', error: true);
    }
  }

  void _jumpTo(String key) {
    HapticFeedback.selectionClick();
    final ctx = _sectionKeys[key]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    }
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted) _focus[key]?.requestFocus();
    });
  }

  void _showSnack(
    String message, {
    bool error = false,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? _kDanger : _kInk,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: Colors.white,
                onPressed: onAction,
              )
            : null,
      ));
  }

  Future<void> _copyPdf(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) _showSnack('Lien du PDF copié.');
  }

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final docAsync =
        ref.watch(bpDocumentControllerProvider(widget.projectCode));
    final p = bpEditorControllerProvider(widget.projectCode);

    // Sélecteurs fins : la page ne rebuild pas à chaque frappe.
    final status = ref.watch(p.select((s) => s.status));
    final isDirty = ref.watch(p.select((s) => s.isDirty));
    final hasConflict = ref.watch(p.select((s) => s.hasConflict));
    final hydrated = ref.watch(p.select((s) => s.hydrated));
    final error = ref.watch(p.select((s) => s.error));
    final lastSavedAt = ref.watch(p.select((s) => s.lastSavedAt));

    // Sync remote → contrôleur (hydration, refresh, résolution de conflit).
    ref.listen(p, (_, next) {
      for (final s in kBpSections) {
        final c = _controllers[s.key];
        final v = next.draft[s.key] ?? '';
        if (c != null && c.text != v) {
          c.value = TextEditingValue(
            text: v,
            selection: TextSelection.collapsed(
              offset: c.selection.baseOffset.clamp(0, v.length).toInt(),
            ),
          );
        }
      }
    });

    ref.listen(bpDocumentControllerProvider(widget.projectCode), (_, next) {
      if (next.isLoading) {
        if (!_shimmer.isAnimating) _shimmer.repeat(reverse: true);
      } else {
        _shimmer.stop();
      }
      final doc = next.valueOrNull;
      if (doc != null) {
        ref.read(p.notifier).onRemoteUpdate(doc.sections);
      }
    });

    final hasDoc = docAsync.valueOrNull != null;

    return PopScope<Object?>(
      canPop: !isDirty && status != BpOpStatus.saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleExit();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyS, control: true):
              _manualSave,
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true):
              _manualSave,
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: _kBg,
            body: docAsync.when(
              loading: () => _SkeletonPane(animation: _shimmer),
              error: (e, _) => _MessagePane(
                icon: Icons.cloud_off_outlined,
                title: 'Impossible de charger le document',
                message: '$e',
                actionLabel: 'Réessayer',
                onAction: () => ref.invalidate(
                    bpDocumentControllerProvider(widget.projectCode)),
              ),
              data: (doc) {
                if (doc == null) {
                  return _MessagePane(
                    icon: Icons.description_outlined,
                    title: 'Aucun Business Plan',
                    message:
                        'Génère-le d\'abord depuis Mémoire, puis reviens ici.',
                    actionLabel: 'Rafraîchir',
                    onAction: () => ref.invalidate(
                        bpDocumentControllerProvider(widget.projectCode)),
                  );
                }
                _ensureBootstrapped(doc.sections);
                return _buildContent(doc.pdfUrl, error, hasConflict);
              },
            ),
            bottomNavigationBar: hasDoc && hydrated
                ? _SaveBar(
                    status: status,
                    isDirty: isDirty,
                    hasConflict: hasConflict,
                    error: error,
                    lastSavedAt: lastSavedAt,
                    onSave: _manualSave,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
      String? pdfUrl, String? error, bool hasConflict) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          toolbarHeight: 64,
          backgroundColor: Colors.white.withValues(alpha: .75),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: const SizedBox.expand(),
            ),
          ),
          titleSpacing: 16,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Business Plan',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _kInk)),
              Text(widget.projectCode,
                  style: const TextStyle(fontSize: 11.5, color: _kMuted)),
            ],
          ),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(child: _StatusChip()),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kMaxWidth),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _OverviewCard(projectCode: widget.projectCode),
                    if (hasConflict) ...[
                      const SizedBox(height: 12),
                      _ConflictBanner(projectCode: widget.projectCode),
                    ],
                    if (error != null && !hasConflict) ...[
                      const SizedBox(height: 12),
                      _ErrorBanner(message: error, onRetry: _manualSave),
                    ],
                    if (pdfUrl != null) ...[
                      const SizedBox(height: 12),
                      _PdfCard(
                        url: pdfUrl,
                        onCopy: () => _copyPdf(pdfUrl),
                        onOpen: widget.onOpenPdf == null
                            ? () => _copyPdf(pdfUrl)
                            : () => widget.onOpenPdf!(pdfUrl),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: kBpSections.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: 8),
                        itemBuilder: (_, i) => _SectionChip(
                          projectCode: widget.projectCode,
                          spec: kBpSections[i],
                          onTap: () => _jumpTo(kBpSections[i].key),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final s in kBpSections)
                      Padding(
                        key: _sectionKeys[s.key],
                        padding: const EdgeInsets.only(bottom: 14),
                        child: RepaintBoundary(
                          child: _SectionCard(
                            projectCode: widget.projectCode,
                            spec: s,
                            controller: _controllers[s.key]!,
                            focusNode: _focus[s.key]!,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- widgets

Widget _glass({
  required Widget child,
  EdgeInsets padding = const EdgeInsets.all(16),
  double radius = 20,
  double blur = 14,
  Color? color,
}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? Colors.white.withValues(alpha: .72),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white.withValues(alpha: .9)),
        ),
        child: child,
      ),
    ),
  );
}

class _StatusChip extends ConsumerWidget {
  const _StatusChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = bpEditorControllerProvider(
        context.findAncestorWidgetOfExactType<BpDocumentEditorPage>()!
            .projectCode);
    final status = ref.watch(p.select((s) => s.status));
    final isDirty = ref.watch(p.select((s) => s.isDirty));
    final conflict = ref.watch(p.select((s) => s.hasConflict));

    final (label, color) = switch ((conflict, status, isDirty)) {
      (true, _, _) => ('Conflit', _kWarn),
      (_, BpOpStatus.saving, _) => ('Enregistrement…', _kPrimary),
      (_, BpOpStatus.error, _) => ('Échec', _kDanger),
      (_, _, true) => ('Non enregistré', _kWarn),
      (_, BpOpStatus.saved, _) => ('À jour', _kSuccess),
      _ => ('À jour', _kMuted),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: Container(
        key: ValueKey(label),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color)),
          ],
        ),
      ),
    );
  }
}

class _OverviewCard extends ConsumerWidget {
  const _OverviewCard({required this.projectCode});
  final String projectCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = bpEditorControllerProvider(projectCode);
    final completed = ref.watch(p.select((s) => s.completedCount));
    final words = ref.watch(p.select((s) => s.totalWords));
    final autosave = ref.watch(p.select((s) => s.autosaveEnabled));
    final progress = completed / kBpSections.length;
    final minutes = (words / 200).ceil();

    return _glass(
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        backgroundColor: _kBorder,
                        color: _kPrimary,
                      ),
                    ),
                    Text('${(progress * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _kInk)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Complétion du document',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _kInk)),
                    const SizedBox(height: 4),
                    Text(
                      '$completed/${kBpSections.length} sections • '
                      '$words mots • ≈ $minutes min de lecture',
                      style:
                          const TextStyle(fontSize: 12.5, color: _kMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: _kBorder),
          Row(
            children: [
              const Icon(Icons.bolt_outlined, size: 18, color: _kMuted),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Enregistrement automatique',
                    style: TextStyle(fontSize: 13, color: _kInk)),
              ),
              Switch.adaptive(
                value: autosave,
                activeColor: _kPrimary,
                onChanged: (v) =>
                    ref.read(p.notifier).setAutosave(v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionChip extends ConsumerWidget {
  const _SectionChip({
    required this.projectCode,
    required this.spec,
    required this.onTap,
  });
  final String projectCode;
  final BpSectionSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fill = ref.watch(
        bpEditorControllerProvider(projectCode).select((s) => s.fillOf(spec.key)));
    final color = switch (fill) {
      BpSectionFill.complete => _kSuccess,
      BpSectionFill.partial => _kWarn,
      BpSectionFill.empty => _kMuted,
    };
    return Semantics(
      button: true,
      label: 'Aller à la section ${spec.label}',
      child: Material(
        color: Colors.white.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _kBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(spec.label,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _kInk)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends ConsumerWidget {
  const _SectionCard({
    required this.projectCode,
    required this.spec,
    required this.controller,
    required this.focusNode,
  });
  final String projectCode;
  final BpSectionSpec spec;
  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = bpEditorControllerProvider(projectCode);
    final value =
        ref.watch(p.select((s) => s.draft[spec.key] ?? ''));
    final fill = ref.watch(p.select((s) => s.fillOf(spec.key)));
    final (fillLabel, fillColor) = switch (fill) {
      BpSectionFill.complete => ('Complet', _kSuccess),
      BpSectionFill.partial => ('À étoffer', _kWarn),
      BpSectionFill.empty => ('Vide', _kMuted),
    };

    return ListenableBuilder(
      listenable: focusNode,
      builder: (_, __) {
        final focused = focusNode.hasFocus;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: _kPrimary.withValues(alpha: .10),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : const [],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .72),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: focused
                        ? _kPrimary.withValues(alpha: .55)
                        : _kBorder,
                    width: focused ? 1.4 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _kPrimary.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(_iconFor(spec.key),
                              size: 18, color: _kPrimary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(spec.label,
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _kInk)),
                        ),
                        if (spec.isRequired &&
                            fill != BpSectionFill.complete)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _kWarn.withValues(alpha: .10),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text('Requis',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: _kWarn)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      label: spec.label,
                      textField: true,
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        minLines: 5,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(
                            fontSize: 15, height: 1.55, color: _kInk),
                        decoration: InputDecoration(
                          hintText: spec.hint,
                          hintStyle: const TextStyle(
                              fontSize: 13.5,
                              color: _kMuted,
                              height: 1.4),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (v) =>
                            ref.read(p.notifier).updateField(spec.key, v),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text('${value.trim().length} caractères',
                            style: const TextStyle(
                                fontSize: 11, color: _kMuted)),
                        const Spacer(),
                        Text(fillLabel,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: fillColor)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PdfCard extends StatelessWidget {
  const _PdfCard(
      {required this.url, required this.onCopy, required this.onOpen});
  final String url;
  final VoidCallback onCopy;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _glass(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _kDanger.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.picture_as_pdf_outlined,
                color: _kDanger, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('PDF compilé',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _kInk)),
                Text(url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 11.5, color: _kMuted)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copier le lien',
            onPressed: onCopy,
            icon: const Icon(Icons.copy_outlined,
                size: 18, color: _kMuted),
          ),
          FilledButton.tonalIcon(
            onPressed: onOpen,
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Ouvrir'),
          ),
        ],
      ),
    );
  }
}

class _ConflictBanner extends ConsumerWidget {
  const _ConflictBanner({required this.projectCode});
  final String projectCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = bpEditorControllerProvider(projectCode);
    return _glass(
      color: _kWarn.withValues(alpha: .08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.sync_problem_outlined, color: _kWarn, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Une version plus récente existe sur le serveur.',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _kInk),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () =>
                      ref.read(p.notifier).useRemoteVersion(),
                  child: const Text('Version distante'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () =>
                      ref.read(p.notifier).keepLocalVersion(),
                  child: const Text('Garder la mienne'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _glass(
      color: _kDanger.withValues(alpha: .07),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: _kDanger, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: _kInk)),
          ),
          TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.status,
    required this.isDirty,
    required this.hasConflict,
    required this.error,
    required this.lastSavedAt,
    required this.onSave,
  });
  final BpOpStatus status;
  final bool isDirty;
  final bool hasConflict;
  final String? error;
  final DateTime? lastSavedAt;
  final VoidCallback onSave;

  String get _label {
    if (hasConflict) return 'Conflit de versions à résoudre';
    if (status == BpOpStatus.saving) return 'Enregistrement en cours…';
    if (status == BpOpStatus.error) return 'Échec du dernier enregistrement';
    if (isDirty) return 'Modifications non enregistrées';
    if (lastSavedAt != null) {
      final t = lastSavedAt!;
      final hh = t.hour.toString().padLeft(2, '0');
      final mm = t.minute.toString().padLeft(2, '0');
      return 'Enregistré à $hh:$mm';
    }
    return 'Document à jour';
  }

  @override
  Widget build(BuildContext context) {
    final busy = status == BpOpStatus.saving;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .82),
            border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: .9))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: status == BpOpStatus.error
                              ? _kDanger
                              : isDirty || hasConflict
                                  ? _kWarn
                                  : _kMuted,
                        )),
                  ),
                  const SizedBox(width: 12),
                  Tooltip(
                    message: 'Enregistrer (Ctrl/Cmd + S)',
                    child: FilledButton.icon(
                      onPressed: busy || hasConflict ? null : onSave,
                      style: FilledButton.styleFrom(
                        backgroundColor: _kPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.picture_as_pdf_outlined,
                              size: 18),
                      label: Text(busy
                          ? 'Enregistrement…'
                          : 'Enregistrer + PDF'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonPane extends StatelessWidget {
  const _SkeletonPane({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final fade = Tween<double>(begin: .35, end: .75).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeInOut));
    Widget box(double h) => FadeTransition(
          opacity: fade,
          child: Container(
            height: h,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _kBorder),
            ),
          ),
        );
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxWidth),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [box(120), box(180), box(180), box(180)],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessagePane extends StatelessWidget {
  const _MessagePane({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _glass(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 40, color: _kMuted),
                const SizedBox(height: 14),
                Text(title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _kInk)),
                const SizedBox(height: 8),
                Text(message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 13, color: _kMuted, height: 1.45)),
                const SizedBox(height: 18),
                FilledButton.tonal(
                    onPressed: onAction, child: Text(actionLabel)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
