
// lib/presentation/billing/pages/subscription_checkout_page.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../billing_routes.dart';
import '../providers/billing_provider.dart';

/// ---------------------------------------------------------------------------
/// SONA S.I — SUBSCRIPTION CHECKOUT
///
/// Responsabilités :
/// - Présenter le récapitulatif du plan choisi.
/// - Permettre le choix de la devise.
/// - Permettre le choix du moyen de paiement.
/// - Collecter les informations nécessaires au paiement.
/// - Préparer l'appel au Payment Service.
/// - Ne jamais confirmer un paiement côté client.
/// - Ne jamais stocker de clé secrète CinetPay dans Flutter.
///
/// Le backend reste l'autorité pour :
/// - Le montant réellement facturé.
/// - La devise autorisée.
/// - La validité du plan.
/// - L'identité du compte de facturation.
/// - La création de la transaction.
/// - La vérification du paiement.
/// - L'activation de l'abonnement.
/// ---------------------------------------------------------------------------

enum CheckoutPaymentMethod {
  mobileMoney,
  card,
}

enum CheckoutBillingPeriod {
  monthly,
  yearly,
}

class SubscriptionCheckoutPage extends ConsumerStatefulWidget {
  const SubscriptionCheckoutPage({
    super.key,
    this.planId,
    this.planCode,
    this.planName,
    this.amount,
    this.currency,
    this.billingPeriod,
    this.companyId,
  });

  final String? planId;
  final String? planCode;
  final String? planName;
  final num? amount;
  final String? currency;
  final String? billingPeriod;
  final String? companyId;

  @override
  ConsumerState<SubscriptionCheckoutPage> createState() =>
      _SubscriptionCheckoutPageState();
}

class _SubscriptionCheckoutPageState
    extends ConsumerState<SubscriptionCheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();

  CheckoutPaymentMethod _paymentMethod =
      CheckoutPaymentMethod.mobileMoney;

  late CheckoutBillingPeriod _billingPeriod;

  String _currency = 'USD';
  String _country = 'CD';

  bool _acceptTerms = false;
  bool _isSubmitting = false;

  String? _errorMessage;
  String? _informationMessage;

  static const List<String> _supportedCurrencies = [
    'USD',
    'CDF',
    'TZS',
    'KES',
    'RWF',
    'UGX',
    'XOF',
    'XAF',
    'EUR',
  ];

  static const Map<String, String> _countries = {
    'CD': 'République démocratique du Congo',
    'TZ': 'Tanzanie',
    'KE': 'Kenya',
    'RW': 'Rwanda',
    'UG': 'Ouganda',
    'SN': 'Sénégal',
    'CI': 'Côte d’Ivoire',
    'CM': 'Cameroun',
  };

  @override
  void initState() {
    super.initState();

    _currency = _normalizeCurrency(widget.currency);

    _billingPeriod = widget.billingPeriod?.toLowerCase() == 'yearly'
        ? CheckoutBillingPeriod.yearly
        : CheckoutBillingPeriod.monthly;
  }

  String _normalizeCurrency(String? value) {
    final currency = value?.toUpperCase();

    if (currency != null && _supportedCurrencies.contains(currency)) {
      return currency;
    }

    return 'USD';
  }

  String get _displayPlanName {
    final name = widget.planName?.trim();

    if (name != null && name.isNotEmpty) {
      return name;
    }

    final code = widget.planCode?.toUpperCase();

    if (code != null && code.isNotEmpty) {
      return code;
    }

    return 'Abonnement SONA S.I';
  }

  String get _displayPeriod {
    return _billingPeriod == CheckoutBillingPeriod.monthly
        ? 'Mensuel'
        : 'Annuel';
  }

  String get _formattedAmount {
    if (widget.amount == null) {
      return 'À confirmer par le serveur';
    }

    return '${widget.amount!.toStringAsFixed(2)} $_currency';
  }

  bool get _isEnterprisePlan {
    return widget.planCode?.toUpperCase() == 'ENTERPRISE';
  }

  bool get _hasRequiredPlanInformation {
    return (widget.planId?.trim().isNotEmpty ?? false) ||
        (widget.planCode?.trim().isNotEmpty ?? false);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // VALIDATION
  // -------------------------------------------------------------------------

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Veuillez saisir votre adresse e-mail.';
    }

    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if (!regex.hasMatch(email)) {
      return 'Adresse e-mail invalide.';
    }

    return null;
  }

  String? _validatePhone(String? value) {
    final phone = value?.trim() ?? '';

    if (_paymentMethod == CheckoutPaymentMethod.card && phone.isEmpty) {
      return null;
    }

    if (phone.isEmpty) {
      return 'Veuillez saisir votre numéro de téléphone.';
    }

    final normalized = phone.replaceAll(RegExp(r'[\s()-]'), '');

    if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(normalized)) {
      return 'Numéro de téléphone invalide.';
    }

    return null;
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Veuillez saisir le nom du titulaire.';
    }

    if (name.length < 2) {
      return 'Le nom est trop court.';
    }

    return null;
  }

  // -------------------------------------------------------------------------
  // UI STATE
  // -------------------------------------------------------------------------

  void _setError(String message) {
    if (!mounted) return;

    setState(() {
      _errorMessage = message;
      _informationMessage = null;
    });
  }

  void _setInformation(String message) {
    if (!mounted) return;

    setState(() {
      _informationMessage = message;
      _errorMessage = null;
    });
  }

  // -------------------------------------------------------------------------
  // PAYMENT SUBMISSION
  // -------------------------------------------------------------------------

  Future<void> _submitPayment() async {
    if (_isSubmitting) return;

    FocusScope.of(context).unfocus();

    if (!_hasRequiredPlanInformation) {
      _setError(
        'Les informations du plan sont incomplètes. '
        'Veuillez retourner à la sélection des abonnements.',
      );
      return;
    }

    if (_isEnterprisePlan) {
      _setInformation(
        'Le plan ENTERPRISE nécessite une proposition commerciale '
        'personnalisée. Contactez notre équipe commerciale.',
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_acceptTerms) {
      _setError(
        'Vous devez accepter les conditions de facturation '
        'avant de continuer.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _informationMessage = null;
    });

    try {
      // IMPORTANT :
      // Le lancement effectif du paiement sera relié au Payment Service
      // lorsque son contrat exact et celui de la Supabase Edge Function
      // seront harmonisés avec le repository et le provider.
      //
      // Ne pas créer de transaction fictive ici.
      // Ne pas afficher de paiement réussi ici.
      // Ne pas activer l'abonnement depuis Flutter.
      //
      // Le backend devra recevoir au minimum :
      // - plan_id ou plan_code ;
      // - billing_period ;
      // - currency ;
      // - country ;
      // - payment_method ;
      // - customer_name ;
      // - customer_email ;
      // - customer_phone si nécessaire.
      //
      // Le backend devra retrouver lui-même le compte entreprise
      // autorisé à effectuer cette opération.

      await Future<void>.delayed(Duration.zero);

      if (!mounted) return;

      _setInformation(
        'Le formulaire est validé. '
        'La connexion au service de paiement backend reste à finaliser. '
        'Aucune transaction n’a été créée.',
      );
    } catch (error) {
      _setError(
        'Impossible de préparer le paiement. '
        'Veuillez réessayer ultérieurement.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  // -------------------------------------------------------------------------
  // PAGE
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finaliser l’abonnement'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _isSubmitting
                ? null
                : () {
                    setState(() {
                      _errorMessage = null;
                      _informationMessage = null;
                    });
                  },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: _isSubmitting,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProgressIndicator(colorScheme),
                      const SizedBox(height: 24),
                      _buildHeader(theme),
                      const SizedBox(height: 24),
                      _buildPlanSummary(theme),
                      const SizedBox(height: 20),
                      _buildBillingPeriodSelector(theme),
                      const SizedBox(height: 20),
                      _buildCurrencySelector(theme),
                      const SizedBox(height: 24),
                      _buildCustomerInformation(theme),
                      const SizedBox(height: 24),
                      _buildPaymentMethodSelector(theme),
                      const SizedBox(height: 24),
                      _buildPaymentInformation(theme),
                      const SizedBox(height: 20),
                      _buildManualRenewalNotice(theme),
                      const SizedBox(height: 20),
                      _buildTermsAndConditions(theme),
                      const SizedBox(height: 20),
                      if (_errorMessage != null)
                        _buildMessage(
                          _errorMessage!,
                          isError: true,
                        ),
                      if (_informationMessage != null)
                        _buildMessage(
                          _informationMessage!,
                          isError: false,
                        ),
                      const SizedBox(height: 20),
                      _buildSubmitButton(colorScheme),
                      const SizedBox(height: 16),
                      _buildSecurityFooter(theme),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // PROGRESS
  // -------------------------------------------------------------------------

  Widget _buildProgressIndicator(ColorScheme colors) {
    return Row(
      children: [
        _progressStep(
          number: '1',
          label: 'Plan',
          completed: true,
          active: false,
          colors: colors,
        ),
        Expanded(
          child: Container(
            height: 2,
            color: colors.primary.withValues(alpha: 0.35),
          ),
        ),
        _progressStep(
          number: '2',
          label: 'Paiement',
          completed: false,
          active: true,
          colors: colors,
        ),
        Expanded(
          child: Container(
            height: 2,
            color: colors.outlineVariant,
          ),
        ),
        _progressStep(
          number: '3',
          label: 'Confirmation',
          completed: false,
          active: false,
          colors: colors,
        ),
      ],
    );
  }

  Widget _progressStep({
    required String number,
    required String label,
    required bool completed,
    required bool active,
    required ColorScheme colors,
  }) {
    final color = completed || active
        ? colors.primary
        : colors.onSurfaceVariant;

    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: completed ? colors.primary : Colors.transparent,
            border: Border.all(
              color: color,
              width: active ? 2 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: completed
              ? Icon(
                  Icons.check,
                  color: colors.onPrimary,
                  size: 18,
                )
              : Text(
                  number,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // HEADER
  // -------------------------------------------------------------------------

  Widget _buildHeader(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Presque terminé',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Configurez votre facturation et choisissez '
          'votre moyen de paiement.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // PLAN SUMMARY
  // -------------------------------------------------------------------------

  Widget _buildPlanSummary(ThemeData theme) {
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.workspace_premium_outlined,
                  color: colors.primary,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Votre abonnement',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _displayPlanName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.verified_outlined),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          _summaryRow('Formule', _displayPeriod),
          const SizedBox(height: 10),
          _summaryRow('Devise', _currency),
          const SizedBox(height: 10),
          _summaryRow(
            'Prix affiché',
            _formattedAmount,
            emphasized: true,
          ),
          const SizedBox(height: 12),
          Text(
            'Le montant définitif sera recalculé et validé '
            'par le serveur avant toute transaction.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool emphasized = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: emphasized ? FontWeight.bold : FontWeight.w600,
              fontSize: emphasized ? 17 : 14,
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // BILLING PERIOD
  // -------------------------------------------------------------------------

  Widget _buildBillingPeriodSelector(ThemeData theme) {
    return _section(
      title: 'Périodicité',
      subtitle: 'Choisissez votre cycle de facturation.',
      child: SegmentedButton<CheckoutBillingPeriod>(
        segments: const [
          ButtonSegment(
            value: CheckoutBillingPeriod.monthly,
            label: Text('Mensuel'),
            icon: Icon(Icons.calendar_month),
          ),
          ButtonSegment(
            value: CheckoutBillingPeriod.yearly,
            label: Text('Annuel'),
            icon: Icon(Icons.calendar_view_month),
          ),
        ],
        selected: {_billingPeriod},
        onSelectionChanged: (selection) {
          setState(() {
            _billingPeriod = selection.first;
          });
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // CURRENCY
  // -------------------------------------------------------------------------

  Widget _buildCurrencySelector(ThemeData theme) {
    return _section(
      title: 'Devise de facturation',
      subtitle: 'La devise doit être prise en charge par le tarif serveur.',
      child: DropdownButtonFormField<String>(
        value: _currency,
        isExpanded: true,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.currency_exchange),
        ),
        items: _supportedCurrencies.map((currency) {
          return DropdownMenuItem(
            value: currency,
            child: Text(currency),
          );
        }).toList(),
        onChanged: (value) {
          if (value == null) return;

          setState(() {
            _currency = value;
          });
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // CUSTOMER
  // -------------------------------------------------------------------------

  Widget _buildCustomerInformation(ThemeData theme) {
    return _section(
      title: 'Informations du titulaire',
      subtitle: 'Ces informations seront utilisées pour la facturation.',
      child: Column(
        children: [
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            validator: _validateName,
            decoration: const InputDecoration(
              labelText: 'Nom complet',
              hintText: 'Nom du titulaire',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: _validateEmail,
            decoration: const InputDecoration(
              labelText: 'Adresse e-mail',
              hintText: 'exemple@entreprise.com',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _country,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Pays',
              prefixIcon: Icon(Icons.public),
              border: OutlineInputBorder(),
            ),
            items: _countries.entries.map((entry) {
              return DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value),
              );
            }).toList(),
            onChanged: (value) {
              if (value == null) return;

              setState(() {
                _country = value;
              });
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: _validatePhone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(r'[0-9+\s()-]'),
              ),
            ],
            decoration: const InputDecoration(
              labelText: 'Numéro de téléphone',
              hintText: '+243...',
              prefixIcon: Icon(Icons.phone_outlined),
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // PAYMENT METHOD
  // -------------------------------------------------------------------------

  Widget _buildPaymentMethodSelector(ThemeData theme) {
    return _section(
      title: 'Moyen de paiement',
      subtitle: 'Sélectionnez votre méthode de règlement.',
      child: Column(
        children: [
          _paymentMethodTile(
            method: CheckoutPaymentMethod.mobileMoney,
            icon: Icons.phone_android,
            title: 'Mobile Money',
            description: 'Paiement depuis votre portefeuille mobile.',
          ),
          const SizedBox(height: 10),
          _paymentMethodTile(
            method: CheckoutPaymentMethod.card,
            icon: Icons.credit_card,
            title: 'Carte bancaire',
            description: 'Paiement par carte via le prestataire.',
          ),
        ],
      ),
    );
  }

  Widget _paymentMethodTile({
    required CheckoutPaymentMethod method,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final selected = _paymentMethod == method;
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () {
        setState(() {
          _paymentMethod = method;
        });
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
          color: selected
              ? colors.primary.withValues(alpha: 0.05)
              : colors.surface,
        ),
        child: Row(
          children: [
            Icon(icon, color: colors.primary, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Radio<CheckoutPaymentMethod>(
              value: method,
              groupValue: _paymentMethod,
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _paymentMethod = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // PAYMENT INFORMATION
  // -------------------------------------------------------------------------

  Widget _buildPaymentInformation(ThemeData theme) {
    final isMobileMoney =
        _paymentMethod == CheckoutPaymentMethod.mobileMoney;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isMobileMoney ? Icons.phone_android : Icons.lock_outline,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMobileMoney
                      ? 'Paiement Mobile Money'
                      : 'Paiement par carte',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  isMobileMoney
                      ? 'Le prestataire vérifiera la compatibilité '
                          'de votre pays, opérateur et devise avant '
                          'de créer la transaction.'
                      : 'Les informations sensibles de votre carte '
                          'seront saisies sur l’interface sécurisée '
                          'du prestataire de paiement.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // MANUAL RENEWAL
  // -------------------------------------------------------------------------

  Widget _buildManualRenewalNotice(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.45),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.event_repeat_outlined,
            color: theme.colorScheme.onTertiaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Renouvellement manuel : votre abonnement ne sera '
              'pas automatiquement débité à l’échéance. '
              'Vous pourrez renouveler depuis votre espace de facturation.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // TERMS
  // -------------------------------------------------------------------------

  Widget _buildTermsAndConditions(ThemeData theme) {
    return CheckboxListTile(
      value: _acceptTerms,
      onChanged: (value) {
        setState(() {
          _acceptTerms = value ?? false;
        });
      },
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: const Text(
        'J’accepte les conditions de facturation et les '
        'conditions applicables à mon abonnement.',
        style: TextStyle(fontSize: 13),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // MESSAGE
  // -------------------------------------------------------------------------

  Widget _buildMessage(
    String message, {
    required bool isError,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError
            ? colors.errorContainer
            : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            color: isError
                ? colors.onErrorContainer
                : colors.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: isError
                    ? colors.onErrorContainer
                    : colors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // SUBMIT
  // -------------------------------------------------------------------------

  Widget _buildSubmitButton(ColorScheme colors) {
    return SizedBox(
      height: 56,
      child: FilledButton(
        onPressed: _isSubmitting ? null : _submitPayment,
        child: _isSubmitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline),
                  SizedBox(width: 10),
                  Text(
                    'Continuer vers le paiement',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // SECURITY FOOTER
  // -------------------------------------------------------------------------

  Widget _buildSecurityFooter(ThemeData theme) {
    return Column(
      children: [
        Icon(
          Icons.verified_user_outlined,
          color: theme.colorScheme.onSurfaceVariant,
          size: 22,
        ),
        const SizedBox(height: 8),
        Text(
          'Paiement sécurisé · Vérification serveur · '
          'Aucune clé secrète stockée dans l’application',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // SECTION BUILDER
  // -------------------------------------------------------------------------

  Widget _section({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        child,
      ],
    );
  }
}
