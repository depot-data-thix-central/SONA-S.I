
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_recurring_expense_card.dart
//
// NYIKA IA — Go to Market · Recurring Expense Card
// Carte de présentation d'une dépense récurrente.

import 'package:flutter/material.dart';

import '../../gtm_core.dart';
import '../models/gtm_recurring_expense_model.dart';

class GtmRecurringExpenseCard extends StatelessWidget {
  const GtmRecurringExpenseCard({
    super.key,
    required this.expense,
    this.onTap,
    this.onPause,
    this.onResume,
    this.onCancel,
    this.onEdit,
  });

  final GtmRecurringExpenseModel expense;
  final VoidCallback? onTap;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback? onCancel;
  final VoidCallback? onEdit;

  Color get _statusColor {
    if (expense.isActive) return gtmMint;
    if (expense.isPaused) return gtmAmber;
    if (expense.isCompleted) return gtmIris;
    return gtmCoral;
  }

  String get _statusText {
    if (expense.isActive) return 'Active';
    if (expense.isPaused) return 'En pause';
    if (expense.isCompleted) return 'Terminée';
    if (expense.isCancelled) return 'Annulée';
    return expense.statusLabel;
  }

  String get _frequencyText {
    final frequency = expense.frequencyLabel;
    if (expense.interval <= 1) return frequency;
    return 'Tous les ${expense.interval} $frequency';
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Non définie';
    final d = date.toLocal();
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day/$month/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = expense.remainingOccurrences;
    final hasLimit = expense.hasOccurrenceLimit;

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: gtmLine.withValues(alpha: 0.8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: gtmIris.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.event_repeat_rounded,
                      color: gtmIris,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          expense.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: gtmInk,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _frequencyText,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: gtmSoft,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(
                    label: _statusText,
                    color: _statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                gtmMoney(expense.amount, expense.currency),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: gtmInk,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: gtmBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _InfoItem(
                        icon: Icons.calendar_month_outlined,
                        label: 'Prochaine échéance',
                        value: _formatDate(expense.nextDueDate),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _InfoItem(
                        icon: Icons.autorenew_rounded,
                        label: 'Générations',
                        value: hasLimit
                            ? '${expense.generatedCount} / ${expense.occurrenceLimit}'
                            : '${expense.generatedCount}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _FeatureTag(
                    icon: expense.autoGenerate
                        ? Icons.auto_mode_rounded
                        : Icons.touch_app_rounded,
                    label: expense.autoGenerate
                        ? 'Génération automatique'
                        : 'Génération manuelle',
                    active: expense.autoGenerate,
                  ),
                  _FeatureTag(
                    icon: expense.requiresApproval
                        ? Icons.verified_user_outlined
                        : Icons.check_circle_outline_rounded,
                    label: expense.requiresApproval
                        ? 'Approbation requise'
                        : 'Sans approbation',
                    active: expense.requiresApproval,
                  ),
                  _FeatureTag(
                    icon: Icons.payment_rounded,
                    label: expense.paymentMethodLabel,
                  ),
                ],
              ),
              if (expense.isOverdue || expense.isDue) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: expense.isOverdue
                        ? gtmCoral.withValues(alpha: 0.09)
                        : gtmAmber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        expense.isOverdue
                            ? Icons.warning_amber_rounded
                            : Icons.notifications_active_outlined,
                        size: 17,
                        color: expense.isOverdue ? gtmCoral : gtmAmber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          expense.isOverdue
                              ? 'Échéance dépassée'
                              : 'Dépense à générer',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: expense.isOverdue ? gtmCoral : gtmAmber,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (hasLimit && remaining != null) ...[
                const SizedBox(height: 10),
                Text(
                  remaining <= 0
                      ? 'Limite de récurrence atteinte'
                      : '$remaining occurrence(s) restante(s)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: gtmSoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (onEdit != null ||
                  onPause != null ||
                  onResume != null ||
                  onCancel != null) ...[
                const SizedBox(height: 14),
                const Divider(height: 1, color: gtmLine),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onEdit != null)
                      TextButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Modifier'),
                        style: TextButton.styleFrom(
                          foregroundColor: gtmIris,
                        ),
                      ),
                    const Spacer(),
                    if (expense.isActive && onPause != null)
                      _ActionIconButton(
                        tooltip: 'Mettre en pause',
                        icon: Icons.pause_rounded,
                        onPressed: onPause,
                      ),
                    if (expense.isPaused && onResume != null)
                      _ActionIconButton(
                        tooltip: 'Reprendre',
                        icon: Icons.play_arrow_rounded,
                        color: gtmMint,
                        onPressed: onResume,
                      ),
                    if (!expense.isTerminal && onCancel != null)
                      _ActionIconButton(
                        tooltip: 'Annuler',
                        icon: Icons.close_rounded,
                        color: gtmCoral,
                        onPressed: onCancel,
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: gtmSoft),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: gtmSoft,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            color: gtmInk,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _FeatureTag extends StatelessWidget {
  const _FeatureTag({
    required this.icon,
    required this.label,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: active
            ? gtmIris.withValues(alpha: 0.07)
            : gtmBg,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: active ? gtmIris : gtmSoft,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: active ? gtmIris : gtmSoft,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionIconButton extends StatelessWidget {
  const _ActionIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = gtmSoft,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, color: color, size: 20),
    );
  }
}
