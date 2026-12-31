import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/bank_notif_parser.dart';
import '../utils/formatters.dart';
import '../utils/quick_input_parser.dart';
import '../utils/receipt_parser.dart';
import 'feature_sheets.dart';
import 'receipt_scanner_sheet.dart';

Future<bool?> showTransactionSheet(
  BuildContext context, {
  required FinanceStore store,
  FinanceTransaction? existing,
  ParsedReceipt? prefillReceipt,
  CapturedBankNotif? prefillBankNotif,
  QuickInputResult? prefillQuickInput,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _TransactionSheetBody(
      store: store,
      existing: existing,
      prefillReceipt: prefillReceipt,
      prefillBankNotif: prefillBankNotif,
      prefillQuickInput: prefillQuickInput,
    ),
  );
}

class _TransactionSheetBody extends StatefulWidget {
  const _TransactionSheetBody({
    required this.store,
    this.existing,
    this.prefillReceipt,
    this.prefillBankNotif,
    this.prefillQuickInput,
  });

  final FinanceStore store;
  final FinanceTransaction? existing;
  final ParsedReceipt? prefillReceipt;
  final CapturedBankNotif? prefillBankNotif;
  final QuickInputResult? prefillQuickInput;

  @override
  State<_TransactionSheetBody> createState() => _TransactionSheetBodyState();
}

class _TransactionSheetBodyState extends State<_TransactionSheetBody> {
  late TransactionType _type;
  late String _categoryId;
  late String _walletId;
  late String _toWalletId;
  late DateTime _date;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  String _merchant = '';
  String? _error;

  static const List<int> _quickAmounts = [10000, 25000, 50000, 100000, 250000];

  @override
  void initState() {
    super.initState();
    final tx = widget.existing;
    final receipt = widget.prefillReceipt;
    final notif = widget.prefillBankNotif;
    final quick = widget.prefillQuickInput;
    final wallets = widget.store.wallets;

    _type = tx?.type ?? notif?.type ?? quick?.type ?? TransactionType.expense;
    _categoryId = tx?.categoryId ??
        notif?.categoryId ??
        quick?.categoryId ??
        receipt?.suggestedCategoryId ??
        widget.store.categoriesForType(_type).first.id;
    _walletId = tx?.walletId.isNotEmpty == true
        ? tx!.walletId
        : (notif?.walletId.isNotEmpty == true &&
                wallets.any((w) => w.id == notif!.walletId)
            ? notif!.walletId
            : (quick?.walletId.isNotEmpty == true &&
                    wallets.any((w) => w.id == quick!.walletId)
                ? quick!.walletId
                : wallets.first.id));
    _toWalletId = tx?.toWalletId.isNotEmpty == true
        ? tx!.toWalletId
        : (wallets.length > 1 ? wallets[1].id : wallets.first.id);
    _date = tx?.date ??
        notif?.timestamp ??
        quick?.date ??
        receipt?.date ??
        DateTime.now();
    _merchant = tx?.merchant ?? notif?.merchant ?? receipt?.merchant ?? '';

    final initialAmount =
        tx?.amount ?? notif?.amount ?? quick?.amount ?? receipt?.amount ?? 0;
    _amountCtrl = TextEditingController(
      text: initialAmount > 0 ? IdFormatters.digitsWithDots(initialAmount) : '',
    );
    _noteCtrl = TextEditingController(
      text: tx?.note ??
          notif?.note ??
          quick?.note ??
          (receipt?.merchant != null ? '${receipt!.merchant} (Baca Nota)' : ''),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setType(TransactionType next) {
    if (_type == next) return;
    setState(() {
      _type = next;
      _categoryId = widget.store.categoriesForType(next).first.id;
      _error = null;
    });
  }

  void _onAmountChanged(String raw) {
    final parsed = IdFormatters.parseRupiahInput(raw);
    final formatted = parsed > 0 ? IdFormatters.digitsWithDots(parsed) : '';
    if (formatted != raw) {
      _amountCtrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  Future<void> _openReceiptScanner() async {
    final parsed = await showReceiptScannerSheet(context);
    if (parsed == null || !mounted) return;
    setState(() {
      _type = TransactionType.expense;
      _categoryId = parsed.suggestedCategoryId;
      if (parsed.date != null) _date = parsed.date!;
      if (parsed.amount != null && parsed.amount! > 0) {
        final formatted = IdFormatters.digitsWithDots(parsed.amount!);
        _amountCtrl.value = TextEditingValue(
          text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length),
        );
      }
      if (parsed.merchant != null && parsed.merchant!.isNotEmpty) {
        _merchant = parsed.merchant!;
        _noteCtrl.text = '${parsed.merchant!} (Baca Nota)';
      }
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        );
      });
    }
  }

  Future<void> _submit() async {
    final amount = IdFormatters.parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _error = 'Masukkan nominal lebih dari Rp 0');
      return;
    }
    if (_type == TransactionType.transfer && _walletId == _toWalletId) {
      setState(() => _error = 'Pilih dompet asal & tujuan yang berbeda');
      return;
    }

    if (widget.existing != null) {
      await widget.store.updateTransaction(
        widget.existing!.copyWith(
          type: _type,
          amount: amount,
          categoryId:
              _type == TransactionType.transfer ? 'transfer' : _categoryId,
          date: _date,
          note: _noteCtrl.text.trim(),
          merchant: _merchant,
          walletId: _walletId,
          toWalletId: _type == TransactionType.transfer ? _toWalletId : '',
        ),
      );
    } else if (_type == TransactionType.transfer) {
      await widget.store.addTransfer(
        fromWalletId: _walletId,
        toWalletId: _toWalletId,
        amount: amount,
        date: _date,
        note: _noteCtrl.text.trim(),
      );
    } else {
      await widget.store.addTransaction(
        type: _type,
        amount: amount,
        categoryId: _categoryId,
        date: _date,
        note: _noteCtrl.text.trim(),
        merchant: _merchant,
        walletId: _walletId,
      );
    }

    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedBuilder(
      animation: widget.store,
      builder: (ctx, _) {
        final categories = widget.store.categoriesForType(_type);
        final wallets = widget.store.wallets;
        if (!wallets.any((w) => w.id == _walletId)) {
          _walletId = wallets.first.id;
        }
        if (!wallets.any((w) => w.id == _toWalletId)) {
          _toWalletId = wallets.length > 1 ? wallets[1].id : wallets.first.id;
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE3D6C6),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? 'Catat Transaksi Harian'
                            : 'Ubah Transaksi',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: PastelColors.ink,
                        ),
                      ),
                    ),
                    if (widget.existing == null)
                      FilledButton.tonalIcon(
                        onPressed: _openReceiptScanner,
                        icon:
                            const Icon(Icons.document_scanner_rounded, size: 16),
                        label: const Text(
                          'Baca Nota',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _TypeTabButton(
                        label: 'Keluar',
                        selected: _type == TransactionType.expense,
                        activeColor: PastelColors.expense,
                        onTap: () => _setType(TransactionType.expense),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TypeTabButton(
                        label: 'Masuk',
                        selected: _type == TransactionType.income,
                        activeColor: PastelColors.income,
                        onTap: () => _setType(TransactionType.income),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TypeTabButton(
                        label: 'Transfer',
                        selected: _type == TransactionType.transfer,
                        activeColor: const Color(0xFF0284C7),
                        onTap: () => _setType(TransactionType.transfer),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  onChanged: _onAmountChanged,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: PastelColors.ink,
                  ),
                  decoration: InputDecoration(
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(left: 16, right: 6),
                      child: Text(
                        'Rp',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: PastelColors.muted,
                        ),
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 0,
                      minHeight: 0,
                    ),
                    hintText: '0',
                    errorText: _error,
                    filled: true,
                    fillColor: PastelColors.softSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          BorderSide(color: PastelColors.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          BorderSide(color: PastelColors.cardBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _quickAmounts.map((val) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(
                            IdFormatters.compactRupiah(val),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          backgroundColor: PastelColors.softSurface,
                          side: BorderSide(color: PastelColors.cardBorder),
                          onPressed: () {
                            final formatted = IdFormatters.digitsWithDots(val);
                            _amountCtrl.value = TextEditingValue(
                              text: formatted,
                              selection: TextSelection.collapsed(
                                offset: formatted.length,
                              ),
                            );
                            setState(() => _error = null);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _type == TransactionType.transfer
                      ? 'Dari Dompet'
                      : 'Sumber Dompet',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: PastelColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: wallets.map((w) {
                    final sel = w.id == _walletId;
                    return ChoiceChip(
                      selected: sel,
                      showCheckmark: false,
                      avatar: Icon(
                        w.icon,
                        size: 16,
                        color: sel ? Colors.white : w.color,
                      ),
                      label: Text(w.name),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : PastelColors.ink,
                      ),
                      selectedColor: w.color,
                      backgroundColor: PastelColors.softSurface,
                      side: BorderSide(
                        color: sel ? w.color : PastelColors.cardBorder,
                      ),
                      onSelected: (_) => setState(() => _walletId = w.id),
                    );
                  }).toList(),
                ),
                if (_type == TransactionType.transfer) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Ke Dompet Tujuan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: PastelColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: wallets.map((w) {
                      final sel = w.id == _toWalletId;
                      return ChoiceChip(
                        selected: sel,
                        showCheckmark: false,
                        avatar: Icon(
                          w.icon,
                          size: 16,
                          color: sel ? Colors.white : w.color,
                        ),
                        label: Text(w.name),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: sel ? Colors.white : PastelColors.ink,
                        ),
                        selectedColor: w.color,
                        backgroundColor: PastelColors.softSurface,
                        side: BorderSide(
                          color: sel ? w.color : PastelColors.cardBorder,
                        ),
                        onSelected: (_) => setState(() => _toWalletId = w.id),
                      );
                    }).toList(),
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: PastelColors.muted,
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => showCustomCategoriesSheet(
                          context,
                          store: widget.store,
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded,
                            size: 16),
                        label: const Text(
                          'Kustom',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: categories.map((cat) {
                      final selected = cat.id == _categoryId;
                      return ChoiceChip(
                        selected: selected,
                        showCheckmark: false,
                        avatar: Icon(
                          cat.icon,
                          size: 16,
                          color: selected ? Colors.white : cat.color,
                        ),
                        label: Text(cat.label),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : PastelColors.ink,
                        ),
                        selectedColor: cat.color,
                        backgroundColor: PastelColors.softSurface,
                        side: BorderSide(
                          color: selected ? cat.color : PastelColors.cardBorder,
                        ),
                        onSelected: (_) => setState(() => _categoryId = cat.id),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(IdFormatters.shortDate(_date)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    side: BorderSide(color: PastelColors.cardBorder),
                    foregroundColor: PastelColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Catatan / Nama Toko (opsional)',
                    hintText: 'Contoh: Indomaret, Nasi goreng, token listrik...',
                    filled: true,
                    fillColor: PastelColors.softSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          BorderSide(color: PastelColors.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          BorderSide(color: PastelColors.cardBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _type == TransactionType.expense
                        ? PastelColors.expense
                        : _type == TransactionType.transfer
                            ? const Color(0xFF0284C7)
                            : PastelColors.income,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    widget.existing == null
                        ? (_type == TransactionType.transfer
                            ? 'Catat Transfer (${widget.store.familyRole})'
                            : 'Simpan Transaksi (${widget.store.familyRole})')
                        : 'Simpan Perubahan',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TypeTabButton extends StatelessWidget {
  const _TypeTabButton({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.14)
              : PastelColors.softSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeColor : PastelColors.cardBorder,
            width: 1.5,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: selected ? activeColor : PastelColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}
