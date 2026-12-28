
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_financial_alert_card.dart

import 'package:flutter/material.dart';

import '../gtm_core.dart';

enum GtmFinancialAlertLevel {
  info,
  warning,
  critical,
  success,
}

class GtmFinancialAlertCard extends StatelessWidget {
  const GtmFinancialAlertCard({
    super.key,
    required this.title,
    required this.description,
    this.level = GtmFinancialAlertLevel.info,
    this.amount,
    this.currency,
    this.date,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    this.showBorder = true,
  });

  final String title;
  final String description;
  final GtmFinancialAlertLevel level;
  final num? amount;
  final String? currency;
  final DateTime? date;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;
  final bool showBorder;

  Color get _color {
    switch (level) {
      case GtmFinancialAlertLevel.info:
        return gtmIris;
      case GtmFinancialAlertLevel.warning:
        return gtmAmber;
      case GtmFinancialAlertLevel.critical:
        return gtmCoral;
      case GtmFinancialAlertLevel.success:
        return gtmMint;
    }
  }

  IconData get _icon {
    if (icon != null) return icon!;

    switch (level) {
      case GtmFinancialAlertLevel.info:
        return Icons.info_outline_rounded;
      case GtmFinancialAlertLevel.warning:
        return Icons.warning_amber_rounded;
      case GtmFinancialAlertLevel.critical:
        return Icons.error_outline_rounded;
      case GtmFinancialAlertLevel.success:
        return Icons.check_circle_outline_rounded;
    }
  }

  String _formatDate(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }

  String _levelLabel(BuildContext context) {
    switch (level) {
      case GtmFinancialAlertLevel.info:
        return gs(context, 'Information', 'Information', 'Taarifa');
      case GtmFinancialAlertLevel.warning:
        return gs(context, 'Attention', 'Warning', 'Tahadhari');
      case GtmFinancialAlertLevel.critical:
        return gs(context, 'Critique', 'Critical', 'Muhimu sana');
      case GtmFinancialAlertLevel.success:
        return gs(context, 'Réussi', 'Success', 'Imefanikiwa');
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(18),
        border: showBorder
            ? Border.all(
                color: color.withOpacity(0.22),
                width: 1,
              )
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: compact ? 36 : 42,
            height: compact ? 36 : 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              _icon,
              color: color,
              size: compact ? 19 : 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: gtmInk,
                          fontSize: compact ? 13 : 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.13),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _levelLabel(context),
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    color: gtmSoft,
                    fontSize: compact ? 11.5 : 12.5,
                    height: 1.45,
                  ),
                ),
                if (amount != null || date != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      if (amount != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 14,
                              color: color,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              gtmMoney(amount, currency ?? ''),
                              style: TextStyle(
                                color: gtmInk,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      if (date != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 13,
                              color: gtmSoft,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _formatDate(date!),
                              style: TextStyle(
                                color: gtmSoft,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        foregroundColor: color,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 0,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            actionLabel!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
