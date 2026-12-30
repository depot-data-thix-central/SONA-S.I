
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_financial_report_detail_page.dart
// NYIKA IA — Go to Market · Financial Report Detail

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_report_model.dart';
import '../providers/gtm_financial_report_providers.dart';
import 'gtm_financial_report_form_page.dart';

class GtmFinancialReportDetailPage extends ConsumerWidget {
  final String reportId;

  const GtmFinancialReportDetailPage({
    super.key,
    required this.reportId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(
      gtmFinancialReportDetailProvider(reportId),
    );

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: Text(
          gs(context, 'Détail du rapport', 'Report details', 'Maelezo ya ripoti'),
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: () {
              ref.invalidate(
                gtmFinancialReportDetailProvider(reportId),
              );
            },
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
        ],
      ),
      body: reportAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: gtmIris),
        ),
        error: (error, stack) => _errorView(context, ref, error),
        data: (report) {
          if (report == null) {
            return _notFound(context);
          }

          return _ReportDetailContent(
            report: report,
            onEdit: () => _edit(context, report),
            onArchive: () => _archive(context, ref, report),
            onDelete: () => _deleteDraft(context, ref, report),
          );
        },
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    GtmFinancialReportModel report,
  ) async {
    if (report.status != 'draft') return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GtmFinancialReportFormPage(
          report: report,
        ),
      ),
    );
  }

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    GtmFinancialReportModel report,
  ) async {
    if (report.id == null || !report.isGenerated || report.isArchived) {
      return;
    }

    final confirmed = await _confirm(
      context,
      gs(
        context,
        'Voulez-vous archiver ce rapport ?',
        'Do you want to archive this report?',
        'Unataka kuhifadhi ripoti hii?',
      ),
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref
          .read(gtmFinancialReportActionsProvider)
          .archive(reportId: report.id!);

      if (!context.mounted) return;

      gtmToast(
        context,
        gs(
          context,
          'Rapport archivé avec succès.',
          'Report archived successfully.',
          'Ripoti imehifadhiwa kikamilifu.',
        ),
      );

      Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) {
        gtmError(context, error);
      }
    }
  }

  Future<void> _deleteDraft(
    BuildContext context,
    WidgetRef ref,
    GtmFinancialReportModel report,
  ) async {
    if (report.id == null || report.status != 'draft') return;

    final confirmed = await _confirm(
      context,
      gs(
        context,
        'Cette suppression est définitive. Continuer ?',
        'This deletion is permanent. Continue?',
        'Ufutaji huu ni wa kudumu. Endelea?',
      ),
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref
          .read(gtmFinancialReportActionsProvider)
          .deleteDraft(reportId: report.id!);

      if (!context.mounted) return;

      gtmToast(
        context,
        gs(
          context,
          'Brouillon supprimé.',
          'Draft deleted.',
          'Rasimu imefutwa.',
        ),
      );

      Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) {
        gtmError(context, error);
      }
    }
  }

  Future<bool> _confirm(
    BuildContext context,
    String message,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              gs(context, 'Confirmation', 'Confirmation', 'Uthibitisho'),
            ),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(
                  gs(context, 'Annuler', 'Cancel', 'Ghairi'),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: FilledButton.styleFrom(
                  backgroundColor: gtmIris,
                ),
                child: Text(
                  gs(context, 'Confirmer', 'Confirm', 'Thibitisha'),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  Widget _errorView(
    BuildContext context,
    WidgetRef ref,
    Object error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: gtmCoral,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              gs(
                context,
                'Impossible de charger ce rapport.',
                'Unable to load this report.',
                'Imeshindikana kupakia ripoti hii.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                ref.invalidate(
                  gtmFinancialReportDetailProvider(reportId),
                );
              },
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                gs(context, 'Réessayer', 'Retry', 'Jaribu tena'),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: gtmIris,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notFound(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.description_outlined,
              color: gtmSoft,
              size: 45,
            ),
            const SizedBox(height: 12),
            Text(
              gs(
                context,
                'Rapport introuvable.',
                'Report not found.',
                'Ripoti haijapatikana.',
              ),
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportDetailContent extends StatelessWidget {
  final GtmFinancialReportModel report;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  const _ReportDetailContent({
    required this.report,
    required this.onEdit,
    required this.onArchive,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDraft = report.status == 'draft';
    final isGenerated = report.isGenerated;
    final isArchived = report.isArchived;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _header(context),
        const SizedBox(height: 17),
        _statusCard(context),
        const SizedBox(height: 22),
        _sectionTitle(
          context,
          gs(context, 'Paramètres du rapport', 'Report settings', 'Mipangilio ya ripoti'),
        ),
        const SizedBox(height: 11),
        _infoCard(
          context,
          [
            _InfoItem(
              icon: Icons.analytics_outlined,
              label: gs(context, 'Type', 'Type', 'Aina'),
              value: _typeLabel(context, report.reportType),
            ),
            _InfoItem(
              icon: Icons.calendar_month_outlined,
              label: gs(context, 'Période', 'Period', 'Kipindi'),
              value: _periodLabel(context, report.periodType),
            ),
            _InfoItem(
              icon: Icons.date_range_outlined,
              label: gs(context, 'Début', 'Start date', 'Tarehe ya kuanza'),
              value: _date(report.periodStart),
            ),
            _InfoItem(
              icon: Icons.event_outlined,
              label: gs(context, 'Fin', 'End date', 'Tarehe ya mwisho'),
              value: _date(report.periodEnd),
            ),
            _InfoItem(
              icon: Icons.currency_exchange_rounded,
              label: gs(context, 'Devise', 'Currency', 'Sarafu'),
              value: report.currency,
            ),
            _InfoItem(
              icon: Icons.file_present_outlined,
              label: gs(context, 'Format', 'Format', 'Muundo'),
              value: report.exportFormat.toUpperCase(),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _sectionTitle(
          context,
          gs(context, 'Options incluses', 'Included options', 'Chaguo zilizojumuishwa'),
        ),
        const SizedBox(height: 11),
        _infoCard(
          context,
          [
            _InfoItem(
              icon: Icons.pending_actions_outlined,
              label: gs(
                context,
                'Opérations en attente',
                'Pending transactions',
                'Miamala inayosubiri',
              ),
              value: _yesNo(context, report.includePending),
            ),
            _InfoItem(
              icon: Icons.cancel_outlined,
              label: gs(
                context,
                'Opérations annulées',
                'Cancelled transactions',
                'Miamala iliyofutwa',
              ),
              value: _yesNo(context, report.includeCancelled),
            ),
          ],
        ),
        if ((report.notes ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 22),
          _sectionTitle(
            context,
            gs(context, 'Notes', 'Notes', 'Maelezo'),
          ),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gtmLine),
            ),
            child: Text(
              report.notes!,
              style: const TextStyle(
                color: gtmInk,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        _sectionTitle(
          context,
          gs(context, 'Historique', 'History', 'Historia'),
        ),
        const SizedBox(height: 11),
        _infoCard(
          context,
          [
            _InfoItem(
              icon: Icons.add_circle_outline_rounded,
              label: gs(context, 'Créé le', 'Created on', 'Imeundwa'),
              value: _date(report.createdAt),
            ),
            _InfoItem(
              icon: Icons.update_rounded,
              label: gs(context, 'Généré le', 'Generated on', 'Imetengenezwa'),
              value: report.generatedAt == null
                  ? '—'
                  : _date(report.generatedAt),
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (isGenerated && !isArchived)
          _notice(
            context,
            icon: Icons.info_outline_rounded,
            color: gtmMint,
            message: gs(
              context,
              'Ce rapport a été généré. Ses données financières doivent rester liées à son instantané serveur.',
              'This report has been generated. Its financial data should remain tied to its server snapshot.',
              'Ripoti hii imetengenezwa. Data yake ya fedha inapaswa kubaki imeunganishwa na nakala ya seva.',
            ),
          ),
        if (isDraft)
          _notice(
            context,
            icon: Icons.edit_note_rounded,
            color: gtmAmber,
            message: gs(
              context,
              'Ce rapport est encore un brouillon. Vous pouvez modifier ses paramètres ou le supprimer.',
              'This report is still a draft. You can edit its settings or delete it.',
              'Ripoti hii bado ni rasimu. Unaweza kuhariri mipangilio yake au kuifuta.',
            ),
          ),
        if (isArchived)
          _notice(
            context,
            icon: Icons.archive_outlined,
            color: gtmSoft,
            message: gs(
              context,
              'Ce rapport est archivé et n’est plus modifiable.',
              'This report is archived and can no longer be edited.',
              'Ripoti hii imehifadhiwa na haiwezi kuhaririwa tena.',
            ),
          ),
        const SizedBox(height: 22),
        if (isDraft) ...[
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(
                gs(context, 'Modifier le rapport', 'Edit report', 'Hariri ripoti'),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: gtmIris,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 9),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(
                gs(context, 'Supprimer le brouillon', 'Delete draft', 'Futa rasimu'),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: gtmCoral,
                side: const BorderSide(color: gtmCoral),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
        if (isGenerated && !isArchived)
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: onArchive,
              icon: const Icon(Icons.archive_outlined),
              label: Text(
                gs(context, 'Archiver le rapport', 'Archive report', 'Hifadhi ripoti'),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: gtmIris,
                side: const BorderSide(color: gtmIris),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            gtmIris,
            gtmIris.withOpacity(.82),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.assessment_outlined,
            color: Colors.white,
            size: 30,
          ),
          const SizedBox(height: 15),
          Text(
            report.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '${_date(report.periodStart)} — ${_date(report.periodEnd)}',
            style: TextStyle(
              color: Colors.white.withOpacity(.85),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(BuildContext context) {
    final Color color;
    final String label;

    switch (report.status) {
      case 'generated':
        color = gtmMint;
        label = gs(context, 'Généré', 'Generated', 'Imetengenezwa');
        break;
      case 'archived':
        color = gtmSoft;
        label = gs(context, 'Archivé', 'Archived', 'Imehifadhiwa');
        break;
      default:
        color = gtmAmber;
        label = gs(context, 'Brouillon', 'Draft', 'Rasimu');
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withOpacity(.09),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: color, size: 11),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(context, 'Statut du rapport', 'Report status', 'Hali ya ripoti'),
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: const TextStyle(
        color: gtmInk,
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _infoCard(
    BuildContext context,
    List<_InfoItem> items,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(
                    items[i].icon,
                    color: gtmIris,
                    size: 18,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      items[i].label,
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      items[i].value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i != items.length - 1)
              const Divider(height: 1, color: gtmLine),
          ],
        ],
      ),
    );
  }

  Widget _notice(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: gtmInk,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _typeLabel(BuildContext context, String type) {
    switch (type) {
      case 'financial_summary':
        return gs(context, 'Synthèse financière', 'Financial summary', 'Muhtasari wa fedha');
      case 'income_statement':
        return gs(context, 'Compte de résultat', 'Income statement', 'Taarifa ya mapato');
      case 'cashflow':
        return gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko wa fedha');
      case 'expense_summary':
        return gs(context, 'Dépenses', 'Expenses', 'Matumizi');
      case 'revenue_summary':
        return gs(context, 'Revenus', 'Revenue', 'Mapato');
      case 'budget_vs_actual':
        return gs(context, 'Budget vs réel', 'Budget vs actual', 'Bajeti dhidi ya halisi');
      case 'custom':
        return gs(context, 'Personnalisé', 'Custom', 'Maalum');
      default:
        return type;
    }
  }

  String _periodLabel(BuildContext context, String period) {
    switch (period) {
      case 'daily':
        return gs(context, 'Quotidienne', 'Daily', 'Kila siku');
      case 'weekly':
        return gs(context, 'Hebdomadaire', 'Weekly', 'Kila wiki');
      case 'monthly':
        return gs(context, 'Mensuelle', 'Monthly', 'Kila mwezi');
      case 'quarterly':
        return gs(context, 'Trimestrielle', 'Quarterly', 'Kila robo mwaka');
      case 'yearly':
        return gs(context, 'Annuelle', 'Yearly', 'Kila mwaka');
      case 'custom':
        return gs(context, 'Personnalisée', 'Custom', 'Maalum');
      default:
        return period;
    }
  }

  String _yesNo(BuildContext context, bool value) {
    return value
        ? gs(context, 'Oui', 'Yes', 'Ndiyo')
        : gs(context, 'Non', 'No', 'Hapana');
  }

  String _date(DateTime? value) {
    if (value == null) return '—';
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }
}

class _InfoItem {
  final IconData icon;
  final String label;
  final String value;

  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });
}
