import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../billing_core.dart';

abstract final class BillingColors {
  static const deepBlue = Color(0xFF0B1F3A);
  static const blueSoft = Color(0xFF16324F);
  static const gold = Color(0xFFC9A227);
  static const bg = Color(0xFFF6F7F9);
  static const card = Colors.white;
  static const text = Color(0xFF182230);
  static const soft = Color(0xFF667085);
  static const line = Color(0xFFE4E7EC);
  static const success = Color(0xFF1B7A43);
  static const successBg = Color(0xFFE8F5EE);
  static const danger = Color(0xFFB3372F);
  static const dangerBg = Color(0xFFFBEDEC);
  static const pending = Color(0xFFB07C10);
  static const pendingBg = Color(0xFFFBF3E0);
  static const info = Color(0xFF1D4ED8);
  static const infoBg = Color(0xFFEAF0FE);
}

abstract final class BillingFormat {
  static String money(num minor, String currency) {
    final exp = BillingCurrency.decimalDigits(currency);
    final e = exp < 0 ? 0 : exp;
    final value = minor / (e == 0 ? 1 : (10 * e));
    final pattern = e == 0 ? '#,##0' : '#,##0.${'0' * e}';
    return '${NumberFormat(pattern, 'fr_FR').format(value)} $currency';
  }

  static String date(DateTime? d) {
    if (d == null) return '—';
    return DateFormat('dd/MM/yyyy').format(d.toLocal());
  }

  static String dateTime(DateTime? d) {
    if (d == null) return '—';
    return DateFormat('dd/MM/yyyy HH:mm').format(d.toLocal());
  }
}

/// Chip de statut unifié (abonnement / transaction / facture / tentative).
class BillingStatusChip extends StatelessWidget {
  const BillingStatusChip({super.key, required this.status, this.compact = false});

  final String status;
  final bool compact;

  static (Color, Color, String) resolve(String raw) {
    final s = raw.trim().toLowerCase();
    switch (s) {
      case 'active':
      case 'success':
      case 'succeeded':
      case 'paid':
        return (BillingColors.success, BillingColors.successBg,
            s == 'paid' ? 'Payée' : s == 'active' ? 'Actif' : 'Confirmé');
      case 'trialing':
        return (BillingColors.info, BillingColors.infoBg, 'Essai');
      case 'pending':
      case 'processing':
      case 'initialized':
      case 'created':
      case 'initiated':
      case 'issued':
      case 'partially_paid':
        return (BillingColors.pending, BillingColors.pendingBg,
            s == 'issued' ? 'Émise' : s == 'partially_paid' ? 'Partiel' : 'En cours');
      case 'grace_period':
      case 'past_due':
      case 'overdue':
      case 'unpaid':
        return (BillingColors.pending, BillingColors.pendingBg,
            s == 'grace_period' ? 'Grâce' : s == 'overdue' ? 'En retard' : 'À régler');
      case 'failed':
      case 'cancelled':
      case 'canceled':
      case 'expired':
      case 'suspended':
      case 'voided':
      case 'incomplete_expired':
      case 'uncollectible':
        return (BillingColors.danger, BillingColors.dangerBg,
            s == 'failed' ? 'Échoué'
            : s == 'expired' ? 'Expiré'
            : s == 'suspended' ? 'Suspendu'
            : s == 'voided' ? 'Annulée'
            : 'Annulé');
      case 'refunded':
      case 'partially_refunded':
        return (BillingColors.info, BillingColors.infoBg, 'Remboursé');
      case 'draft':
        return (BillingColors.soft, BillingColors.bg, 'Brouillon');
      default:
        return (BillingColors.soft, BillingColors.bg, raw);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (fg, bg, label) = resolve(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class BillingCard extends StatelessWidget {
  const BillingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: BillingColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BillingColors.line),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: card);
  }
}

class BillingSection extends StatelessWidget {
  const BillingSection({super.key, required this.title, this.action, this.child});

  final String title;
  final Widget? action;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: BillingColors.text,
                  ),
                ),
              ),
              if (action != null) action!,
            ],
          ),
        ),
        if (child != null) child!,
      ],
    );
  }
}

class BillingEmpty extends StatelessWidget {
  const BillingEmpty({super.key, required this.label, this.icon = Icons.inbox_outlined});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Column(
        children: [
          Icon(icon, size: 34, color: BillingColors.soft),
          const SizedBox(height: 8),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: BillingColors.soft, fontSize: 13)),
        ],
      ),
    );
  }
}

class BillingErrorBanner extends StatelessWidget {
  const BillingErrorBanner({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BillingColors.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BillingColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: BillingColors.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                style: const TextStyle(color: BillingColors.danger, fontSize: 12.5)),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class BillingPrimaryButton extends StatelessWidget {
  const BillingPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
    this.gold = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: gold ? BillingColors.gold : BillingColors.deepBlue,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
                  Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ],
              ),
      ),
    );
  }
}
