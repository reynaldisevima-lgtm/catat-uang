import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';

Future<void> showDebtFormSheet(
  BuildContext context, {
  required FinanceStore store,
  DebtRecord? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _DebtFormBody(store: store, existing: existing),
  );
}

Future<void> showDebtPaymentSheet(
  BuildContext context, {
  required FinanceStore store,
  required DebtRecord record,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _DebtPaymentBody(store: store, record: record),
  );
}

class _DebtFormBody extends StatefulWidget {
  const _DebtFormBody({required this.store, this.existing});

  final FinanceStore store;
  final DebtRecord? existing;

  @override
  State<_DebtFormBody> createState() => _DebtFormBodyState();
}

class _DebtFormBodyState extends State<_DebtFormBody> {
  late DebtType _type;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  DateTime? _dueDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = widget.existing;
    _type = d?.type ?? DebtType.owe;
    _nameCtrl = TextEditingController(text: d?.personName ?? '');
    _amountCtrl = TextEditingController(
      text: d != null ? IdFormatters.digitsWithDots(d.totalAmount) : '',
    );
    _noteCtrl = TextEditingController(text: d?.note ?? '');
    _dueDate = d?.dueDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _formatAmount(String raw) {
    final parsed = IdFormatters.parseRupiahInput(raw);
    final formatted = parsed > 0 ? IdFormatters.digitsWithDots(parsed) : '';
    if (formatted != raw) {
      _amountCtrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final amount = IdFormatters.parseRupiahInput(_amountCtrl.text);
    if (name.isEmpty) {
      setState(() => _error = 'Nama orang atau pihak wajib diisi');
      return;
    }
    if (amount <= 0) {
      setState(() => _error = 'Nominal harus lebih dari Rp 0');
      return;
    }

    if (widget.existing != null) {
      await widget.store.updateDebt(
        widget.existing!.copyWith(
          personName: name,
          type: _type,
          totalAmount: amount,
          dueDate: _dueDate,
          clearDueDate: _dueDate == null,
          note: _noteCtrl.text.trim(),
        ),
      );
    } else {
      await widget.store.addDebt(
        personName: name,
        type: _type,
        totalAmount: amount,
        dueDate: _dueDate,
        note: _noteCtrl.text.trim(),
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
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.existing == null
                  ? 'Catat Hutang / Piutang'
                  : 'Ubah Catatan Hutang',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<DebtType>(
              segments: const [
                ButtonSegment(
                  value: DebtType.owe,
                  label: Text('Hutang Saya'),
                  icon: Icon(Icons.arrow_upward_rounded, size: 16),
                ),
                ButtonSegment(
                  value: DebtType.owedToMe,
                  label: Text('Piutang (Orang)'),
                  icon: Icon(Icons.arrow_downward_rounded, size: 16),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (set) => setState(() => _type = set.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: _type == DebtType.owe
                    ? 'Nama Pemberi Pinjaman'
                    : 'Nama Peminjam',
                hintText: 'Contoh: Budi, Toko Sebelah...',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: _formatAmount,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: 'Total Nominal',
                prefixText: 'Rp ',
                errorText: _error,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDueDate,
                    icon: const Icon(Icons.event_rounded, size: 16),
                    label: Text(
                      _dueDate == null
                          ? 'Jatuh Tempo (Opsional)'
                          : 'Jatuh Tempo: ${IdFormatters.shortDate(_dueDate!)}',
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (_dueDate != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Hapus jatuh tempo',
                    onPressed: () => setState(() => _dueDate = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'Contoh: Patungan acara, pinjaman modal...',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: _type == DebtType.owe
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF0F766E),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Simpan Catatan',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtPaymentBody extends StatefulWidget {
  const _DebtPaymentBody({required this.store, required this.record});

  final FinanceStore store;
  final DebtRecord record;

  @override
  State<_DebtPaymentBody> createState() => _DebtPaymentBodyState();
}

class _DebtPaymentBodyState extends State<_DebtPaymentBody> {
  late final TextEditingController _amountCtrl;
  final TextEditingController _noteCtrl = TextEditingController();
  bool _recordToCashflow = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: IdFormatters.digitsWithDots(widget.record.remainingAmount),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _formatAmount(String raw) {
    final parsed = IdFormatters.parseRupiahInput(raw);
    final formatted = parsed > 0 ? IdFormatters.digitsWithDots(parsed) : '';
    if (formatted != raw) {
      _amountCtrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    final amount = IdFormatters.parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _error = 'Masukkan nominal pembayaran');
      return;
    }

    await widget.store.recordDebtPayment(
      debtId: widget.record.id,
      amount: amount,
      note: _noteCtrl.text.trim(),
      alsoAddTransaction: _recordToCashflow,
    );

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isOwe = widget.record.type == DebtType.owe;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isOwe
                  ? 'Bayar Hutang ke ${widget.record.personName}'
                  : 'Terima Piutang dari ${widget.record.personName}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Sisa tagihan: ${IdFormatters.rupiah(widget.record.remainingAmount)}',
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: _formatAmount,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: 'Nominal Bayar / Cicilan',
                prefixText: 'Rp ',
                errorText: _error,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Catatan pembayaran (opsional)',
                hintText: 'Contoh: Transfer BCA, cicilan ke-2',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _recordToCashflow,
              onChanged: (v) => setState(() => _recordToCashflow = v ?? true),
              title: Text(
                isOwe
                    ? 'Catat otomatis sebagai Pengeluaran harian'
                    : 'Catat otomatis sebagai Pemasukan harian',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Konfirmasi Pembayaran',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
