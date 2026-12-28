
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_expense_card.dart

import 'package:flutter/material.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';

class GtmExpenseCard extends StatelessWidget {
  const GtmExpenseCard({
    super.key,
    required this.expense,
    this.categoryName,
    this.onTap,
    this.onLongPress,
    this.showDescription = true,
    this.showActions = false,
    this.onApprove,
    this.onReject,
  });

  final GtmExpenseModel expense;
  final String? categoryName;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showDescription;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  String _approvalLabel(String status) {
    switch (status) {
      case GtmExpenseModel.approvalDraft:
        return 'Brouillon';
      case GtmExpenseModel.approvalPending:
        return 'En attente';
      case GtmExpenseModel.approvalApproved:
        return 'Approuvée';
      case GtmExpenseModel.approvalRejected:
        return 'Rejetée';
      default:
        return status;
    }
  }

  Color _approvalColor(String status) {
    switch (status) {
      case GtmExpenseModel.approvalApproved:
        return gtmMint;
      case GtmExpenseModel.approvalPending:
        return gtmAmber;
      case GtmExpenseModel.approvalRejected:
        return gtmCoral;
      default:
        return const Color(0xFF8791A4);
    }
  }

  String _paymentLabel(String status) {
    switch (status) {
      case GtmExpenseModel.paymentPaid:
        return 'Payée';
      case GtmExpenseModel.paymentPartiallyPaid:
        return 'Partiellement payée';
      case GtmExpenseModel.paymentUnpaid:
        return 'Non payée';
      case GtmExpenseModel.paymentOverdue:
        return 'En retard';
      case GtmExpenseModel.paymentCancelled:
        return 'Annulée';
      default:
        return status;
    }
  }

  Color _paymentColor(String status) {
    switch (status) {
      case GtmExpenseModel.paymentPaid:
        return gtmMint;
      case GtmExpenseModel.paymentPartiallyPaid:
        return gtmAmber;
      case GtmExpenseModel.paymentOverdue:
      case GtmExpenseModel.paymentCancelled:
        return gtmCoral;
      default:
        return const Color(0xFF8791A4);
    }
  }

  String _dateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final approvalColor = _approvalColor(expense.approvalStatus);
    final paymentColor = _paymentColor(expense.paymentStatus);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: gtmLine),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.02),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: gtmCoral.withOpacity(.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: gtmCoral,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          expense.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF172033),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          categoryName ?? 'Sans catégorie',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF8791A4),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    gtmMoney(expense.effectiveTotal, expense.currency),
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (showDescription &&
                  (expense.description?.trim().isNotEmpty ?? false)) ...[
                const SizedBox(height: 12),
                Text(
                  expense.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF788196),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 13),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _statusChip(
                    _approvalLabel(expense.approvalStatus),
                    approvalColor,
                  ),
                  _statusChip(
                    _paymentLabel(expense.paymentStatus),
                    paymentColor,
                  ),
                  if (expense.isRecurring)
                    _statusChip(
                      'Récurrente',
                      gtmIris,
                    ),
                ],
              ),
              const SizedBox(height: 13),
              Divider(height: 1, color: gtmLine),
              const SizedBox(height: 11),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 13,
                    color: Color(0xFF929BAD),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _dateLabel(expense.expenseDate),
                    style: const TextStyle(
                      color: Color(0xFF788196),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (expense.paymentMethod?.isNotEmpty ?? false) ...[
                    const SizedBox(width: 14),
                    const Icon(
                      Icons.payments_outlined,
                      size: 14,
                      color: Color(0xFF929BAD),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        expense.paymentMethod!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF788196),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (expense.attachmentUrl?.isNotEmpty ?? false)
                    const Tooltip(
                      message: 'Justificatif disponible',
                      child: Icon(
                        Icons.attach_file_rounded,
                        size: 17,
                        color: Color(0xFF8791A4),
                      ),
                    ),
                ],
              ),
              if (showActions &&
                  expense.approvalStatus ==
                      GtmExpenseModel.approvalPending &&
                  (onApprove != null || onReject != null)) ...[
                const SizedBox(height: 13),
                Row(
                  children: [
                    if (onReject != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReject,
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                          ),
                          label: const Text('Rejeter'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: gtmCoral,
                            side: BorderSide(
                              color: gtmCoral.withOpacity(.35),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                    if (onReject != null && onApprove != null)
                      const SizedBox(width: 9),
                    if (onApprove != null)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: onApprove,
                          icon: const Icon(
                            Icons.check_rounded,
                            size: 16,
                          ),
                          label: const Text('Approuver'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: gtmMint,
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
