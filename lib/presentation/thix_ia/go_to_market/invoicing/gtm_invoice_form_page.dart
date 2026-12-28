// lib/presentation/thix_ia/go_to_market/invoicing/gtm_invoice_form_page.dart
// SONA S.I — Go to Market · Facturation (formulaire connecté aux paramètres)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../gtm_core.dart';
import 'gtm_invoice_models.dart';
import 'gtm_invoice_providers.dart';
import 'gtm_invoice_settings_page.dart';
import 'gtm_invoice_tax_calculator.dart';
import 'gtm_tax_settings.dart';
import 'gtm_tax_settings_provider.dart';

class GtmInvoiceFormPage extends ConsumerStatefulWidget {
  const GtmInvoiceFormPage({
    super.key,
    required this.shopId,
    required this.currency,
    required this.documentType,
    this.existing,
  });

  final String shopId;
  final String currency;
  final GtmDocumentType documentType;
  final GtmInvoice? existing;

  @override
  ConsumerState<GtmInvoiceFormPage> createState() => _GtmInvoiceFormPageState();
}

class _GtmInvoiceFormPageState extends ConsumerState<GtmInvoiceFormPage> {
  static const _primary = Color(0xFF5140A8);
  static const _ink = Color(0xFF251F35);
  static const _muted = Color(0xFF817B91);
  static const _background = Color(0xFFF8F7FC);
  static const _line = Color(0xFFEDEAF4);
  static const _mint = Color(0xFF16865C);
  static const _amber = Color(0xFFCA8731);
  static const _coral = Color(0xFFB83A46);
  static const _blue = Color(0xFF4776B8);

  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _termsController = TextEditingController();

  final List<_DraftLine> _lines = [];
  final _manualNameController = TextEditingController();
  final _manualPhoneController = TextEditingController();
  final _manualEmailController = TextEditingController();

  String? _customerId;
  bool _manualCustomer = false;
  DateTime _issueDate = DateTime.now();
  DateTime? _dueDate;
  bool _saving = false;
  String _previewNumber = '';
  String? _selectedTermsPreset;

  // ✅ Paramètres boutique + fiscalité (défauts appliqués aux nouveaux documents).
  GtmDocumentSettings? _settings;
  GtmTaxSettings? _taxSettings;
  double _defaultTaxPercent = 0;

  bool get _isEdit => widget.existing != null;
  GtmDocumentType get _type => widget.existing?.type ?? widget.documentType;
  bool get _isInvoice => _type == GtmDocumentType.invoice;
  bool get _isQuote => _type == GtmDocumentType.quote;
  bool get _isReceipt => _type == GtmDocumentType.receipt;

  String get _docLabel => switch (_type) {
        GtmDocumentType.invoice => 'Facture',
        GtmDocumentType.quote => 'Devis',
        GtmDocumentType.receipt => 'Reçu',
      };

  String get _title {
    if (_isEdit) return 'Modifier ${_docLabel.toLowerCase()}';
    return switch (_type) {
      GtmDocumentType.invoice => 'Nouvelle facture',
      GtmDocumentType.quote => 'Nouveau devis',
      GtmDocumentType.receipt => 'Nouveau reçu',
    };
  }

  /// ✅ Préfixe issu des paramètres boutique (sinon défaut historique).
  String get _numberPrefix {
    final s = _settings;
    if (s != null) {
      final p = switch (_type) {
        GtmDocumentType.invoice => s.invoicePrefix,
        GtmDocumentType.quote => s.quotePrefix,
        GtmDocumentType.receipt => s.receiptPrefix,
      };
      if (p.trim().isNotEmpty) return p.trim().toUpperCase();
    }
    return switch (_type) {
      GtmDocumentType.invoice => 'FAC',
      GtmDocumentType.quote => 'DEV',
      GtmDocumentType.receipt => 'REC',
    };
  }

  String get _taxHint {
    final t = _taxSettings;
    if (t != null && t.enabled) {
      return 'Taxe par défaut : ${t.taxName} ${t.taxRate.toStringAsFixed(2)} % '
          '(${gtmTaxPresetFor(t.countryCode).label}). Modifiable ligne par ligne.';
    }
    return 'Les taux de taxe doivent être définis selon les règles applicables à votre entreprise et à votre pays.';
  }

  @override
  void initState() {
    super.initState();

    if (_isEdit) {
      final e = widget.existing!;
      _previewNumber = e.number;
      _customerId = e.customerId;
      _issueDate = e.issueDate ?? DateTime.now();
      _dueDate = e.dueDate;
      _notesController.text = e.notes ?? '';
      _termsController.text = e.terms ?? '';

      if (e.items.isNotEmpty) {
        for (final it in e.items) {
          _lines.add(_DraftLine.fromItem(it));
        }
      } else {
        _lines.add(_DraftLine());
      }

      if (e.customerId == null && e.customerName.isNotEmpty) {
        _manualCustomer = true;
        _manualNameController.text = e.customerName;
        _manualPhoneController.text = e.customerPhone;
        _manualEmailController.text = e.customerEmail;
      }
    } else {
      _lines.add(_DraftLine());
      _dueDate = DateTime.now().add(const Duration(days: 7));
      _loadDefaults();
      _computeNextNumber().then((n) {
        if (mounted) setState(() => _previewNumber = n);
      });
    }
  }

  /// ✅ Applique délai, notes, conditions, taxe par défaut et préfixes.
  Future<void> _loadDefaults() async {
    try {
      final settings =
          await ref.read(gtmDocumentSettingsProvider(widget.shopId).future);
      final tax =
          await ref.read(gtmTaxSettingsProvider(widget.shopId).future);
      if (!mounted || _isEdit) return;

      setState(() {
        _settings = settings;
        _taxSettings = tax;
        _defaultTaxPercent =
            tax.enabled ? tax.taxRate : (settings?.defaultTaxPercent ?? 0);

        final dueDays = settings?.defaultDueDays ?? 15;
        _dueDate = _issueDate.add(Duration(days: dueDays));

        if (_notesController.text.isEmpty) {
          _notesController.text = settings?.defaultNotes ?? '';
        }
        if (_termsController.text.isEmpty) {
          _termsController.text = settings?.defaultTerms ?? '';
        }
        for (final l in _lines) {
          if (_number(l.taxController.text) == 0 && _defaultTaxPercent > 0) {
            l.taxController.text = _formatRate(_defaultTaxPercent);
          }
        }
      });

      final n = await _computeNextNumber();
      if (mounted) setState(() => _previewNumber = n);
    } catch (_) {
      // Paramètres indisponibles : on conserve les défauts historiques.
    }
  }

  String _formatRate(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _notesController.dispose();
    _termsController.dispose();
    _manualNameController.dispose();
    _manualPhoneController.dispose();
    _manualEmailController.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════
  // HELPERS
  // ═════════════════════════════════════════════════════════════
  double _number(String v) =>
      double.tryParse(v.trim().replaceAll(',', '.')) ?? 0;

  double _numberValue(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  double get _subtotal =>
      _lines.fold(0, (sum, l) => sum + l.subtotal);

  double get _discount =>
      _lines.fold(0, (sum, l) => sum + l.discount);

  double get _tax => _lines.fold(0, (sum, l) => sum + l.tax);

  double get _total => _lines.fold(0, (sum, l) => sum + l.total);

  String _money(double v) => '${v.toStringAsFixed(2)} ${widget.currency}';

  String _dateLabel(DateTime? d) {
    if (d == null) return 'Non définie';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  /// ✅ Numérotation déléguée au repository (RPC + préfixe personnalisé).
  Future<String> _computeNextNumber() async {
    final repo = ref.read(gtmInvoiceRepositoryProvider);
    return repo.nextNumber(widget.shopId, _type, prefix: _numberPrefix);
  }

  void _message(String v, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(v),
      backgroundColor: error ? _coral : _primary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ═════════════════════════════════════════════════════════════
  // CUSTOMER
  // ═════════════════════════════════════════════════════════════
  Future<void> _quickCreateCustomer() async {
    final v = await gtmForm(
      context,
      'Nouveau client',
      [
        GtmField('name', 'Nom complet *'),
        GtmField('phone', 'Téléphone *', fieldType: GtmFieldType.phone),
        GtmField('email', 'Email', fieldType: GtmFieldType.email, required: false),
      ],
    );
    if (v == null) return;

    final phone = v['phone']!.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) {
      _message('Numéro invalide', error: true);
      return;
    }

    try {
      final inserted = await gtmDb
          .from('gtm_customers')
          .insert({
            'shop_id': widget.shopId,
            'name': v['name']!.trim(),
            'phone': phone,
            'email': v['email']?.trim() ?? '',
          })
          .select()
          .single();

      ref.invalidate(gtmCustomersProvider(widget.shopId));
      setState(() {
        _customerId = inserted['id']?.toString();
        _manualCustomer = false;
      });
      _message('Client créé');
    } catch (e) {
      _message('Erreur : $e', error: true);
    }
  }

  // ═════════════════════════════════════════════════════════════
  // PRODUCT
  // ═════════════════════════════════════════════════════════════
  Future<void> _quickCreateProduct(_DraftLine line) async {
    final v = await gtmForm(
      context,
      'Nouveau produit / service',
      [
        GtmField('name', 'Nom *'),
        GtmField('description', 'Description', lines: 2, required: false),
        GtmField('price', 'Prix unitaire *', fieldType: GtmFieldType.number),
      ],
    );
    if (v == null) return;

    final price = _number(v['price'] ?? '0');
    if (price <= 0) {
      _message('Prix invalide', error: true);
      return;
    }

    try {
      final inserted = await gtmDb
          .from('gtm_products')
          .insert({
            'shop_id': widget.shopId,
            'name': v['name']!.trim(),
            'description': v['description']?.trim() ?? '',
            'price': price,
            'active': true,
          })
          .select()
          .single();

      ref.invalidate(gtmProductsProvider(widget.shopId));
      setState(() {
        line.productId = inserted['id']?.toString();
        line.descriptionController.text = inserted['name']?.toString() ?? '';
        line.priceController.text = price.toStringAsFixed(2);
      });
      _message('Produit créé');
    } catch (e) {
      _message('Erreur : $e', error: true);
    }
  }

  void _selectProduct(_DraftLine line, String? productId, List<Row_> products) {
    if (productId == null || productId.isEmpty) {
      setState(() => line.productId = null);
      return;
    }

    final p = products.firstWhere(
      (item) => item['id']?.toString() == productId,
      orElse: () => <String, dynamic>{},
    );
    if (p.isEmpty) return;

    setState(() {
      line.productId = productId;
      line.descriptionController.text = p['name']?.toString() ?? '';
      line.priceController.text = _numberValue(p['price']).toStringAsFixed(2);
    });
  }

  // ═════════════════════════════════════════════════════════════
  // LINES
  // ═════════════════════════════════════════════════════════════
  void _addLine() {
    setState(() {
      final line = _DraftLine();
      if (_defaultTaxPercent > 0) {
        line.taxController.text = _formatRate(_defaultTaxPercent);
      }
      _lines.add(line);
    });
  }

  void _duplicateLine(int index) {
    setState(() {
      final src = _lines[index];
      final copy = _DraftLine();
      copy.descriptionController.text = src.descriptionController.text;
      copy.quantityController.text = src.quantityController.text;
      copy.priceController.text = src.priceController.text;
      copy.discountController.text = src.discountController.text;
      copy.taxController.text = src.taxController.text;
      copy.productId = src.productId;
      _lines.insert(index + 1, copy);
    });
  }

  void _removeLine(int index) {
    if (_lines.length == 1) {
      setState(() {
        _lines[0].descriptionController.clear();
        _lines[0].quantityController.text = '1';
        _lines[0].priceController.text = '0';
        _lines[0].discountController.text = '0';
        _lines[0].taxController.text =
            _defaultTaxPercent > 0 ? _formatRate(_defaultTaxPercent) : '0';
        _lines[0].productId = null;
      });
      return;
    }
    setState(() {
      _lines[index].dispose();
      _lines.removeAt(index);
    });
  }

  void _moveLine(int from, int to) {
    if (to < 0 || to >= _lines.length) return;
    setState(() {
      final item = _lines.removeAt(from);
      _lines.insert(to, item);
    });
  }

  // ═════════════════════════════════════════════════════════════
  // DATES + TERMS
  // ═════════════════════════════════════════════════════════════
  Future<void> _pickDate({required bool dueDate}) async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: dueDate ? (_dueDate ?? _issueDate) : _issueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 15),
    );
    if (selected == null || !mounted) return;

    setState(() {
      if (dueDate) {
        _dueDate = selected;
      } else {
        _issueDate = selected;
      }
    });
  }

  void _applyPaymentTerms(int days) {
    setState(() {
      _dueDate = _issueDate.add(Duration(days: days));
    });
  }

  // ═════════════════════════════════════════════════════════════
  // SAVE
  // ═════════════════════════════════════════════════════════════
  Future<void> _save({bool markSent = false}) async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) return;

    final validLines = <GtmInvoiceItem>[];
    for (final line in _lines) {
      final description = line.descriptionController.text.trim();
      final quantity = _number(line.quantityController.text);
      final price = _number(line.priceController.text);
      final discount = _number(line.discountController.text);
      final tax = _number(line.taxController.text);

      if (description.isEmpty || quantity <= 0 || price < 0) continue;

      if (discount < 0 || discount > 100 || tax < 0 || tax > 100) {
        _message('Vérifiez les pourcentages de remise et de taxe.', error: true);
        return;
      }

      validLines.add(GtmInvoiceItem(
        description: description,
        productId: line.productId,
        quantity: quantity,
        unitPrice: price,
        discountPercent: discount,
        taxPercent: tax,
      ));
    }

    if (validLines.isEmpty) {
      _message('Ajoutez au moins un produit ou service valide.', error: true);
      return;
    }

    // Client
    String customerName = '';
    String customerPhone = '';
    String customerEmail = '';
    String? cid = _customerId;

    if (_manualCustomer) {
      cid = null;
      customerName = _manualNameController.text.trim();
      customerPhone = _manualPhoneController.text.trim();
      customerEmail = _manualEmailController.text.trim();
    } else if (_customerId != null) {
      final customersAsync = ref.read(gtmCustomersProvider(widget.shopId));
      customersAsync.whenData((rows) {
        final c = rows.where((r) => r['id']?.toString() == _customerId);
        if (c.isNotEmpty) {
          final s = c.first;
          customerName = s['name']?.toString() ?? '';
          customerPhone = s['phone']?.toString() ?? '';
          customerEmail = s['email']?.toString() ?? '';
        }
      });
    }

    // ✅ Calculs arrondis via le calculateur fiscal (identiques au live).
    final calcs = [
      for (final i in validLines)
        GtmInvoiceTaxCalculator.calculateLine(
          unitPrice: i.unitPrice,
          quantity: i.quantity,
          discountPercent: i.discountPercent,
          taxRate: i.taxPercent,
        ),
    ];
    final totals = GtmInvoiceTaxCalculator.calculateTotal(calcs);
    final subtotal = totals.subtotal;
    final discount = totals.discountTotal;
    final tax = totals.taxTotal;
    final total = totals.grandTotal;

    final number = _isEdit
        ? widget.existing!.number
        : (_previewNumber.isNotEmpty
            ? _previewNumber
            : await _computeNextNumber());

    final status = _isEdit ? widget.existing!.status : GtmInvoiceStatus.draft;

    final doc = GtmInvoice(
      id: _isEdit ? widget.existing!.id : '',
      shopId: widget.shopId,
      number: number,
      type: _type,
      status: status,
      items: validLines,
      currency: widget.currency,
      customerId: cid,
      customerName: customerName,
      customerPhone: customerPhone,
      customerEmail: customerEmail,
      issueDate: _issueDate,
      dueDate: _dueDate,
      notes: _notesController.text.trim(),
      terms: _termsController.text.trim(),
      subtotal: subtotal,
      discountAmount: discount,
      taxAmount: tax,
      total: total,
      amountPaid: _isEdit ? widget.existing!.amountPaid : 0,
      createdAt: _isEdit ? widget.existing!.createdAt : DateTime.now(),
    );

    setState(() => _saving = true);

    try {
      final controller = ref.read(gtmInvoiceActionsProvider.notifier);
      GtmInvoice saved;
      if (_isEdit) {
        saved = await controller.updateInvoice(doc);
      } else {
        saved = await controller.create(doc);
      }

      // ✅ Passage par le controller (invalidations cohérentes).
      if (markSent && (_isInvoice || _isQuote) &&
          saved.status == GtmInvoiceStatus.draft) {
        await controller.markSent(
          invoiceId: saved.id,
          shopId: widget.shopId,
        );
      }

      ref.invalidate(gtmDocumentsProvider(widget.shopId));
      ref.invalidate(gtmInvoicesProvider(widget.shopId));
      ref.invalidate(gtmQuotesProvider(widget.shopId));
      ref.invalidate(gtmReceiptsProvider(widget.shopId));

      if (!mounted) return;
      _message(markSent ? 'Enregistré et envoyé' : 'Enregistré');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _message('Erreur : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    if (_lines.length == 1 &&
        _lines.first.descriptionController.text.isEmpty &&
        _customerId == null &&
        _manualNameController.text.isEmpty &&
        _notesController.text.isEmpty &&
        _termsController.text.isEmpty) {
      return true;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Abandonner ?'),
        content: const Text('Les modifications non enregistrées seront perdues.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer l\'édition'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Abandonner',
                style: TextStyle(color: _coral, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  // ═════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(gtmCustomersProvider(widget.shopId));
    final products = ref.watch(gtmProductsProvider(widget.shopId));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          elevation: 0,
          title: Text(_title,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (!_isEdit) _numberBadge(),
            const SizedBox(width: 8),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 140),
            children: [
              _sectionTitle('Informations générales'),
              const SizedBox(height: 12),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _customerBlock(customers),
                    const SizedBox(height: 16),
                    _dateTile(
                      'Date du document',
                      _dateLabel(_issueDate),
                      () => _pickDate(dueDate: false),
                    ),
                    if (_isInvoice || _isQuote) ...[
                      const Divider(height: 22),
                      _dateTile(
                        'Date limite de paiement',
                        _dateLabel(_dueDate),
                        () => _pickDate(dueDate: true),
                      ),
                      const SizedBox(height: 10),
                      _paymentTermsChips(),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(child: _sectionTitle('Produits et services')),
                  TextButton.icon(
                    onPressed: _addLine,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Ajouter'),
                    style: TextButton.styleFrom(foregroundColor: _primary),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              products.when(
                loading: () => const LinearProgressIndicator(color: _primary),
                error: (e, _) => _card(
                  child: Text('Erreur produits : $e',
                      style: const TextStyle(color: _coral)),
                ),
                data: (rows) => Column(
                  children: List.generate(
                    _lines.length,
                    (i) => _lineEditor(i, rows),
                  ),
                ),
              ),

              const SizedBox(height: 12),
              _sectionTitle('Récapitulatif'),
              const SizedBox(height: 12),
              _card(
                child: Column(
                  children: [
                    _totalRow('Sous-total', _money(_subtotal)),
                    const SizedBox(height: 9),
                    _totalRow('Remises', '- ${_money(_discount)}'),
                    const SizedBox(height: 9),
                    _totalRow('Taxes', _money(_tax)),
                    const Divider(height: 24),
                    _totalRow('TOTAL', _money(_total), bold: true),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              _sectionTitle('Notes et conditions'),
              const SizedBox(height: 12),
              _card(
                child: Column(
                  children: [
                    _notesPresetChips(),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 3,
                      decoration: _decoration('Notes à afficher sur le document'),
                    ),
                    const SizedBox(height: 12),
                    _termsPresetChips(),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _termsController,
                      maxLines: 3,
                      decoration: _decoration('Conditions de paiement ou de vente'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _taxHint,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total',
                        style: TextStyle(
                          color: _muted,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      _money(_total),
                      style: const TextStyle(
                        color: _primary,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (!_isReceipt)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _saving ? null : () => _save(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _primary,
                            side: const BorderSide(color: _primary),
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(
                            _isEdit
                                ? 'Enregistrer'
                                : 'Brouillon',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    if (!_isReceipt) const SizedBox(width: 10),
                    Expanded(
                      flex: _isReceipt ? 1 : 2,
                      child: FilledButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _save(markSent: !_isReceipt),
                        style: FilledButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Icon(
                                _isReceipt
                                    ? Icons.save_rounded
                                    : (_isEdit
                                        ? Icons.check_rounded
                                        : Icons.send_rounded),
                                size: 18,
                              ),
                        label: Text(
                          _saving
                              ? 'Enregistrement...'
                              : (_isReceipt
                                  ? (_isEdit ? 'Enregistrer' : 'Créer le reçu')
                                  : (_isEdit
                                      ? 'Enregistrer'
                                      : 'Enregistrer & envoyer')),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // UI · NUMBER BADGE
  // ═════════════════════════════════════════════════════════════
  Widget _numberBadge() {
    if (_previewNumber.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Center(
          child: Text('N° auto',
              style: TextStyle(
                fontSize: 11,
                color: _muted,
                fontWeight: FontWeight.w700,
              )),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            _previewNumber,
            style: const TextStyle(
              fontSize: 11,
              color: _primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // UI · CUSTOMER BLOCK
  // ═════════════════════════════════════════════════════════════
  Widget _customerBlock(AsyncValue<List<Row_>> customers) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Client',
                style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton.icon(
              onPressed: _manualCustomer
                  ? () => setState(() => _manualCustomer = false)
                  : () => setState(() => _manualCustomer = true),
              icon: Icon(
                _manualCustomer
                    ? Icons.list_alt_rounded
                    : Icons.edit_note_rounded,
                size: 16,
                color: _primary,
              ),
              label: Text(
                _manualCustomer ? 'Choisir dans la liste' : 'Saisie manuelle',
                style: TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        if (_manualCustomer) ...[
          TextFormField(
            controller: _manualNameController,
            decoration: _decoration('Nom du client'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _manualPhoneController,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s\-()]')),
            ],
            decoration: _decoration('Téléphone'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _manualEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: _decoration('Email (optionnel)'),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: customers.when(
                  loading: () => const LinearProgressIndicator(color: _primary),
                  error: (e, _) => Text(
                    'Erreur : $e',
                    style: const TextStyle(color: _coral, fontSize: 12),
                  ),
                  data: (rows) {
                    final available = rows
                        .where((r) => r['id'] != null)
                        .toList();
                    final selectedExists = available
                        .any((r) => r['id'].toString() == _customerId);

                    return DropdownButtonFormField<String>(
                      value: selectedExists ? _customerId : null,
                      isExpanded: true,
                      decoration: _decoration('Sélectionner un client'),
                      items: available.map((r) {
                        final id = r['id'].toString();
                        final name = r['name']?.toString() ?? 'Client';
                        return DropdownMenuItem(
                          value: id,
                          child: Text(name, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (v) => setState(() => _customerId = v),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Créer un client',
                child: InkWell(
                  onTap: _quickCreateCustomer,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.person_add_alt_1_rounded,
                        size: 20, color: _primary),
                  ),
                ),
              ),
            ],
          ),
          if (_customerId != null) _customerPreview(customers),
        ],
      ],
    );
  }

  Widget _customerPreview(AsyncValue<List<Row_>> customers) {
    final c = customers.valueOrNull?.firstWhere(
      (r) => r['id']?.toString() == _customerId,
      orElse: () => <String, dynamic>{},
    );
    if (c == null || c.isEmpty) return const SizedBox.shrink();

    final name = c['name']?.toString() ?? '';
    final phone = c['phone']?.toString() ?? '';
    final email = c['email']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                color: _primary,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: _ink)),
                if (phone.isNotEmpty || email.isNotEmpty)
                  Text(
                    [if (phone.isNotEmpty) phone, if (email.isNotEmpty) email]
                        .join(' · '),
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // UI · PAYMENT TERMS
  // ═════════════════════════════════════════════════════════════
  Widget _paymentTermsChips() {
    final presets = [
      ('À réception', 0),
      ('7 jours', 7),
      ('15 jours', 15),
      ('30 jours', 30),
      ('60 jours', 60),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          const Text('Échéance :',
              style: TextStyle(
                  fontSize: 11.5, color: _muted, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          for (final p in presets)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                onTap: () => _applyPaymentTerms(p.$2),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _primary.withValues(alpha: 0.20)),
                  ),
                  child: Text(
                    p.$1,
                    style: const TextStyle(
                      fontSize: 11,
                      color: _primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // UI · PRESETS NOTES / TERMS
  // ═════════════════════════════════════════════════════════════
  Widget _notesPresetChips() {
    const presets = [
      'Merci pour votre confiance.',
      'Livraison sous 48h.',
      'Paiement à réception.',
    ];
    return _presetRow(presets, (t) => setState(() => _notesController.text = t));
  }

  Widget _termsPresetChips() {
    const presets = [
      'Paiement à 30 jours fin de mois.',
      '50% à la commande, 50% à la livraison.',
      'Escompte 2% pour paiement comptant.',
    ];
    return _presetRow(
        presets, (t) => setState(() => _termsController.text = t));
  }

  Widget _presetRow(List<String> presets, ValueChanged<String> onTap) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final p in presets)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                onTap: () => onTap(p),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _line),
                  ),
                  child: Text(
                    p,
                    style: const TextStyle(
                      fontSize: 11,
                      color: _ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // UI · LINE EDITOR
  // ═════════════════════════════════════════════════════════════
  Widget _lineEditor(int index, List<Row_> products) {
    final line = _lines[index];
    final selectedExists = products
        .any((p) => p['id']?.toString() == line.productId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: _primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ligne ${index + 1}',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Monter',
                onPressed: index == 0 ? null : () => _moveLine(index, index - 1),
                icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Descendre',
                onPressed: index == _lines.length - 1
                    ? null
                    : () => _moveLine(index, index + 1),
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Dupliquer',
                onPressed: () => _duplicateLine(index),
                icon: const Icon(Icons.copy_rounded, size: 17),
                color: _primary,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Supprimer',
                onPressed: () => _removeLine(index),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                color: _coral,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),

          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedExists ? line.productId : null,
                  isExpanded: true,
                  decoration: _decoration('Produit (facultatif)'),
                  items: products
                      .where((p) => p['id'] != null)
                      .map((p) => DropdownMenuItem<String>(
                            value: p['id'].toString(),
                            child: Text(
                              p['name']?.toString() ?? 'Produit',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) => _selectProduct(line, v, products),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Créer un produit',
                child: InkWell(
                  onTap: () => _quickCreateProduct(line),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.inventory_2_outlined,
                        size: 18, color: _primary),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          TextFormField(
            controller: line.descriptionController,
            decoration: _decoration('Description du produit ou service'),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Description obligatoire';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _numericField(
                  controller: line.quantityController,
                  label: 'Quantité',
                  onChanged: () => setState(() {}),
                  allowZero: false,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _numericField(
                  controller: line.priceController,
                  label: 'Prix unitaire',
                  onChanged: () => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _numericField(
                  controller: line.discountController,
                  label: 'Remise (%)',
                  onChanged: () => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _numericField(
                  controller: line.taxController,
                  label: 'Taxe (%)',
                  onChanged: () => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Total ligne : ${_money(line.total)}',
              style: const TextStyle(
                color: _primary,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numericField({
    required TextEditingController controller,
    required String label,
    required VoidCallback onChanged,
    bool allowZero = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _decoration(label),
      onChanged: (_) => onChanged(),
      validator: (v) {
        final n = _number(v ?? '');
        if (v == null || v.trim().isEmpty) return 'Obligatoire';
        if (allowZero ? n < 0 : n <= 0) {
          return allowZero ? 'Invalide' : '> 0 requis';
        }
        return null;
      },
    );
  }

  // ═════════════════════════════════════════════════════════════
  // UI · HELPERS
  // ═════════════════════════════════════════════════════════════
  Widget _sectionTitle(String t) => Text(
        t,
        style: const TextStyle(
          color: _ink,
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _line),
        ),
        child: child,
      );

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _muted, fontSize: 12),
        filled: true,
        fillColor: _background,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primary),
        ),
      );

  Widget _dateTile(String label, String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_outlined, color: _primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(color: _muted, fontSize: 11)),
                  const SizedBox(height: 3),
                  Text(value,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                      )),
                ],
              ),
            ),
            const Icon(Icons.edit_calendar_outlined, color: _muted, size: 19),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool bold = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: bold ? _ink : _muted,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: bold ? _primary : _ink,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            fontSize: bold ? 18 : 13,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// DRAFT LINE · calculs arrondis via GtmInvoiceTaxCalculator
// ═══════════════════════════════════════════════════════════════
class _DraftLine {
  _DraftLine()
      : descriptionController = TextEditingController(),
        quantityController = TextEditingController(text: '1'),
        priceController = TextEditingController(text: '0'),
        discountController = TextEditingController(text: '0'),
        taxController = TextEditingController(text: '0');

  factory _DraftLine.fromItem(GtmInvoiceItem item) {
    final line = _DraftLine();
    line.descriptionController.text = item.description;
    line.quantityController.text = item.quantity.toString();
    line.priceController.text = item.unitPrice.toString();
    line.discountController.text = item.discountPercent.toString();
    line.taxController.text = item.taxPercent.toString();
    line.productId = item.productId;
    return line;
  }

  final TextEditingController descriptionController;
  final TextEditingController quantityController;
  final TextEditingController priceController;
  final TextEditingController discountController;
  final TextEditingController taxController;

  String? productId;

  double _number(String v) =>
      double.tryParse(v.trim().replaceAll(',', '.')) ?? 0;

  GtmTaxLineCalculation get _calc => GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: _number(priceController.text),
        quantity: _number(quantityController.text),
        discountPercent: _number(discountController.text),
        taxRate: _number(taxController.text),
      );

  double get subtotal => _calc.grossAmount;

  double get discount => _calc.discountAmount;

  double get tax => _calc.taxAmount;

  double get total => _calc.totalAmount;

  void dispose() {
    descriptionController.dispose();
    quantityController.dispose();
    priceController.dispose();
    discountController.dispose();
    taxController.dispose();
  }
}
