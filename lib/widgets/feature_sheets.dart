import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../utils/report_exporter.dart';

Widget _sheetHandle() {
  return Center(
    child: Container(
      width: 42,
      height: 4,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFE3D6C6),
        borderRadius: BorderRadius.circular(99),
      ),
    ),
  );
}

InputDecoration _pastelInput(String label, {String? hint, Widget? prefixIcon}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: prefixIcon,
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    filled: true,
    fillColor: PastelColors.softSurface,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PastelColors.cardBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PastelColors.cardBorder),
    ),
  );
}

// =============================================================================
// 1. MULTI-DOMPET (WALLET FORM + TRANSFER SHEET)
// =============================================================================

Future<void> showWalletFormSheet(
  BuildContext context, {
  required FinanceStore store,
  WalletAccount? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _WalletFormBody(store: store, existing: existing),
  );
}

class _WalletFormBody extends StatefulWidget {
  const _WalletFormBody({required this.store, this.existing});

  final FinanceStore store;
  final WalletAccount? existing;

  @override
  State<_WalletFormBody> createState() => _WalletFormBodyState();
}

class _WalletFormBodyState extends State<_WalletFormBody> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _initCtrl;
  late WalletKind _kind;
  late String _colorHex;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.name ?? '');
    _initCtrl = TextEditingController(
      text: ex != null && ex.initialBalance != 0
          ? IdFormatters.digitsWithDots(ex.initialBalance.abs())
          : '',
    );
    _kind = ex?.kind ?? WalletKind.bank;
    _colorHex = ex?.colorHex ?? WalletIcons.palette.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _initCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Masukkan nama dompet / rekening');
      return;
    }
    final initBal = IdFormatters.parseRupiahInput(_initCtrl.text);
    if (widget.existing != null) {
      await widget.store.updateWallet(
        widget.existing!.copyWith(
          name: name,
          kind: _kind,
          initialBalance: initBal,
          colorHex: _colorHex,
          iconId: _kind.name,
        ),
      );
    } else {
      await widget.store.addWallet(
        name: name,
        kind: _kind,
        initialBalance: initBal,
        colorHex: _colorHex,
        iconId: _kind.name,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sheetHandle(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.existing == null
                        ? 'Tambah Dompet / Rekening'
                        : 'Ubah Dompet',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: PastelColors.ink,
                    ),
                  ),
                ),
                if (widget.existing != null && widget.store.wallets.length > 1)
                  IconButton(
                    tooltip: 'Hapus Dompet',
                    onPressed: () async {
                      await widget.store.deleteWallet(widget.existing!.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: PastelColors.expense,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: _pastelInput(
                'Nama Dompet / Rekening',
                hint: 'Contoh: BCA, Mandiri, GoPay, Dana, Dompet Suami',
              ).copyWith(errorText: _error),
            ),
            const SizedBox(height: 12),
            const Text(
              'Jenis Sumber Dana',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: PastelColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: WalletKind.values.map((k) {
                final sel = _kind == k;
                return ChoiceChip(
                  selected: sel,
                  showCheckmark: false,
                  avatar: Icon(
                    WalletIcons.iconFor(k.name),
                    size: 16,
                    color: sel ? Colors.white : PastelColors.mintDeep,
                  ),
                  label: Text(WalletIcons.labelForKind(k)),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : PastelColors.ink,
                  ),
                  selectedColor: PastelColors.mintPrimary,
                  backgroundColor: PastelColors.softSurface,
                  onSelected: (_) => setState(() => _kind = k),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _initCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (raw) {
                final v = IdFormatters.parseRupiahInput(raw);
                final fmt = v > 0 ? IdFormatters.digitsWithDots(v) : '';
                if (fmt != raw) {
                  _initCtrl.value = TextEditingValue(
                    text: fmt,
                    selection: TextSelection.collapsed(offset: fmt.length),
                  );
                }
              },
              decoration: _pastelInput(
                'Saldo Awal (opsional)',
                hint: '0',
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 14, right: 6),
                  child: Text(
                    'Rp',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: PastelColors.muted,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Warna Kartu',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: PastelColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: WalletIcons.palette.map((hex) {
                final c = parseHexColor(hex);
                final sel = _colorHex == hex;
                return InkWell(
                  onTap: () => setState(() => _colorHex = hex),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: sel
                          ? Border.all(color: PastelColors.ink, width: 3)
                          : null,
                    ),
                    child: sel
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: PastelColors.mintPrimary,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Simpan Dompet',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showTransferSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _TransferSheetBody(store: store),
  );
}

class _TransferSheetBody extends StatefulWidget {
  const _TransferSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_TransferSheetBody> createState() => _TransferSheetBodyState();
}

class _TransferSheetBodyState extends State<_TransferSheetBody> {
  late String _fromId;
  late String _toId;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final ws = widget.store.wallets;
    _fromId = ws.first.id;
    _toId = ws.length > 1 ? ws[1].id : ws.first.id;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = IdFormatters.parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _error = 'Masukkan nominal transfer lebih dari Rp 0');
      return;
    }
    if (_fromId == _toId) {
      setState(() => _error = 'Pilih dompet asal dan tujuan yang berbeda');
      return;
    }
    await widget.store.addTransfer(
      fromWalletId: _fromId,
      toWalletId: _toId,
      amount: amount,
      date: _date,
      note: _noteCtrl.text.trim(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final wallets = widget.store.wallets;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sheetHandle(),
            const Text(
              'Transfer Antar Dompet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PastelColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pindah saldo antar rekening/e-wallet tanpa mengubah total pemasukan & pengeluaran.',
              style: TextStyle(fontSize: 12.5, color: PastelColors.muted),
            ),
            const SizedBox(height: 14),
            const Text(
              'Dari Dompet',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: PastelColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: wallets.map((w) {
                final sel = w.id == _fromId;
                return ChoiceChip(
                  selected: sel,
                  showCheckmark: false,
                  avatar: Icon(w.icon,
                      size: 16, color: sel ? Colors.white : w.color),
                  label: Text(w.name),
                  selectedColor: w.color,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : PastelColors.ink,
                  ),
                  onSelected: (_) => setState(() => _fromId = w.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ke Dompet',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: PastelColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: wallets.map((w) {
                final sel = w.id == _toId;
                return ChoiceChip(
                  selected: sel,
                  showCheckmark: false,
                  avatar: Icon(w.icon,
                      size: 16, color: sel ? Colors.white : w.color),
                  label: Text(w.name),
                  selectedColor: w.color,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : PastelColors.ink,
                  ),
                  onSelected: (_) => setState(() => _toId = w.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (raw) {
                final v = IdFormatters.parseRupiahInput(raw);
                final fmt = v > 0 ? IdFormatters.digitsWithDots(v) : '';
                if (fmt != raw) {
                  _amountCtrl.value = TextEditingValue(
                    text: fmt,
                    selection: TextSelection.collapsed(offset: fmt.length),
                  );
                }
                if (_error != null) setState(() => _error = null);
              },
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              decoration: _pastelInput(
                'Nominal Transfer',
                hint: '0',
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 14, right: 6),
                  child: Text(
                    'Rp',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PastelColors.muted,
                    ),
                  ),
                ),
              ).copyWith(errorText: _error),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: _pastelInput(
                'Catatan (opsional)',
                hint: 'Contoh: Top up GoPay, Tarik tunai ATM',
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final p = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (p != null) setState(() => _date = p);
              },
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: Text(IdFormatters.shortDate(_date)),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text(
                'Catat Transfer',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 2. ANGGARAN BULANAN (BUDGET LIMIT PER KATEGORI)
// =============================================================================

Future<void> showBudgetsSheet(
  BuildContext context, {
  required FinanceStore store,
  DateTime? monthRef,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _BudgetsSheetBody(
      store: store,
      monthRef: monthRef ?? DateTime.now(),
    ),
  );
}

class _BudgetsSheetBody extends StatefulWidget {
  const _BudgetsSheetBody({required this.store, required this.monthRef});

  final FinanceStore store;
  final DateTime monthRef;

  @override
  State<_BudgetsSheetBody> createState() => _BudgetsSheetBodyState();
}

class _BudgetsSheetBodyState extends State<_BudgetsSheetBody> {
  String _selectedCatId = 'makan';
  final _limitCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _limitCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveBudget() async {
    final amt = IdFormatters.parseRupiahInput(_limitCtrl.text);
    if (amt <= 0) {
      setState(() => _error = 'Masukkan batas anggaran lebih dari Rp 0');
      return;
    }
    await widget.store.setBudget(
      categoryId: _selectedCatId,
      monthlyLimit: amt,
    );
    _limitCtrl.clear();
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return AnimatedBuilder(
      animation: widget.store,
      builder: (ctx, _) {
        final expenseCats =
            widget.store.categoriesForType(TransactionType.expense);
        if (!expenseCats.any((c) => c.id == _selectedCatId)) {
          _selectedCatId = expenseCats.first.id;
        }
        final statuses = widget.store.budgetStatusesForMonth(widget.monthRef);

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sheetHandle(),
                const Text(
                  'Anggaran Bulanan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: PastelColors.ink,
                  ),
                ),
                Text(
                  'Atur batas pengeluaran per kategori · ${IdFormatters.monthYear(widget.monthRef)}',
                  style:
                      const TextStyle(fontSize: 12.5, color: PastelColors.muted),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: expenseCats.map((c) {
                    final sel = c.id == _selectedCatId;
                    return ChoiceChip(
                      selected: sel,
                      showCheckmark: false,
                      avatar: Icon(c.icon,
                          size: 16, color: sel ? Colors.white : c.color),
                      label: Text(c.label),
                      selectedColor: c.color,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : PastelColors.ink,
                      ),
                      onSelected: (_) => setState(() => _selectedCatId = c.id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _limitCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        onChanged: (raw) {
                          final v = IdFormatters.parseRupiahInput(raw);
                          final fmt =
                              v > 0 ? IdFormatters.digitsWithDots(v) : '';
                          if (fmt != raw) {
                            _limitCtrl.value = TextEditingValue(
                              text: fmt,
                              selection:
                                  TextSelection.collapsed(offset: fmt.length),
                            );
                          }
                        },
                        decoration: _pastelInput(
                          'Batas / Bulan',
                          hint: 'Contoh: 1.500.000',
                          prefixIcon: const Padding(
                            padding: EdgeInsets.only(left: 12, right: 4),
                            child: Text(
                              'Rp',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: PastelColors.muted,
                              ),
                            ),
                          ),
                        ).copyWith(errorText: _error),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saveBudget,
                      style: FilledButton.styleFrom(
                        backgroundColor: PastelColors.mintPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Simpan',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (statuses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'Belum ada batas anggaran. Pilih kategori di atas lalu isi batas maksimal bulanannya.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: PastelColors.muted),
                    ),
                  )
                else
                  ...statuses.map((st) {
                    final barColor = st.isOverBudget
                        ? PastelColors.expense
                        : st.isWarning
                            ? PastelColors.savings
                            : PastelColors.mintPrimary;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: PastelColors.softSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: st.isOverBudget
                              ? const Color(0xFFFDA4AF)
                              : PastelColors.cardBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(st.category.icon,
                                  size: 18, color: st.category.color),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  st.category.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: PastelColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                '${(st.ratio * 100).toStringAsFixed(0)}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: barColor,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    widget.store.deleteBudget(st.budget.id),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: PastelColors.muted,
                                ),
                              ),
                            ],
                          ),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: st.ratio.clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: Colors.white,
                              valueColor: AlwaysStoppedAnimation(barColor),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Terpakai ${IdFormatters.rupiah(st.spent)} / ${IdFormatters.rupiah(st.budget.monthlyLimit)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: PastelColors.muted,
                                  ),
                                ),
                              ),
                              if (st.isOverBudget)
                                const Text(
                                  'Melebihi batas!',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: PastelColors.expense,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// 3. TAGIHAN & TRANSAKSI RUTIN (RECURRING BILLS & INCOME)
// =============================================================================

Future<void> showRecurringSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _RecurringSheetBody(store: store),
  );
}

class _RecurringSheetBody extends StatefulWidget {
  const _RecurringSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_RecurringSheetBody> createState() => _RecurringSheetBodyState();
}

class _RecurringSheetBodyState extends State<_RecurringSheetBody> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _dayCtrl = TextEditingController(text: '5');
  TransactionType _type = TransactionType.expense;
  String _categoryId = 'tagihan';
  late String _walletId;
  bool _showForm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _walletId = widget.store.defaultWalletId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _dayCtrl.dispose();
    super.dispose();
  }

  Future<void> _addTemplate() async {
    final title = _titleCtrl.text.trim();
    final amt = IdFormatters.parseRupiahInput(_amountCtrl.text);
    final day = (int.tryParse(_dayCtrl.text.trim()) ?? 1).clamp(1, 31);
    if (title.isEmpty || amt <= 0) {
      setState(() => _error = 'Isi nama tagihan/rutin dan nominal > Rp 0');
      return;
    }
    await widget.store.addRecurring(
      title: title,
      type: _type,
      amount: amt,
      categoryId: _categoryId,
      walletId: _walletId,
      dayOfMonth: day,
    );
    _titleCtrl.clear();
    _amountCtrl.clear();
    setState(() {
      _showForm = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final now = DateTime.now();

    return AnimatedBuilder(
      animation: widget.store,
      builder: (ctx, _) {
        final templates = widget.store.recurringTemplates;
        final cats = widget.store.categoriesForType(_type);
        if (!cats.any((c) => c.id == _categoryId)) _categoryId = cats.first.id;

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sheetHandle(),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tagihan & Transaksi Rutin',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: PastelColors.ink,
                            ),
                          ),
                          Text(
                            'Catat listrik, WiFi, cicilan, atau gaji bulanan dalam 1 tap.',
                            style: TextStyle(
                              fontSize: 12,
                              color: PastelColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => setState(() => _showForm = !_showForm),
                      icon: Icon(_showForm ? Icons.close : Icons.add_rounded,
                          size: 18),
                      label: Text(_showForm ? 'Tutup' : 'Baru'),
                    ),
                  ],
                ),
                if (_showForm) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PastelColors.softSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: PastelColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<TransactionType>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: TransactionType.expense,
                              label: Text('Tagihan / Keluar'),
                            ),
                            ButtonSegment(
                              value: TransactionType.income,
                              label: Text('Pemasukan Rutin'),
                            ),
                          ],
                          selected: {_type},
                          onSelectionChanged: (s) => setState(() {
                            _type = s.first;
                            _categoryId =
                                widget.store.categoriesForType(_type).first.id;
                          }),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _titleCtrl,
                          decoration: _pastelInput(
                            'Nama Tagihan / Rutin',
                            hint: 'Contoh: Listrik PLN, WiFi IndiHome, Gaji',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _amountCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.]')),
                                ],
                                onChanged: (raw) {
                                  final v = IdFormatters.parseRupiahInput(raw);
                                  final fmt = v > 0
                                      ? IdFormatters.digitsWithDots(v)
                                      : '';
                                  if (fmt != raw) {
                                    _amountCtrl.value = TextEditingValue(
                                      text: fmt,
                                      selection: TextSelection.collapsed(
                                          offset: fmt.length),
                                    );
                                  }
                                },
                                decoration: _pastelInput('Nominal (Rp)',
                                    hint: '350.000'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _dayCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration:
                                    _pastelInput('Tgl (1-31)', hint: '5'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: cats.take(8).map((c) {
                            final sel = c.id == _categoryId;
                            return ChoiceChip(
                              selected: sel,
                              showCheckmark: false,
                              label: Text(c.label),
                              selectedColor: c.color,
                              labelStyle: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: sel ? Colors.white : PastelColors.ink,
                              ),
                              onSelected: (_) =>
                                  setState(() => _categoryId = c.id),
                            );
                          }).toList(),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: PastelColors.expense,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _addTemplate,
                          style: FilledButton.styleFrom(
                            backgroundColor: PastelColors.mintPrimary,
                          ),
                          child: const Text('Simpan Jadwal Rutin'),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (templates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Belum ada jadwal tagihan / transaksi rutin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: PastelColors.muted),
                    ),
                  )
                else
                  ...templates.map((rec) {
                    final paid = rec.isPaidForMonth(now);
                    final cat = widget.store.categoryById(rec.categoryId, rec.type);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: paid
                            ? PastelColors.incomeSoft.withValues(alpha: 0.45)
                            : PastelColors.softSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: PastelColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: cat.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(cat.icon, color: cat.color, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rec.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: PastelColors.ink,
                                  ),
                                ),
                                Text(
                                  'Tiap tgl ${rec.dayOfMonth} · ${IdFormatters.rupiah(rec.amount)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PastelColors.muted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (paid)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: PastelColors.incomeSoft,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Text(
                                'Sudah dicatat',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: PastelColors.income,
                                ),
                              ),
                            )
                          else
                            FilledButton(
                              onPressed: () =>
                                  widget.store.payRecurringNow(rec.id),
                              style: FilledButton.styleFrom(
                                backgroundColor: PastelColors.mintPrimary,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Catat',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                widget.store.deleteRecurring(rec.id),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: PastelColors.muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// 5. KATEGORI KUSTOM (CUSTOM CATEGORIES)
// =============================================================================

Future<void> showCustomCategoriesSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _CustomCategoriesBody(store: store),
  );
}

class _CustomCategoriesBody extends StatefulWidget {
  const _CustomCategoriesBody({required this.store});

  final FinanceStore store;

  @override
  State<_CustomCategoriesBody> createState() => _CustomCategoriesBodyState();
}

class _CustomCategoriesBodyState extends State<_CustomCategoriesBody> {
  final _labelCtrl = TextEditingController();
  TransactionType _type = TransactionType.expense;
  String _iconId = 'coffee';
  String _colorHex = CustomCategoryIcons.palette.first;
  String? _error;

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'Masukkan nama kategori baru');
      return;
    }
    await widget.store.addCustomCategory(
      label: label,
      type: _type,
      iconId: _iconId,
      colorHex: _colorHex,
    );
    _labelCtrl.clear();
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return AnimatedBuilder(
      animation: widget.store,
      builder: (ctx, _) {
        final customs = widget.store.customCategories
            .where((c) => c.type == _type)
            .toList();
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sheetHandle(),
                const Text(
                  'Kategori Kustom',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: PastelColors.ink,
                  ),
                ),
                const Text(
                  'Buat kategori khusus keluarga (mis. Susu Anak, Skincare, Investasi).',
                  style: TextStyle(fontSize: 12.5, color: PastelColors.muted),
                ),
                const SizedBox(height: 12),
                SegmentedButton<TransactionType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text('Pengeluaran'),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text('Pemasukan'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _labelCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: _pastelInput(
                    'Nama Kategori Baru',
                    hint: 'Contoh: Susu & Popok, Ngopi, Dividen',
                  ).copyWith(errorText: _error),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CustomCategoryIcons.byId.entries.map((e) {
                    final sel = e.key == _iconId;
                    final col = parseHexColor(_colorHex);
                    return InkWell(
                      onTap: () => setState(() => _iconId = e.key),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: sel ? col : PastelColors.softSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: sel ? col : PastelColors.cardBorder,
                          ),
                        ),
                        child: Icon(
                          e.value,
                          size: 20,
                          color: sel ? Colors.white : PastelColors.ink,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CustomCategoryIcons.palette.map((hex) {
                    final c = parseHexColor(hex);
                    final sel = hex == _colorHex;
                    return InkWell(
                      onTap: () => setState(() => _colorHex = hex),
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: sel
                              ? Border.all(color: PastelColors.ink, width: 2.5)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _add,
                  style: FilledButton.styleFrom(
                    backgroundColor: PastelColors.mintPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Tambah Kategori Kustom',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 14),
                if (customs.isEmpty)
                  const Text(
                    'Belum ada kategori kustom pada tipe ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: PastelColors.muted),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: customs.map((c) {
                      final opt = c.toOption();
                      return InputChip(
                        avatar: Icon(opt.icon, size: 16, color: opt.color),
                        label: Text(opt.label),
                        backgroundColor: opt.color.withValues(alpha: 0.12),
                        onDeleted: () => widget.store.deleteCustomCategory(c.id),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// 4. EKSPOR LAPORAN (CSV EXCEL & RINGKASAN LAPORAN)
// =============================================================================

Future<void> showExportReportSheet(
  BuildContext context, {
  required FinanceStore store,
  required List<FinanceTransaction> transactions,
  required String periodLabel,
}) {
  final csv = ReportExporter.buildCsv(
    store: store,
    transactions: transactions,
    periodLabel: periodLabel,
  );
  final summary = ReportExporter.buildReadableSummary(
    store: store,
    transactions: transactions,
    periodLabel: periodLabel,
  );

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sheetHandle(),
            const Text(
              'Ekspor Laporan Keuangan',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PastelColors.ink,
              ),
            ),
            Text(
              'Periode: $periodLabel (${transactions.length} transaksi)',
              style: const TextStyle(fontSize: 12.5, color: PastelColors.muted),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: PastelColors.softSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: PastelColors.cardBorder),
              ),
              child: SelectableText(
                summary,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: PastelColors.ink,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: csv));
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Data CSV (siap tempel ke Excel / Google Sheets) berhasil disalin!',
                      ),
                    ),
                  );
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: PastelColors.mintPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.table_chart_rounded),
              label: const Text(
                'Salin Format CSV (Excel / Sheets)',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: summary));
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Ringkasan laporan berhasil disalin untuk WhatsApp / Catatan!',
                      ),
                    ),
                  );
                }
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.copy_rounded),
              label: const Text(
                'Salin Ringkasan Laporan (WhatsApp)',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
