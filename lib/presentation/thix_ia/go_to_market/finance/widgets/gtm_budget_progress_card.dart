
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_budget_progress_card.dart

import 'package:flutter/material.dart';

import '../../gtm_core.dart';
import '../models/gtm_budget_model.dart';

class GtmBudgetProgressCard extends StatelessWidget {
  const GtmBudgetProgressCard({
    super.key,
    required this.budget,
    this.onTap,
    this.showDetails = true,
    this.showActions = false,
    this.onEdit,
    this.onViewDetails,
  });

  final GtmBudgetModel budget;
  final VoidCallback? onTap;
  final bool showDetails;
  final bool showActions;
  final VoidCallback? onEdit;
  final VoidCallback? onViewDetails;

  Color get _progressColor {
    if (budget.isOverBudget) return gtmCoral;
    if (budget.isNearLimit) return gtmAmber;
    return gtmMint;
  }

  String _periodLabel() {
    switch (budget.periodType) {
      case 'monthly':
        return 'Mensuel';
      case 'quarterly':
        return 'Trimestriel';
      case 'yearly':
        return 'Annuel';
      case 'custom':
        return 'Personnalisé';
      default:
        return budget.periodType;
    }
  }

  String _statusLabel() {
    switch (budget.status) {
      case 'draft':
        return 'Brouillon';
      case 'active':
        return 'Actif';
      case 'completed':
        return 'Terminé';
      case 'archived':
        return 'Archivé';
      default:
        return budget.status;
    }
  }

  Color _statusColor() {
    switch (budget.status) {
      case 'active':
        return gtmMint;
      case 'completed':
        return gtmIris;
      case 'draft':
        return gtmAmber;
      case 'archived':
        return const Color(0xFF8791A4);
      default:
        return const Color(0xFF8791A4);
    }
  }

  Widget _metric({
    required String label,
    required double amount,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF929BAD),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            gtmMoney(amount, budget.currency),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (budget.totalUsagePercentage / 100)
        .clamp(0.0, 1.0)
        .toDouble();

    final spentPercentage = budget.spentPercentage;
    final committedPercentage = budget.committedPercentage;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap ?? onViewDetails,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: gtmLine),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.025),
                blurRadius: 13,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: gtmIris.withOpacity(.10),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.pie_chart_outline_rounded,
                      color: gtmIris,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          budget.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF172033),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_periodLabel()} • ${budget.departmentName ?? 'Entreprise'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF929BAD),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _statusColor().withOpacity(.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusLabel(),
                      style: TextStyle(
                        color: _statusColor(),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 19),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Budget consommé',
                          style: TextStyle(
                            color: Color(0xFF788196),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${budget.totalUsagePercentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: _progressColor,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    gtmMoney(budget.budgetAmount, budget.currency),
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 9,
                  backgroundColor: const Color(0xFFF0F1F5),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _progressColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _metric(
                    label: 'Dépensé',
                    amount: budget.spentAmount,
                    color: gtmCoral,
                  ),
                  const SizedBox(width: 8),
                  _metric(
                    label: 'Engagé',
                    amount: budget.committedAmount,
                    color: gtmAmber,
                  ),
                  const SizedBox(width: 8),
                  _metric(
                    label: 'Disponible',
                    amount: budget.availableAmount,
                    color: gtmMint,
                  ),
                ],
              ),
              if (showDetails) ...[
                const SizedBox(height: 14),
                Divider(height: 1, color: gtmLine),
                const SizedBox(height: 11),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      color: Color(0xFF929BAD),
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${budget.startDate.day.toString().padLeft(2, '0')}/'
                        '${budget.startDate.month.toString().padLeft(2, '0')}/'
                        '${budget.startDate.year} – '
                        '${budget.endDate.day.toString().padLeft(2, '0')}/'
                        '${budget.endDate.month.toString().padLeft(2, '0')}/'
                        '${budget.endDate.year}',
                        style: const TextStyle(
                          color: Color(0xFF788196),
                          fontSize: 10,
                        ),
                      ),
                    ),
                    if (budget.isOverBudget)
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: gtmCoral,
                        size: 19,
                      )
                    else if (budget.isNearLimit)
                      const Icon(
                        Icons.info_outline_rounded,
                        color: gtmAmber,
                        size: 19,
                      ),
                  ],
                ),
                if (budget.isOverBudget) ...[
                  const SizedBox(height: 9),
                  Text(
                    'Dépassement de ${gtmMoney(budget.totalAllocatedUsage - budget.budgetAmount, budget.currency)}',
                    style: const TextStyle(
                      color: gtmCoral,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ] else if (budget.isNearLimit) ...[
                  const SizedBox(height: 9),
                  const Text(
                    'Attention : ce budget approche de sa limite.',
                    style: TextStyle(
                      color: gtmAmber,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                // Ces valeurs sont exposées pour les écrans qui souhaitent
                // afficher séparément la part réellement dépensée et engagée.
                if (spentPercentage > 0 || committedPercentage > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Consommation réelle : ${spentPercentage.toStringAsFixed(1)}% '
                    '• Engagement : ${committedPercentage.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: Color(0xFF929BAD),
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
              if (showActions && (onEdit != null || onViewDetails != null)) ...[
                const SizedBox(height: 13),
                Row(
                  children: [
                    if (onViewDetails != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onViewDetails,
                          icon: const Icon(
                            Icons.visibility_outlined,
                            size: 16,
                          ),
                          label: const Text('Détails'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: gtmIris,
                            side: BorderSide(
                              color: gtmIris.withOpacity(.3),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                    if (onEdit != null && onViewDetails != null)
                      const SizedBox(width: 9),
                    if (onEdit != null)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: onEdit,
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 16,
                          ),
                          label: const Text('Modifier'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: gtmIris,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
