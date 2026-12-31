import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';

Future<void> showSavingsGoalSheet(
  BuildContext context, {
  required FinanceStore store,
  SavingsGoal? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _SavingsGoalFormBody(store: store, existing: existing),
  );
}

Future<void> showSavingsAdjustSheet(
  BuildContext context, {
  required FinanceStore store,
  required SavingsGoal goal,
  required bool isDeposit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _SavingsAdjustBody(
      store: store,
      goal: goal,
      isDeposit: isDeposit,
    ),
  );
}

class _SavingsGoalFormBody extends StatefulWidget {
  const _SavingsGoalFormBody({required this.store, this.existing});

  final FinanceStore store;
  final SavingsGoal? existing;

  @override
  State<_SavingsGoalFormBody> createState() => _SavingsGoalFormBodyState();
}

class _SavingsGoalFormBodyState extends State<_SavingsGoalFormBody> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _initialCtrl;
  late final TextEditingController _noteCtrl;
  late String _iconId;
  DateTime? _targetDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final g = widget.existing;
    _nameCtrl = TextEditingController(text: g?.name ?? '');
    _targetCtrl = TextEditingController(
      text: g != null ? IdFormatters.digitsWithDots(g.targetAmount) : '',
    );
    _initialCtrl = TextEditingController(
      text: g != null && g.savedAmount > 0
          ? IdFormatters.digitsWithDots(g.savedAmount)
          : '',
    );
    _noteCtrl = TextEditingController(text: g?.note ?? '');
    _iconId = g?.iconId ?? SavingsIcons.all.first.id;
    _targetDate = g?.targetDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _initialCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _formatController(TextEditingController ctrl, String raw) {
    final parsed = IdFormatters.parseRupiahInput(raw);
    final formatted = parsed > 0 ? IdFormatters.digitsWithDots(parsed) : '';
    if (formatted != raw) {
      ctrl.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final target = IdFormatters.parseRupiahInput(_targetCtrl.text);
    final initial = IdFormatters.parseRupiahInput(_initialCtrl.text);

    if (name.isEmpty) {
      setState(() => _error = 'Nama target tabungan wajib diisi');
      return;
    }
    if (target <= 0) {
      setState(() => _error = 'Target nominal harus lebih dari Rp 0');
      return;
    }

    if (widget.existing != null) {
      await widget.store.updateSavingsGoal(
        widget.existing!.copyWith(
          name: name,
          targetAmount: target,
          iconId: _iconId,
          targetDate: _targetDate,
          clearTargetDate: _targetDate == null,
          note: _noteCtrl.text.trim(),
        ),
      );
    } else {
      await widget.store.addSavingsGoal(
        name: name,
        targetAmount: target,
        initialSaved: initial,
        iconId: _iconId,
        targetDate: _targetDate,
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
                  ? 'Target Tabungan Baru'
                  : 'Ubah Target Tabungan',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Nama Tabungan',
                hintText: 'Contoh: Dana Darurat, Liburan, Laptop',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _targetCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (v) => _formatController(_targetCtrl, v),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: 'Target Nominal',
                prefixText: 'Rp ',
                errorText: _error,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            if (widget.existing == null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _initialCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                onChanged: (v) => _formatController(_initialCtrl, v),
                decoration: InputDecoration(
                  labelText: 'Saldo Awal (opsional)',
                  prefixText: 'Rp ',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Text(
              'Pilih Ikon',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SavingsIcons.all.map((opt) {
                final selected = opt.id == _iconId;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  avatar: Icon(
                    opt.icon,
                    size: 16,
                    color: selected ? Colors.white : opt.color,
                  ),
                  label: Text(opt.label),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : const Color(0xFF1E293B),
                  ),
                  selectedColor: opt.color,
                  backgroundColor: const Color(0xFFF8FAFC),
                  side: BorderSide(
                    color: selected ? opt.color : const Color(0xFFE2E8F0),
                  ),
                  onSelected: (_) => setState(() => _iconId = opt.id),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.flag_rounded, size: 16),
                    label: Text(
                      _targetDate == null
                          ? 'Tanggal Target (Opsional)'
                          : 'Target: ${IdFormatters.shortDate(_targetDate!)}',
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (_targetDate != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => setState(() => _targetDate = null),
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
                backgroundColor: const Color(0xFF0F766E),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Simpan Target Tabungan',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavingsAdjustBody extends StatefulWidget {
  const _SavingsAdjustBody({
    required this.store,
    required this.goal,
    required this.isDeposit,
  });

  final FinanceStore store;
  final SavingsGoal goal;
  final bool isDeposit;

  @override
  State<_SavingsAdjustBody> createState() => _SavingsAdjustBodyState();
}

class _SavingsAdjustBodyState extends State<_SavingsAdjustBody> {
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  bool _recordToCashflow = true;
  String? _error;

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
      setState(() => _error = 'Masukkan nominal lebih dari Rp 0');
      return;
    }
    if (!widget.isDeposit && amount > widget.goal.savedAmount) {
      setState(() => _error = 'Melebihi saldo tabungan tersedia');
      return;
    }

    await widget.store.adjustSavings(
      goalId: widget.goal.id,
      amount: amount,
      isDeposit: widget.isDeposit,
      note: _noteCtrl.text.trim(),
      alsoAddTransaction: _recordToCashflow,
    );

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
              widget.isDeposit
                  ? 'Setor ke ${widget.goal.name}'
                  : 'Tarik dari ${widget.goal.name}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Terkumpul: ${IdFormatters.rupiah(widget.goal.savedAmount)} / ${IdFormatters.rupiah(widget.goal.targetAmount)}',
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
                labelText: widget.isDeposit ? 'Nominal Setor' : 'Nominal Tarik',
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
                labelText: 'Catatan (opsional)',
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
                widget.isDeposit
                    ? 'Catat juga di Transaksi Harian (Setor Tabungan)'
                    : 'Catat juga di Transaksi Harian (Tarik Tabungan)',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: widget.isDeposit
                    ? const Color(0xFF0F766E)
                    : const Color(0xFFD97706),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                widget.isDeposit ? 'Setor Tabungan' : 'Tarik Tabungan',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
