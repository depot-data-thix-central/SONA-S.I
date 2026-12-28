
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_accounts_center_page.dart
// SONA S.I — Go to Market · Finance Accounts Center
// Centre des comptes, trésorerie, mouvements et transferts.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';

class GtmFinanceAccountsCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceAccountsCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceAccountsCenterPage> createState() =>
      _GtmFinanceAccountsCenterPageState();
}

class _GtmFinanceAccountsCenterPageState
    extends ConsumerState<GtmFinanceAccountsCenterPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _transactions = [];

  String _accountFilter = 'all';
  String _transactionFilter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String get _shopId {
    final shop = ref.read(gtmShopProvider).valueOrNull;
    return (shop?['id'] ?? '').toString();
  }

  Future<void> _loadData() async {
    final shopId = _shopId;

    if (shopId.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Aucune boutique active.';
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        gtmDb
            .from('gtm_financial_accounts')
            .select()
            .eq('shop_id', shopId)
            .order('created_at', ascending: false),
        gtmDb
            .from('gtm_financial_transactions')
            .select()
            .eq('shop_id', shopId)
            .order('transaction_date', ascending: false)
            .limit(200),
      ]);

      if (!mounted) return;

      setState(() {
        _accounts = List<Map<String, dynamic>>.from(results[0]);
        _transactions = List<Map<String, dynamic>>.from(results[1]);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _money(dynamic value, String currency) {
    return '${gtmMoney(value, currency)}';
  }

  double get _totalBalance {
    return _accounts
        .where((a) => a['is_active'] != false)
        .fold<double>(
          0,
          (sum, a) => sum + _number(a['current_balance']),
        );
  }

  int get _pendingCount {
    return _transactions.where((t) => t['status'] == 'pending').length;
  }

  int get _activeAccounts {
    return _accounts.where((a) => a['is_active'] != false).length;
  }

  List<Map<String, dynamic>> get _visibleAccounts {
    return _accounts.where((account) {
      final type = (account['account_type'] ?? 'other').toString();
      final name = (account['name'] ?? '').toString().toLowerCase();
      final matchesFilter =
          _accountFilter == 'all' || type == _accountFilter;
      final matchesSearch =
          _search.isEmpty || name.contains(_search.toLowerCase());
      return matchesFilter && matchesSearch;
    }).toList();
  }

  List<Map<String, dynamic>> get _visibleTransactions {
    return _transactions.where((transaction) {
      final status = (transaction['status'] ?? '').toString();
      final type = (transaction['transaction_type'] ?? '').toString();
      final description =
          (transaction['description'] ?? '').toString().toLowerCase();

      final matchesFilter = switch (_transactionFilter) {
        'pending' => status == 'pending',
        'posted' => status == 'posted',
        'income' => type == 'income',
        'expense' => type == 'expense',
        'transfer' => type == 'transfer',
        _ => true,
      };

      final matchesSearch =
          _search.isEmpty || description.contains(_search.toLowerCase());

      return matchesFilter && matchesSearch;
    }).toList();
  }

  String _accountName(String? id) {
    if (id == null) return 'Compte inconnu';

    final account = _accounts.cast<Map<String, dynamic>?>().firstWhere(
          (a) => a?['id']?.toString() == id,
          orElse: () => null,
        );

    return (account?['name'] ?? 'Compte inconnu').toString();
  }

  Future<void> _createAccount() async {
    final nameController = TextEditingController();
    final numberController = TextEditingController();
    final institutionController = TextEditingController();
    final balanceController = TextEditingController(text: '0');
    final descriptionController = TextEditingController();

    String type = 'cash';
    String currency = 'USD';
    String icon = 'account_balance_wallet';
    bool isDefault = false;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _sheetHandle(),
                    const SizedBox(height: 18),
                    const Text(
                      'Nouveau compte financier',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _field(nameController, 'Nom du compte'),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: type,
                      decoration: const InputDecoration(
                        labelText: 'Type de compte',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'cash',
                          child: Text('Caisse'),
                        ),
                        DropdownMenuItem(
                          value: 'bank',
                          child: Text('Compte bancaire'),
                        ),
                        DropdownMenuItem(
                          value: 'mobile_money',
                          child: Text('Mobile Money'),
                        ),
                        DropdownMenuItem(
                          value: 'card',
                          child: Text('Carte'),
                        ),
                        DropdownMenuItem(
                          value: 'other',
                          child: Text('Autre'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => type = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: currency,
                      decoration: const InputDecoration(
                        labelText: 'Devise',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'USD',
                          child: Text('USD'),
                        ),
                        DropdownMenuItem(
                          value: 'CDF',
                          child: Text('CDF'),
                        ),
                        DropdownMenuItem(
                          value: 'TZS',
                          child: Text('TZS'),
                        ),
                        DropdownMenuItem(
                          value: 'KES',
                          child: Text('KES'),
                        ),
                        DropdownMenuItem(
                          value: 'RWF',
                          child: Text('RWF'),
                        ),
                        DropdownMenuItem(
                          value: 'EUR',
                          child: Text('EUR'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setModalState(() => currency = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    _field(
                      balanceController,
                      'Solde initial',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _field(numberController, 'Numéro du compte (facultatif)'),
                    const SizedBox(height: 12),
                    _field(institutionController, 'Banque / opérateur'),
                    const SizedBox(height: 12),
                    _field(descriptionController, 'Description'),
                    CheckboxListTile(
                      value: isDefault,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Définir comme compte principal'),
                      onChanged: (v) {
                        setModalState(() => isDefault = v ?? false);
                      },
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.pop(context, true),
                        child: const Text('Créer le compte'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    if (nameController.text.trim().isEmpty) {
      gtmToast(context, 'Le nom du compte est obligatoire.');
      return;
    }

    final openingBalance =
        double.tryParse(balanceController.text.trim()) ?? 0;

    if (openingBalance < 0) {
      gtmToast(context, 'Le solde initial ne peut pas être négatif.');
      return;
    }

    await _performSave(() async {
      final userId = gtmDb.auth.currentUser?.id;
      if (userId == null) throw Exception('Session utilisateur absente.');

      if (isDefault) {
        await gtmDb
            .from('gtm_financial_accounts')
            .update({'is_default': false})
            .eq('shop_id', _shopId);
      }

      await gtmDb.from('gtm_financial_accounts').insert({
        'shop_id': _shopId,
        'owner_id': userId,
        'name': nameController.text.trim(),
        'account_type': type,
        'currency': currency,
        'account_number': _emptyToNull(numberController.text),
        'institution_name': _emptyToNull(institutionController.text),
        'opening_balance': openingBalance,
        'current_balance': openingBalance,
        'description': _emptyToNull(descriptionController.text),
        'icon': icon,
        'is_default': isDefault,
        'is_active': true,
        'include_in_cashflow': true,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    });

    nameController.dispose();
    numberController.dispose();
    institutionController.dispose();
    balanceController.dispose();
    descriptionController.dispose();
  }

  Future<void> _createTransaction({
    required String type,
  }) async {
    if (_accounts.isEmpty) {
      gtmToast(context, 'Créez d’abord un compte financier.');
      return;
    }

    final descriptionController = TextEditingController();
    final amountController = TextEditingController();

    String accountId = _accounts.first['id'].toString();
    String? relatedAccountId;
    String currency =
        (_accounts.first['currency'] ?? 'USD').toString();
    String paymentMethod = 'cash';
    DateTime date = DateTime.now();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final selectedAccount = _accounts.firstWhere(
              (a) => a['id'].toString() == accountId,
              orElse: () => _accounts.first,
            );

            currency =
                (selectedAccount['currency'] ?? 'USD').toString();

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sheetHandle(),
                    const SizedBox(height: 18),
                    Text(
                      switch (type) {
                        'income' => 'Nouvelle entrée d’argent',
                        'expense' => 'Nouvelle sortie d’argent',
                        _ => 'Transfert entre comptes',
                      },
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _field(
                      amountController,
                      'Montant',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: accountId,
                      decoration: const InputDecoration(
                        labelText: 'Compte source',
                        border: OutlineInputBorder(),
                      ),
                      items: _accounts
                          .where((a) => a['is_active'] != false)
                          .map((a) {
                        return DropdownMenuItem<String>(
                          value: a['id'].toString(),
                          child: Text(a['name'].toString()),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setModalState(() => accountId = v);
                        }
                      },
                    ),
                    if (type == 'transfer') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: relatedAccountId,
                        decoration: const InputDecoration(
                          labelText: 'Compte destinataire',
                          border: OutlineInputBorder(),
                        ),
                        items: _accounts
                            .where((a) =>
                                a['is_active'] != false &&
                                a['id'].toString() != accountId)
                            .map((a) {
                          return DropdownMenuItem<String>(
                            value: a['id'].toString(),
                            child: Text(a['name'].toString()),
                          );
                        }).toList(),
                        onChanged: (v) {
                          setModalState(() => relatedAccountId = v);
                        },
                      ),
                    ],
                    if (type != 'transfer') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: paymentMethod,
                        decoration: const InputDecoration(
                          labelText: 'Mode de paiement',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'cash',
                            child: Text('Espèces'),
                          ),
                          DropdownMenuItem(
                            value: 'bank_transfer',
                            child: Text('Virement bancaire'),
                          ),
                          DropdownMenuItem(
                            value: 'mobile_money',
                            child: Text('Mobile Money'),
                          ),
                          DropdownMenuItem(
                            value: 'card',
                            child: Text('Carte'),
                          ),
                          DropdownMenuItem(
                            value: 'cheque',
                            child: Text('Chèque'),
                          ),
                          DropdownMenuItem(
                            value: 'other',
                            child: Text('Autre'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setModalState(() => paymentMethod = v);
                          }
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    _field(descriptionController, 'Description'),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.pop(context, true),
                        child: const Text('Enregistrer le mouvement'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    final amount = double.tryParse(amountController.text.trim());

    if (amount == null || amount <= 0) {
      gtmToast(context, 'Veuillez saisir un montant valide.');
      return;
    }

    if (type == 'transfer' &&
        (relatedAccountId == null || relatedAccountId == accountId)) {
      gtmToast(context, 'Sélectionnez un compte destinataire différent.');
      return;
    }

    await _performSave(() async {
      final userId = gtmDb.auth.currentUser?.id;
      if (userId == null) throw Exception('Session utilisateur absente.');

      await gtmDb.from('gtm_financial_transactions').insert({
        'shop_id': _shopId,
        'owner_id': userId,
        'transaction_type': type,
        'flow': type == 'income'
            ? 'inflow'
            : type == 'expense'
                ? 'outflow'
                : 'internal',
        'account_id': accountId,
        'related_account_id': relatedAccountId,
        'amount': amount,
        'currency': currency,
        'transaction_date': date.toUtc().toIso8601String(),
        'description': _emptyToNull(descriptionController.text),
        'payment_method': type == 'transfer' ? null : paymentMethod,
        'status': 'pending',
        'source_type': 'manual',
        'created_by': userId,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    });

    descriptionController.dispose();
    amountController.dispose();
  }

  Future<void> _performSave(Future<void> Function() action) async {
    if (_saving) return;

    setState(() => _saving = true);

    try {
      await action();
      await _loadData();
      if (mounted) {
        gtmToast(context, 'Enregistrement effectué.');
      }
    } catch (e) {
      if (mounted) gtmError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _emptyToNull(String value) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _showAccountActions(
    Map<String, dynamic> account,
  ) async {
    final active = account['is_active'] != false;
    final isDefault = account['is_default'] == true;

    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Informations du compte'),
              subtitle: Text(
                'Dernier rapprochement : '
                '${account['last_reconciled_at'] ?? 'Non effectué'}',
              ),
            ),
            ListTile(
              leading: Icon(
                isDefault ? Icons.star : Icons.star_border,
              ),
              title: Text(
                isDefault
                    ? 'Compte principal'
                    : 'Définir comme compte principal',
              ),
              onTap: isDefault
                  ? null
                  : () async {
                      Navigator.pop(context);
                      await _performSave(() async {
                        await gtmDb
                            .from('gtm_financial_accounts')
                            .update({'is_default': false})
                            .eq('shop_id', _shopId);

                        await gtmDb
                            .from('gtm_financial_accounts')
                            .update({
                              'is_default': true,
                              'updated_at':
                                  DateTime.now().toUtc().toIso8601String(),
                            })
                            .eq('id', account['id']);
                      });
                    },
            ),
            ListTile(
              leading: Icon(
                active ? Icons.pause_circle_outline : Icons.play_circle,
              ),
              title: Text(
                active ? 'Désactiver le compte' : 'Réactiver le compte',
              ),
              onTap: () async {
                Navigator.pop(context);
                await _performSave(() async {
                  await gtmDb
                      .from('gtm_financial_accounts')
                      .update({
                        'is_active': !active,
                        'updated_at':
                            DateTime.now().toUtc().toIso8601String(),
                      })
                      .eq('id', account['id']);
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      inputFormatters: keyboard == null
          ? null
          : [
              FilteringTextInputFormatter.allow(
                RegExp(r'[0-9.]'),
              ),
            ],
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _sheetHandle() {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.grey.shade400,
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget _metric(
    String label,
    String value,
    IconData icon, {
    Color? color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gtmLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color ?? gtmIris, size: 20),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary() {
    final currency = _accounts.isNotEmpty
        ? (_accounts.first['currency'] ?? 'USD').toString()
        : 'USD';

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                gtmInk,
                gtmIris,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Trésorerie totale',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Text(
                _money(_totalBalance, currency),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Solde cumulé des comptes actifs · $currency',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _metric(
              'Comptes actifs',
              '$_activeAccounts',
              Icons.account_balance,
            ),
            const SizedBox(width: 10),
            _metric(
              'En attente',
              '$_pendingCount',
              Icons.pending_actions,
              color: gtmAmber,
            ),
          ],
        ),
      ],
    );
  }

  Widget _accountCard(Map<String, dynamic> account) {
    final currency = (account['currency'] ?? 'USD').toString();
    final balance = _number(account['current_balance']);
    final active = account['is_active'] != false;

    final typeLabel = switch (account['account_type']) {
      'cash' => 'Caisse',
      'bank' => 'Banque',
      'mobile_money' => 'Mobile Money',
      'card' => 'Carte',
      _ => 'Autre',
    };

    final icon = switch (account['account_type']) {
      'cash' => Icons.payments_outlined,
      'bank' => Icons.account_balance_outlined,
      'mobile_money' => Icons.phone_android,
      'card' => Icons.credit_card,
      _ => Icons.wallet_outlined,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: gtmIris.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: gtmIris),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        (account['name'] ?? 'Compte').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (account['is_default'] == true) ...[
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.star,
                        color: gtmAmber,
                        size: 15,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$typeLabel · ${account['institution_name'] ?? currency}',
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _money(balance, currency),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                if (!active)
                  const Text(
                    'Compte désactivé',
                    style: TextStyle(color: Colors.red, fontSize: 11),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _showAccountActions(account),
            icon: const Icon(Icons.more_vert),
          ),
        ],
      ),
    );
  }

  Widget _transactionCard(Map<String, dynamic> transaction) {
    final type =
        (transaction['transaction_type'] ?? '').toString();
    final status = (transaction['status'] ?? 'pending').toString();
    final currency = (transaction['currency'] ?? 'USD').toString();
    final amount = _number(transaction['amount']);

    final isIncome = type == 'income';
    final isTransfer = type == 'transfer';

    final icon = isIncome
        ? Icons.south_west
        : isTransfer
            ? Icons.swap_horiz
            : Icons.north_east;

    final color = isIncome
        ? gtmMint
        : isTransfer
            ? gtmIris
            : gtmCoral;

    final typeLabel = isIncome
        ? 'Entrée'
        : isTransfer
            ? 'Transfert'
            : 'Sortie';

    final statusLabel = switch (status) {
      'posted' => 'Comptabilisé',
      'reversed' => 'Contrepassé',
      'cancelled' => 'Annulé',
      _ => 'En attente',
    };

    final accountId = transaction['account_id']?.toString();
    final relatedId = transaction['related_account_id']?.toString();

    final date = DateTime.tryParse(
      (transaction['transaction_date'] ?? '').toString(),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: gtmLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: .12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (transaction['description'] ?? typeLabel).toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  isTransfer
                      ? '${_accountName(accountId)} → ${_accountName(relatedId)}'
                      : _accountName(accountId),
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${date == null ? 'Date inconnue' : '${date.day}/${date.month}/${date.year}'} · $statusLabel',
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isIncome ? '+' : isTransfer ? '' : '-'}${_money(amount, currency)}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      onChanged: (value) => setState(() => _search = value),
      decoration: InputDecoration(
        hintText: 'Rechercher...',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _accountFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip('all', 'Tous'),
          _filterChip('cash', 'Caisse'),
          _filterChip('bank', 'Banque'),
          _filterChip('mobile_money', 'Mobile Money'),
          _filterChip('card', 'Cartes'),
        ],
      ),
    );
  }

  Widget _transactionFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip('all', 'Tous', transaction: true),
          _filterChip('pending', 'En attente', transaction: true),
          _filterChip('posted', 'Comptabilisés', transaction: true),
          _filterChip('income', 'Entrées', transaction: true),
          _filterChip('expense', 'Sorties', transaction: true),
          _filterChip('transfer', 'Transferts', transaction: true),
        ],
      ),
    );
  }

  Widget _filterChip(
    String value,
    String label, {
    bool transaction = false,
  }) {
    final selected = transaction
        ? _transactionFilter == value
        : _accountFilter == value;

    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() {
            if (transaction) {
              _transactionFilter = value;
            } else {
              _accountFilter = value;
            }
          });
        },
      ),
    );
  }

  Widget _emptyState(
    String title,
    String subtitle,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 42, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accountsTab() {
    final accounts = _visibleAccounts;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _summary(),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Mes comptes',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            TextButton.icon(
              onPressed: _createAccount,
              icon: const Icon(Icons.add),
              label: const Text('Ajouter'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _searchField(),
        const SizedBox(height: 12),
        _accountFilters(),
        const SizedBox(height: 14),
        if (accounts.isEmpty)
          _emptyState(
            'Aucun compte trouvé',
            'Ajoutez une caisse, une banque ou un compte Mobile Money.',
            Icons.account_balance_wallet_outlined,
          )
        else
          ...accounts.map(_accountCard),
      ],
    );
  }

  Widget _transactionsTab() {
    final transactions = _visibleTransactions;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Mouvements financiers',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        _searchField(),
        const SizedBox(height: 12),
        _transactionFilters(),
        const SizedBox(height: 14),
        if (transactions.isEmpty)
          _emptyState(
            'Aucun mouvement',
            'Les entrées, sorties et transferts apparaîtront ici.',
            Icons.receipt_long_outlined,
          )
        else
          ...transactions.map(_transactionCard),
      ],
    );
  }

  Widget _transfersTab() {
    final transfers = _transactions
        .where((t) => t['transaction_type'] == 'transfer')
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: gtmIris.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.swap_horiz, color: gtmIris),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Un transfert déplace des fonds entre deux comptes. '
                  'Il ne constitue ni un revenu ni une dépense. '
                  'Le traitement des soldes doit être effectué '
                  'par le mécanisme serveur.',
                  style: TextStyle(fontSize: 12, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => _createTransaction(type: 'transfer'),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Nouveau transfert'),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Historique des transferts',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        if (transfers.isEmpty)
          _emptyState(
            'Aucun transfert',
            'Les transferts entre vos comptes apparaîtront ici.',
            Icons.swap_horiz,
          )
        else
          ...transfers.map(_transactionCard),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        title: const Text(
          'Comptes & Trésorerie',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Comptes'),
            Tab(text: 'Mouvements'),
            Tab(text: 'Transferts'),
          ],
        ),
      ),
      floatingActionButton: _tabs.index == 1
          ? FloatingActionButton.extended(
              onPressed: () async {
                await showModalBottomSheet<void>(
                  context: context,
                  builder: (context) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.south_west,
                            color: gtmMint,
                          ),
                          title: const Text('Nouvelle entrée'),
                          onTap: () {
                            Navigator.pop(context);
                            _createTransaction(type: 'income');
                          },
                        ),
                        ListTile(
                          leading: const Icon(
                            Icons.north_east,
                            color: gtmCoral,
                          ),
                          title: const Text('Nouvelle sortie'),
                          onTap: () {
                            Navigator.pop(context);
                            _createTransaction(type: 'expense');
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Mouvement'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.cloud_off,
                          size: 42,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: _loadData,
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                )
              : Stack(
                  children: [
                    TabBarView(
                      controller: _tabs,
                      children: [
                        _accountsTab(),
                        _transactionsTab(),
                        _transfersTab(),
                      ],
                    ),
                    if (_saving)
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(),
                      ),
                  ],
                ),
    );
  }
}
