
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_account_balance_card.dart

import 'package:flutter/material.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_account_model.dart';

class GtmAccountBalanceCard extends StatelessWidget {
  const GtmAccountBalanceCard({
    super.key,
    required this.account,
    this.onTap,
    this.onEdit,
    this.onTransactions,
    this.showActions = false,
    this.compact = false,
  });

  final GtmFinancialAccountModel account;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onTransactions;
  final bool showActions;
  final bool compact;

  Color get _accountColor {
    if (account.color == null || account.color!.isEmpty) {
      return account.isCash
          ? gtmMint
          : account.isBank
              ? gtmIris
              : account.isMobileMoney
                  ? gtmAmber
                  : const Color(0xFF64748B);
    }

    final value = account.color!.replaceAll('#', '');
    final normalized = value.length == 6 ? 'FF$value' : value;

    try {
      return Color(int.parse(normalized, radix: 16));
    } catch (_) {
      return gtmIris;
    }
  }

  IconData get _accountIcon {
    switch (account.accountType) {
      case GtmFinancialAccountModel.typeCash:
        return Icons.payments_rounded;
      case GtmFinancialAccountModel.typeBank:
        return Icons.account_balance_rounded;
      case GtmFinancialAccountModel.typeMobileMoney:
        return Icons.phone_android_rounded;
      case GtmFinancialAccountModel.typeCard:
        return Icons.credit_card_rounded;
      default:
        return Icons.account_balance_wallet_rounded;
    }
  }

  String get _accountTypeLabel {
    switch (account.accountType) {
      case GtmFinancialAccountModel.typeCash:
        return 'Caisse';
      case GtmFinancialAccountModel.typeBank:
        return 'Banque';
      case GtmFinancialAccountModel.typeMobileMoney:
        return 'Mobile Money';
      case GtmFinancialAccountModel.typeCard:
        return 'Carte';
      default:
        return 'Autre compte';
    }
  }

  String get _providerLabel {
    final provider = account.providerName?.trim();
    final institution = account.institutionName?.trim();

    if (provider != null && provider.isNotEmpty) {
      return provider;
    }

    if (institution != null && institution.isNotEmpty) {
      return institution;
    }

    return _accountTypeLabel;
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Expanded(
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: _accountColor,
          side: BorderSide(
            color: _accountColor.withOpacity(.30),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 10,
          ),
          textStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = _accountColor;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: EdgeInsets.all(compact ? 13 : 17),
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
                    width: compact ? 39 : 45,
                    height: compact ? 39 : 45,
                    decoration: BoxDecoration(
                      color: color.withOpacity(.11),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _accountIcon,
                      color: color,
                      size: compact ? 19 : 22,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.name,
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
                          _providerLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF929BAD),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (account.isDefault)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: gtmIris.withOpacity(.09),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Principal',
                        style: TextStyle(
                          color: gtmIris,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: compact ? 15 : 20),
              const Text(
                'Solde disponible',
                style: TextStyle(
                  color: Color(0xFF929BAD),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                gtmMoney(account.currentBalance, account.currency),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: account.hasNegativeBalance
                      ? gtmCoral
                      : const Color(0xFF172033),
                  fontSize: compact ? 20 : 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: color.withOpacity(.09),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _accountTypeLabel,
                      style: TextStyle(
                        color: color,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (!account.isActive)
                    const Text(
                      'Inactif',
                      style: TextStyle(
                        color: gtmCoral,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else if (account.isReconciled)
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          color: gtmMint,
                          size: 13,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Rapproché',
                          style: TextStyle(
                            color: gtmMint,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  else
                    const Text(
                      'Actif',
                      style: TextStyle(
                        color: gtmMint,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              if (account.accountNumber?.isNotEmpty ?? false) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.credit_card_outlined,
                      color: Color(0xFF929BAD),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        account.accountNumber!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF788196),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (showActions &&
                  (onEdit != null || onTransactions != null)) ...[
                const SizedBox(height: 13),
                Row(
                  children: [
                    if (onTransactions != null)
                      _actionButton(
                        icon: Icons.receipt_long_outlined,
                        label: 'Transactions',
                        onPressed: onTransactions,
                      ),
                    if (onTransactions != null && onEdit != null)
                      const SizedBox(width: 9),
                    if (onEdit != null)
                      _actionButton(
                        icon: Icons.edit_outlined,
                        label: 'Modifier',
                        onPressed: onEdit,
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
