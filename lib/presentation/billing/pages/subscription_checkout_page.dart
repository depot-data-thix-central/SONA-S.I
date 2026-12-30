// lib/presentation/billing/pages/subscription_checkout_page.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/billing_payment_model.dart';
import '../billing_core.dart';
import '../billing_routes.dart';
import '../models/billing_models.dart';
import '../providers/billing_provider.dart';
import '../services/payment_service.dart';
import '../widgets/billing_theme.dart';

/// ---------------------------------------------------------------------------
/// NYIKA IA — SUBSCRIPTION CHECKOUT (v2, paiement réel)
///
/// Modes :
///  - Plan   : ?plan_id=…&price_id=…&period=monthly|yearly
///  - Facture: ?invoice_id=…  (renouvellement, upgrade, impayé)
///
/// Le backend reste l'unique autorité :
///  - montant recalculé serveur (le client n'envoie JAMAIS de montant) ;
///  - devise verrouillée sur le compte marchand (CDF pour le compte RDC) ;
///  - création facture + transaction + notify_token côté serveur ;
///  - aucune confirmation de paiement côté client.
/// ---------------------------------------------------------------------------

enum CheckoutPaymentMethod { mobileMoney, card }

enum CheckoutBillingPeriod { monthly, yearly }

class SubscriptionCheckoutPage extends ConsumerStatefulWidget {
  const SubscriptionCheckoutPage({
    super.key,
    this.planId,
    this.planCode,
    this.priceId,
    this.invoiceId,
    this.billingPeriod,
    this.companyId,
    // Paramètres legacy acceptés pour compatibilité d'appel,
    // JAMAIS utilisés comme montant/devise de paiement.
    this.planName,
    @Deprecated('Affichage uniquement — le montant vient du serveur.')
    this.amount,
    @Deprecated('La devise est fixée par le compte marchand.')
    this.currency,
  });

  final String? planId;
  final String? planCode;
  final String? priceId;
  final String? invoiceId;
  final String? billingPeriod;
  final String? companyId;
  final String? planName;
  final num? amount;
  final String? currency;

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

  CheckoutPaymentMethod _paymentMethod = CheckoutPaymentMethod.mobileMoney;
  late CheckoutBillingPeriod _billingPeriod;

  bool _acceptTerms = false;
  bool _isSubmitting = false;
  bool _loadingData = false;

  String? _errorMessage;
  String? _informationMessage;

  Map<String, dynamic>? _invoice;

  /// Clé d'idempotence : stable tant que les paramètres ne changent pas,
  /// régénérée si la périodicité change (nouveau montant serveur).
  String _idempotencyKey = PaymentService.newIdempotencyKey();

  bool get _isInvoiceMode =>
      widget.invoiceId != null && widget.invoiceId!.trim().isNotEmpty;

  bool get _periodLocked => _isInvoiceMode || widget.priceId != null;

  @override
  void initState() {
    super.initState();
    _billingPeriod = widget.billingPeriod?.toLowerCase() == 'yearly'
        ? CheckoutBillingPeriod.yearly
        : CheckoutBillingPeriod.monthly;

    final user = Supabase.instance.client.auth.currentUser;
    _emailController.text = user?.email ?? '';

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prepare();
    });
  }

  Future<void> _prepare() async {
    if (_loadingData) return;
    setState(() => _loadingData = true);
    try {
      final notifier = ref.read(billingNotifierProvider.notifier);
      final state = ref.read(billingProvider).valueOrNull;

      if (state == null || state.plans.isEmpty || state.account == null) {
        await notifier.refreshAll();
      }
      if (!mounted) return;

      final fresh = ref.read(billingProvider).valueOrNull;
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = fresh?.account?.accountName ?? '';
      }
      if (_phoneController.text.trim().isEmpty) {
        for (final m in fresh?.paymentMethods ?? const <BillingPaymentMethodModel>[]) {
          if (!m.isCard && (m.phoneNumber ?? '').isNotEmpty) {
            _phoneController.text = m.phoneNumber!;
            break;
          }
        }
      }

      if (_isInvoiceMode) {
        final inv = await notifier.loadInvoice(widget.invoiceId!);
        if (!mounted) return;
        setState(() => _invoice = inv);
        if (inv == null) {
          _setError('Facture introuvable ou accès refusé.');
        } else if (!BillingInvoiceStatus.getIsPayable(
            inv['status']?.toString() ?? '')) {
          _setInformation(
            'Cette facture n’est plus payable (statut : ${inv['status']}).',
          );
        }
      }
    } catch (e) {
      _setError(_humanError(e));
    } finally {
      if (mounted) setState(() => _loadingData = false);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // RÉSOLUTION SERVEUR (plan / prix / facture)
  // -------------------------------------------------------------------------

  SubscriptionPlanModel? _resolvePlan(BillingState state) {
    if (widget.planId != null) {
      for (final p in state.plans) {
        if (p.id == widget.planId) return p;
      }
    }
    if (widget.planCode != null) {
      final code = widget.planCode!.trim().toUpperCase();
      for (final p in state.plans) {
        if (p.code == code) return p;
      }
    }
    return null;
  }

  PlanPriceModel? _resolvePrice(BillingState state) {
    if (widget.priceId != null) {
      for (final p in state.prices) {
        if (p.id == widget.priceId) return p;
      }
      return null;
    }
    final plan = _resolvePlan(state);
    if (plan == null) return null;
    return state.priceFor(plan.id, _billingPeriod.name);
  }

  int _taxFor(PlanPriceModel price) {
    final raw = price.metadata['tax_percent'];
    final pct = raw is num ? raw.toDouble() : double.tryParse('$raw') ?? 0;
    return (price.amountMinor * pct / 100).round();
  }

  int? _invoiceRemaining() {
    final inv = _invoice;
    if (inv == null) return null;
    final total = (inv['total_amount_minor'] as num?)?.toInt() ?? 0;
    final paid = (inv['paid_amount_minor'] as num?)?.toInt() ?? 0;
    return (total - paid).clamp(0, total);
  }

  String get _currency {
    if (_isInvoiceMode && _invoice != null) {
      return _invoice!['currency']?.toString() ?? BillingConfig.defaultCurrency;
    }
    final state = ref.read(billingProvider).valueOrNull;
    return state?.currency ?? BillingConfig.defaultCurrency;
  }

  String get _displayTitle {
    if (_isInvoiceMode) {
      return _invoice?['description']?.toString() ??
          'Facture ${_invoice?['invoice_number'] ?? ''}';
    }
    final state = ref.read(billingProvider).valueOrNull ?? const BillingState();
    final plan = _resolvePlan(state);
    if (plan != null) return plan.name;
    if ((widget.planName ?? '').trim().isNotEmpty) return widget.planName!;
    if ((widget.planCode ?? '').trim().isNotEmpty) {
      return widget.planCode!.toUpperCase();
    }
    return 'Abonnement NYIKA IA';
  }

  String get _displayPeriod {
    if (_isInvoiceMode) {
      return 'Facture ${_invoice?['invoice_number'] ?? widget.invoiceId}';
    }
    return _billingPeriod == CheckoutBillingPeriod.monthly ? 'Mensuel' : 'Annuel';
  }

  String _displayAmount(BillingState state) {
    if (_isInvoiceMode) {
      final remaining = _invoiceRemaining();
      if (remaining == null) return 'Chargement de la facture…';
      return BillingFormat.money(remaining, _currency);
    }
    final price = _resolvePrice(state);
    if (price == null) return 'Calculé par le serveur';
    return BillingFormat.money(price.amountMinor + _taxFor(price), price.currency);
  }

  bool get _isEnterprisePlan =>
      widget.planCode?.trim().toUpperCase() == BillingPlan.enterprise;

  bool get _isFreePlan =>
      widget.planCode?.trim().toUpperCase() == BillingPlan.free;

  bool get _hasRequiredInformation =>
      _isInvoiceMode ||
      (widget.planId?.trim().isNotEmpty ?? false) ||
      (widget.planCode?.trim().isNotEmpty ?? false) ||
      (widget.priceId?.trim().isNotEmpty ?? false);

  bool get _invoicePayable {
    if (!_isInvoiceMode) return true;
    final inv = _invoice;
    if (inv == null) return false;
    final remaining = _invoiceRemaining() ?? 0;
    return remaining > 0 &&
        BillingInvoiceStatus.getIsPayable(inv['status']?.toString() ?? '');
  }

  // -------------------------------------------------------------------------
  // VALIDATION
  // -------------------------------------------------------------------------

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Veuillez saisir votre adresse e-mail.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Adresse e-mail invalide.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    if (_paymentMethod == CheckoutPaymentMethod.card) return null;
    final phone = (value ?? '').replaceAll(RegExp(r'[\s()-]'), '');
    if (phone.isEmpty) return 'Veuillez saisir votre numéro Mobile Money.';
    if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(phone)) {
      return 'Numéro de téléphone invalide.';
    }
    return null;
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Veuillez saisir le nom du titulaire.';
    if (name.length < 2) return 'Le nom est trop court.';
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

  String _humanError(Object e) {
    final s = e.toString();
    if (s.contains('PRICE_NOT_CONFIGURED')) {
      return 'Tarif $_currency non configuré côté serveur pour cette '
          'périodicité. Contactez le support.';
    }
    if (s.contains('UNSUPPORTED_CURRENCY')) {
      return 'La devise de votre compte ne correspond pas au compte '
          'marchand. Contactez le support.';
    }
    if (s.contains('RATE_LIMITED')) {
      return 'Trop de tentatives. Patientez une minute puis réessayez.';
    }
    if (s.contains('CINETPAY_AUTH_FAILED') ||
        s.contains('CONFIG_MISSING')) {
      return 'Le service de paiement est momentanément indisponible. '
          'Réessayez plus tard.';
    }
    if (s.contains('INVALID_INVOICE_STATE')) {
      return 'Cette facture n’est plus payable.';
    }
    if (s.contains('CONTACT_SALES')) {
      return 'L’offre ENTERPRISE nécessite un contrat commercial.';
    }
    if (s.contains('USE_CREATE_SUBSCRIPTION')) {
      return 'L’offre FREE s’active directement depuis la page des offres.';
    }
    return s;
  }

  // -------------------------------------------------------------------------
  // PAIEMENT RÉEL
  // -------------------------------------------------------------------------

  Future<void> _submitPayment() async {
    if (_isSubmitting || _loadingData) return;
    FocusScope.of(context).unfocus();

    if (!_hasRequiredInformation) {
      _setError('Informations du plan incomplètes. '
          'Revenez à la sélection des abonnements.');
      return;
    }
    if (_isEnterprisePlan) {
      _setInformation('Le plan ENTERPRISE nécessite une proposition '
          'commerciale personnalisée. Contactez notre équipe commerciale.');
      return;
    }
    if (_isFreePlan) {
      _setInformation('L’offre FREE s’active gratuitement depuis la page '
          'des offres, sans paiement.');
      return;
    }
    if (_isInvoiceMode && !_invoicePayable) {
      _setError('Cette facture n’est pas payable (déjà réglée, annulée '
          'ou en cours de chargement).');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptTerms) {
      _setError('Vous devez accepter les conditions de facturation '
          'avant de continuer.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _informationMessage = null;
    });

    try {
      final state = ref.read(billingProvider).valueOrNull ?? const BillingState();

      final session = await PaymentService().initiate(
        planId: _isInvoiceMode ? null : widget.planId,
        planCode: _isInvoiceMode ? null : widget.planCode,
        priceId: _isInvoiceMode ? null : widget.priceId,
        invoiceId: _isInvoiceMode ? widget.invoiceId : null,
        subscriptionId: _isInvoiceMode ? null : state.subscription?.id,
        billingAccountId: state.account?.id,
        billingPeriod: _billingPeriod.name,
        method: _paymentMethod == CheckoutPaymentMethod.card
            ? PaymentMethodType.bankCard
            : PaymentMethodType.mobileMoney,
        phoneNumber: _phoneController.text.trim(),
        customerEmail: _emailController.text.trim(),
        customerName: _nameController.text.trim(),
        idempotencyKey: _idempotencyKey,
      );
      if (!mounted) return;

      // Redirection vers la passerelle UNIQUEMENT si nécessaire.
      // Le retour sur success_url ne vaudra JAMAIS confirmation.
      final url = session.paymentUrl;
      if (url != null && url.isNotEmpty) {
        try {
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        } catch (_) {
          // L'écran processing propose "Rouvrir la page de paiement".
        }
      }
      if (mounted) {
        context.go(BillingRoutes.processingPath(session.paymentId, url: url));
      }
    } catch (e) {
      _setError(_humanError(e));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // -------------------------------------------------------------------------
  // PAGE
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(billingProvider).valueOrNull ?? const BillingState();

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: const Text('Finaliser l’abonnement',
            style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _isSubmitting || _loadingData ? null : _prepare,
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
                      _buildProgressIndicator(),
                      const SizedBox(height: 24),
                      _buildHeader(),
                      const SizedBox(height: 24),
                      _buildPlanSummary(state),
                      const SizedBox(height: 20),
                      if (!_periodLocked) ...[
                        _buildBillingPeriodSelector(),
                        const SizedBox(height: 20),
                      ],
                      _buildCurrencyNotice(),
                      const SizedBox(height: 24),
                      _buildCustomerInformation(state),
                      const SizedBox(height: 24),
                      _buildPaymentMethodSelector(),
                      const SizedBox(height: 24),
                      _buildPaymentInformation(),
                      const SizedBox(height: 20),
                      _buildManualRenewalNotice(),
                      const SizedBox(height: 20),
                      _buildTermsAndConditions(),
                      const SizedBox(height: 20),
                      if (_loadingData)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Center(
                            child: CircularProgressIndicator(
                                color: BillingColors.deepBlue),
                          ),
                        ),
                      if (_errorMessage != null)
                        _buildMessage(_errorMessage!, isError: true),
                      if (_informationMessage != null)
                        _buildMessage(_informationMessage!, isError: false),
                      const SizedBox(height: 20),
                      _buildSubmitButton(state),
                      const SizedBox(height: 16),
                      _buildSecurityFooter(),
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

  Widget _buildProgressIndicator() {
    return Row(
      children: [
        _progressStep(number: '1', label: 'Plan', completed: true, active: false),
        Expanded(
          child: Container(
              height: 2, color: BillingColors.deepBlue.withValues(alpha: 0.35)),
        ),
        _progressStep(number: '2', label: 'Paiement', completed: false, active: true),
        Expanded(child: Container(height: 2, color: BillingColors.line)),
        _progressStep(number: '3', label: 'Confirmation', completed: false, active: false),
      ],
    );
  }

  Widget _progressStep({
    required String number,
    required String label,
    required bool completed,
    required bool active,
  }) {
    final color = completed || active ? BillingColors.deepBlue : BillingColors.soft;
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: completed ? BillingColors.deepBlue : Colors.transparent,
            border: Border.all(color: color, width: active ? 2 : 1),
          ),
          alignment: Alignment.center,
          child: completed
              ? const Icon(Icons.check, color: Colors.white, size: 18)
              : Text(number,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 7),
        Text(label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: active ? FontWeight.bold : FontWeight.normal,
            )),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // HEADER
  // -------------------------------------------------------------------------

  Widget _buildHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Presque terminé',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        SizedBox(height: 8),
        Text(
          'Configurez votre facturation et choisissez votre moyen de paiement.',
          style: TextStyle(color: BillingColors.soft, fontSize: 13.5),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // RÉCAPITULATIF (données serveur)
  // -------------------------------------------------------------------------

  Widget _buildPlanSummary(BillingState state) {
    final price = _isInvoiceMode ? null : _resolvePrice(state);
    final tax = price == null ? 0 : _taxFor(price);

    return BillingCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: BillingColors.deepBlue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.workspace_premium_outlined,
                    color: BillingColors.deepBlue, size: 25),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isInvoiceMode ? 'Règlement de facture' : 'Votre abonnement',
                      style: const TextStyle(
                          fontSize: 12, color: BillingColors.soft),
                    ),
                    const SizedBox(height: 4),
                    Text(_displayTitle,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              const Icon(Icons.verified_outlined, color: BillingColors.gold),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: BillingColors.line),
          const SizedBox(height: 10),
          _summaryRow('Formule', _displayPeriod),
          const SizedBox(height: 8),
          _summaryRow('Devise', _currency),
          if (price != null) ...[
            const SizedBox(height: 8),
            _summaryRow('Sous-total',
                BillingFormat.money(price.amountMinor, price.currency)),
            if (tax > 0) ...[
              const SizedBox(height: 8),
              _summaryRow('Taxes', BillingFormat.money(tax, price.currency)),
            ],
          ],
          const SizedBox(height: 8),
          _summaryRow(
            _isInvoiceMode ? 'Reste à payer' : 'Total (serveur)',
            _displayAmount(state),
            emphasized: true,
          ),
          const SizedBox(height: 12),
          const Text(
            'Le montant définitif est recalculé et validé par le serveur '
            'avant toute transaction. Aucune donnée de carte ne transite '
            'par l’application.',
            style: TextStyle(fontSize: 11.5, color: BillingColors.soft),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool emphasized = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(color: BillingColors.soft, fontSize: 13)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
              fontSize: emphasized ? 17 : 14,
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // PÉRIODICITÉ (mode plan uniquement, hors price_id explicite)
  // -------------------------------------------------------------------------

  Widget _buildBillingPeriodSelector() {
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
            // Nouveau montant serveur -> nouvelle clé d'idempotence.
            _idempotencyKey = PaymentService.newIdempotencyKey();
          });
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // DEVISE — verrouillée compte marchand (pas de sélecteur libre)
  // -------------------------------------------------------------------------

  Widget _buildCurrencyNotice() {
    return BillingCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.currency_exchange, color: BillingColors.gold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Devise de facturation : $_currency — fixée par votre compte '
              'marchand. Le serveur applique le tarif correspondant.',
              style: const TextStyle(fontSize: 12, color: BillingColors.soft),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // TITULAIRE
  // -------------------------------------------------------------------------

  Widget _buildCustomerInformation(BillingState state) {
    final country = state.account?.countryCode ?? 'CD';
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
          TextFormField(
            initialValue: country,
            readOnly: true,
            decoration: const InputDecoration(
              labelText: 'Pays du compte marchand',
              prefixIcon: Icon(Icons.public),
              border: OutlineInputBorder(),
              filled: true,
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            validator: _validatePhone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
            ],
            decoration: InputDecoration(
              labelText: _paymentMethod == CheckoutPaymentMethod.card
                  ? 'Numéro de téléphone (optionnel pour carte)'
                  : 'Numéro Mobile Money',
              hintText: '+243...',
              prefixIcon: const Icon(Icons.phone_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // MOYEN DE PAIEMENT
  // -------------------------------------------------------------------------

  Widget _buildPaymentMethodSelector() {
    return _section(
      title: 'Moyen de paiement',
      subtitle: 'Sélectionnez votre méthode de règlement.',
      child: Column(
        children: [
          _paymentMethodTile(
            method: CheckoutPaymentMethod.mobileMoney,
            icon: Icons.phone_android,
            title: 'Mobile Money',
            description: 'Opérateur choisi sur la page sécurisée CinetPay.',
          ),
          const SizedBox(height: 10),
          _paymentMethodTile(
            method: CheckoutPaymentMethod.card,
            icon: Icons.credit_card,
            title: 'Carte bancaire',
            description: 'Saisie sur la page sécurisée CinetPay.',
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
    return InkWell(
      onTap: () => setState(() => _paymentMethod = method),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? BillingColors.deepBlue : BillingColors.line,
            width: selected ? 2 : 1,
          ),
          color: selected
              ? BillingColors.deepBlue.withValues(alpha: 0.04)
              : BillingColors.card,
        ),
        child: Row(
          children: [
            Icon(icon, color: BillingColors.deepBlue, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(description,
                      style: const TextStyle(
                          color: BillingColors.soft, fontSize: 12)),
                ],
              ),
            ),
            Radio<CheckoutPaymentMethod>(
              value: method,
              groupValue: _paymentMethod,
              onChanged: (value) {
                if (value == null) return;
                setState(() => _paymentMethod = value);
              },
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // INFORMATION PAIEMENT
  // -------------------------------------------------------------------------

  Widget _buildPaymentInformation() {
    final isMobileMoney = _paymentMethod == CheckoutPaymentMethod.mobileMoney;
    return BillingCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isMobileMoney ? Icons.phone_android : Icons.lock_outline,
            color: BillingColors.deepBlue,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMobileMoney ? 'Paiement Mobile Money' : 'Paiement par carte',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  isMobileMoney
                      ? 'Le prestataire vérifie la compatibilité de votre '
                          'pays, opérateur et devise avant de créer la '
                          'transaction. Vous recevrez une demande de '
                          'confirmation sur votre téléphone.'
                      : 'Les informations sensibles de votre carte sont '
                          'saisies uniquement sur l’interface sécurisée du '
                          'prestataire de paiement.',
                  style: const TextStyle(fontSize: 12, color: BillingColors.soft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // RENOUVELLEMENT MANUEL
  // -------------------------------------------------------------------------

  Widget _buildManualRenewalNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: BillingColors.pendingBg,
        border: Border.all(color: BillingColors.gold.withValues(alpha: 0.3)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.event_repeat_outlined, color: BillingColors.pending),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Renouvellement manuel : votre abonnement ne sera pas '
              'automatiquement débité à l’échéance. Vous pourrez renouveler '
              'depuis votre espace de facturation (grâce de 7 jours).',
              style: TextStyle(fontSize: 12, color: BillingColors.pending),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // CONDITIONS
  // -------------------------------------------------------------------------

  Widget _buildTermsAndConditions() {
    return CheckboxListTile(
      value: _acceptTerms,
      onChanged: (value) => setState(() => _acceptTerms = value ?? false),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: const Text(
        'J’accepte les conditions de facturation et les conditions '
        'applicables à mon abonnement.',
        style: TextStyle(fontSize: 13),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // MESSAGES
  // -------------------------------------------------------------------------

  Widget _buildMessage(String message, {required bool isError}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? BillingColors.dangerBg : BillingColors.infoBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (isError ? BillingColors.danger : BillingColors.info)
              .withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            color: isError ? BillingColors.danger : BillingColors.info,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                color: isError ? BillingColors.danger : BillingColors.info,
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

  Widget _buildSubmitButton(BillingState state) {
    final blocked = _isSubmitting ||
        _loadingData ||
        (_isInvoiceMode && !_invoicePayable);

    return SizedBox(
      height: 56,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: BillingColors.deepBlue,
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: blocked ? null : _submitPayment,
        child: _isSubmitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline),
                  SizedBox(width: 10),
                  Text(
                    'Continuer vers le paiement',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // FOOTER SÉCURITÉ
  // -------------------------------------------------------------------------

  Widget _buildSecurityFooter() {
    return const Column(
      children: [
        Icon(Icons.verified_user_outlined,
            color: BillingColors.soft, size: 22),
        SizedBox(height: 8),
        Text(
          'Paiement sécurisé · Vérification serveur · '
          'Aucune clé secrète stockée dans l’application',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: BillingColors.soft),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(subtitle,
            style: const TextStyle(fontSize: 12, color: BillingColors.soft)),
        const SizedBox(height: 14),
        child,
      ],
    );
  }
}
