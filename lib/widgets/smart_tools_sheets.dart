import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../utils/quick_input_parser.dart';
import 'transaction_sheet.dart';

// =============================================================================
// 1. Catat Cepat — Preview & Konfirmasi Sheet
// =============================================================================

Future<bool?> showQuickInputConfirmSheet(
  BuildContext context, {
  required FinanceStore store,
  required QuickInputResult parsed,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final cat = store.categoryById(parsed.categoryId, parsed.type);
      final walletName = store.walletNameById(parsed.walletId);
      final isIncome = parsed.type == TransactionType.income;
      final accent = isIncome ? PastelColors.income : PastelColors.expense;
      final accentSoft =
          isIncome ? PastelColors.incomeSoft : PastelColors.expenseSoft;

      return Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: PastelColors.cardBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: PastelColors.butterYellow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFD97706),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Konfirmasi Catat Cepat',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: PastelColors.ink,
                        ),
                      ),
                      Text(
                        '"${parsed.rawText}"',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: PastelColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PastelColors.softSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: PastelColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accentSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          isIncome ? 'Pemasukan' : 'Pengeluaran',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        IdFormatters.groupDateLabel(parsed.date),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: PastelColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    IdFormatters.rupiahRaw(parsed.amount),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _PreviewTag(
                        icon: cat.icon,
                        label: cat.label,
                        color: cat.color,
                      ),
                      _PreviewTag(
                        icon: Icons.account_balance_wallet_rounded,
                        label: walletName,
                        color: PastelColors.mintDeep,
                      ),
                    ],
                  ),
                  if (parsed.note.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Catatan: ${parsed.note}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PastelColors.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop(false);
                      await showTransactionSheet(
                        context,
                        store: store,
                        prefillQuickInput: parsed,
                      );
                    },
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Ubah'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () async {
                      HapticFeedback.mediumImpact();
                      await store.addTransaction(
                        type: parsed.type,
                        amount: parsed.amount,
                        categoryId: parsed.categoryId,
                        date: parsed.date,
                        note: parsed.note,
                        walletId: parsed.walletId,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop(true);
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Simpan Sekarang'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PastelColors.mintDeep,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _PreviewTag extends StatelessWidget {
  const _PreviewTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 2. Kunci PIN Overlay & Settings Sheet
// =============================================================================

class PinLockOverlay extends StatefulWidget {
  const PinLockOverlay({
    super.key,
    required this.store,
    required this.onUnlocked,
  });

  final FinanceStore store;
  final VoidCallback onUnlocked;

  @override
  State<PinLockOverlay> createState() => _PinLockOverlayState();
}

class _PinLockOverlayState extends State<PinLockOverlay> {
  String _entered = '';
  String? _error;

  void _tapDigit(String d) {
    if (_entered.length >= 6) return;
    HapticFeedback.selectionClick();
    final next = '$_entered$d';
    setState(() {
      _entered = next;
      _error = null;
    });
    if (next.length >= 4 && widget.store.verifyPin(next)) {
      HapticFeedback.mediumImpact();
      widget.onUnlocked();
    }
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  void _submit() {
    if (_entered.length < 4) {
      setState(() => _error = 'Masukkan minimal 4 angka PIN.');
      return;
    }
    if (widget.store.verifyPin(_entered)) {
      HapticFeedback.mediumImpact();
      widget.onUnlocked();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = 'PIN salah, coba lagi.';
        _entered = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PastelColors.creamBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: PastelColors.mintSoft,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      Icons.lock_rounded,
                      size: 34,
                      color: PastelColors.mintDeep,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'CatatUang Terkunci',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: PastelColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Masukkan PIN 4–6 angka untuk melanjutkan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: PastelColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(6, (i) {
                      final filled = i < _entered.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        width: filled ? 15 : 13,
                        height: filled ? 15 : 13,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled
                              ? PastelColors.mintDeep
                              : PastelColors.cardBorder,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 20,
                    child: _error != null
                        ? Text(
                            _error!,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PastelColors.expense,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  for (final row in const [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                    ['back', '0', 'ok'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: row.map((key) {
                          if (key == 'back') {
                            return _PinKeyButton(
                              onTap: _backspace,
                              child: Icon(
                                Icons.backspace_outlined,
                                color: PastelColors.muted,
                                size: 22,
                              ),
                            );
                          }
                          if (key == 'ok') {
                            return _PinKeyButton(
                              onTap: _submit,
                              bgColor: PastelColors.mintSoft,
                              child: Icon(
                                Icons.check_rounded,
                                color: PastelColors.mintDeep,
                                size: 24,
                              ),
                            );
                          }
                          return _PinKeyButton(
                            onTap: () => _tapDigit(key),
                            child: Text(
                              key,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: PastelColors.ink,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinKeyButton extends StatelessWidget {
  const _PinKeyButton({
    required this.onTap,
    required this.child,
    this.bgColor,
  });

  final VoidCallback onTap;
  final Widget child;
  final Color? bgColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor ?? PastelColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: PastelColors.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          width: 74,
          height: 58,
          child: Center(child: child),
        ),
      ),
    );
  }
}

Future<void> showPinSettingsSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _PinSettingsSheetBody(store: store),
  );
}

class _PinSettingsSheetBody extends StatefulWidget {
  const _PinSettingsSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_PinSettingsSheetBody> createState() => _PinSettingsSheetBodyState();
}

class _PinSettingsSheetBodyState extends State<_PinSettingsSheetBody> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePin() async {
    final hasExisting = widget.store.hasPin;
    if (hasExisting && !widget.store.verifyPin(_oldCtrl.text.trim())) {
      setState(() => _error = 'PIN lama tidak cocok.');
      return;
    }
    final pin = _newCtrl.text.trim();
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      setState(() => _error = 'PIN baru harus 4–6 angka.');
      return;
    }
    if (pin != _confirmCtrl.text.trim()) {
      setState(() => _error = 'Konfirmasi PIN tidak sama.');
      return;
    }
    await widget.store.setPin(pin);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(hasExisting ? 'PIN berhasil diperbarui.' : 'Kunci PIN aktif.'),
      ),
    );
  }

  Future<void> _disablePin() async {
    if (!widget.store.verifyPin(_oldCtrl.text.trim())) {
      setState(() => _error = 'Masukkan PIN saat ini untuk menonaktifkan.');
      return;
    }
    await widget.store.removePin();
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kunci PIN dinonaktifkan.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPin = widget.store.hasPin;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: PastelColors.cardBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              hasPin ? 'Kelola Kunci PIN' : 'Pasang Kunci PIN',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PastelColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'PIN (4–6 angka) disimpan dalam bentuk hash di perangkat ini. Aplikasi otomatis terkunci saat dibuka ulang atau setelah >60 detik di latar belakang.',
              style: TextStyle(
                fontSize: 12.5,
                color: PastelColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            if (hasPin) ...[
              TextField(
                controller: _oldCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN Saat Ini',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _newCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: hasPin ? 'PIN Baru (4–6 angka)' : 'PIN (4–6 angka)',
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _confirmCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Ulangi PIN',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: PastelColors.expense,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _savePin,
              style: FilledButton.styleFrom(
                backgroundColor: PastelColors.mintDeep,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                hasPin ? 'Simpan PIN Baru' : 'Aktifkan Kunci PIN',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            if (hasPin) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _disablePin,
                style: TextButton.styleFrom(
                  foregroundColor: PastelColors.expense,
                ),
                child: const Text(
                  'Hapus Kunci PIN',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3. Insight Bulanan & Jatah Harian Aman Card
// =============================================================================

class MonthlyInsightCard extends StatelessWidget {
  const MonthlyInsightCard({
    super.key,
    required this.insight,
    this.compact = false,
    this.onTapDetail,
  });

  final MonthlyInsight insight;
  final bool compact;
  final VoidCallback? onTapDetail;

  @override
  Widget build(BuildContext context) {
    final (chipBg, chipFg, chipIcon) = switch (insight.status) {
      InsightStatus.aman => (
          PastelColors.incomeSoft,
          PastelColors.income,
          Icons.verified_rounded,
        ),
      InsightStatus.hatiHati => (
          PastelColors.butterYellow,
          PastelColors.savings,
          Icons.info_rounded,
        ),
      InsightStatus.boros => (
          PastelColors.expenseSoft,
          PastelColors.expense,
          Icons.trending_up_rounded,
        ),
    };

    final cmpText = insight.changePct == null
        ? 'Belum ada pembanding bulan lalu'
        : '${insight.changePct! >= 0 ? "+" : ""}${insight.changePct!.toStringAsFixed(0)}% vs bulan lalu (tgl 1–${insight.daysElapsed})';

    return InkWell(
      onTap: onTapDetail,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: EdgeInsets.all(compact ? 14 : 16),
        decoration: BoxDecoration(
          color: PastelColors.cardBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: PastelColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_graph_rounded,
                  size: 18,
                  color: PastelColors.mintDeep,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    compact ? 'Jatah Harian Aman' : 'Insight Bulanan & Jatah Aman',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 13.5 : 15,
                      fontWeight: FontWeight.w900,
                      color: PastelColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(chipIcon, size: 13, color: chipFg),
                      const SizedBox(width: 4),
                      Text(
                        insight.statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: chipFg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: PastelColors.mintSoft.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aman / hari (sisa ${insight.remainingDays} hr)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: PastelColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          IdFormatters.rupiah(insight.safeDailyAllowance),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: PastelColors.mintDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: PastelColors.softSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PastelColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rata-rata / hari',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: PastelColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          IdFormatters.rupiah(insight.avgDailySpend),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: PastelColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              cmpText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: PastelColors.muted,
              ),
            ),
            if (insight.safeDailyFromBudget != null) ...[
              const SizedBox(height: 4),
              Text(
                'Dari sisa anggaran bulanan: ${IdFormatters.rupiah(insight.safeDailyFromBudget!)} / hari',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PastelColors.savings,
                ),
              ),
            ],
            if (!compact && insight.topCategoryChanges.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Perubahan Kategori Terbesar (vs bulan lalu)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: PastelColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              for (final ch in insight.topCategoryChanges)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(ch.category.icon, size: 16, color: ch.category.color),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          ch.category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: PastelColors.ink,
                          ),
                        ),
                      ),
                      Text(
                        '${ch.delta > 0 ? "+" : ""}${IdFormatters.rupiah(ch.delta)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: ch.delta > 0
                              ? PastelColors.expense
                              : PastelColors.income,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 4. Split Bill / Patungan -> Auto Piutang Sheet
// =============================================================================

Future<void> showSplitBillSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _SplitBillSheetBody(store: store),
  );
}

class _FriendEntry {
  _FriendEntry({required this.name}) : amountCtrl = TextEditingController();
  final String name;
  final TextEditingController amountCtrl;
}

class _SplitBillSheetBody extends StatefulWidget {
  const _SplitBillSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_SplitBillSheetBody> createState() => _SplitBillSheetBodyState();
}

class _SplitBillSheetBodyState extends State<_SplitBillSheetBody> {
  final _descCtrl = TextEditingController();
  final _totalCtrl = TextEditingController();
  final _friendNameCtrl = TextEditingController();
  final _myCustomCtrl = TextEditingController();
  final List<_FriendEntry> _friends = [];

  late String _categoryId;
  late String _walletId;
  bool _equalSplit = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categoryId = 'makan';
    _walletId = widget.store.defaultWalletId;
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _totalCtrl.dispose();
    _friendNameCtrl.dispose();
    _myCustomCtrl.dispose();
    for (final f in _friends) {
      f.amountCtrl.dispose();
    }
    super.dispose();
  }

  void _formatCtrl(TextEditingController ctrl, String raw) {
    final parsed = IdFormatters.parseRupiahInput(raw);
    final fmt = parsed > 0 ? IdFormatters.digitsWithDots(parsed) : '';
    if (fmt != raw) {
      ctrl.value = TextEditingValue(
        text: fmt,
        selection: TextSelection.collapsed(offset: fmt.length),
      );
    }
    setState(() => _error = null);
  }

  void _addFriend() {
    final name = _friendNameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _friends.add(_FriendEntry(name: name));
      _friendNameCtrl.clear();
      _error = null;
    });
  }

  (int myShare, List<SplitFriendShare> friendShares) _computeSplit() {
    final total = IdFormatters.parseRupiahInput(_totalCtrl.text);
    if (_friends.isEmpty) {
      return (total, const []);
    }
    if (_equalSplit) {
      final people = _friends.length + 1;
      final each = (total / people).floor();
      final remainder = total - (each * people);
      final myShare = each + remainder;
      final shares = _friends
          .map((f) => SplitFriendShare(name: f.name, amount: each))
          .toList();
      return (myShare, shares);
    } else {
      final myShare = IdFormatters.parseRupiahInput(_myCustomCtrl.text);
      final shares = _friends
          .map(
            (f) => SplitFriendShare(
              name: f.name,
              amount: IdFormatters.parseRupiahInput(f.amountCtrl.text),
            ),
          )
          .toList();
      return (myShare, shares);
    }
  }

  Future<void> _submit() async {
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      setState(() => _error = 'Isi keterangan patungan terlebih dulu.');
      return;
    }
    if (_friends.isEmpty) {
      setState(() => _error = 'Tambahkan minimal 1 teman patungan.');
      return;
    }
    final (myShare, friendShares) = _computeSplit();
    final friendsTotal = friendShares.fold<int>(0, (s, f) => s + f.amount);
    if (myShare <= 0 && friendsTotal <= 0) {
      setState(() => _error = 'Masukkan nominal tagihan yang valid.');
      return;
    }
    if (friendsTotal <= 0) {
      setState(() => _error = 'Nominal patungan teman harus lebih dari Rp 0.');
      return;
    }

    HapticFeedback.mediumImpact();
    await widget.store.addSplitBill(
      description: desc,
      myShare: myShare,
      friendShares: friendShares,
      categoryId: _categoryId,
      walletId: _walletId,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Patungan "$desc" dicatat + ${friendShares.where((f) => f.amount > 0).length} piutang dibuat.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.store.categoriesForType(TransactionType.expense);
    final wallets = widget.store.wallets;
    final (myShare, friendShares) = _computeSplit();
    final friendsTotal = friendShares.fold<int>(0, (s, f) => s + f.amount);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: PastelColors.cardBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Patungan / Split Bill',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PastelColors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Catat pengeluaran + buat piutang otomatis ke tiap teman (jatuh tempo +7 hari).',
              style: TextStyle(
                fontSize: 12.5,
                color: PastelColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _descCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Keterangan (mis. Makan Malam Bareng)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('Bagi Rata')),
                ButtonSegment(value: false, label: Text('Nominal Kustom')),
              ],
              selected: {_equalSplit},
              onSelectionChanged: (s) => setState(() => _equalSplit = s.first),
            ),
            const SizedBox(height: 10),
            if (_equalSplit)
              TextField(
                controller: _totalCtrl,
                keyboardType: TextInputType.number,
                onChanged: (v) => _formatCtrl(_totalCtrl, v),
                decoration: const InputDecoration(
                  labelText: 'Total Tagihan',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              )
            else
              TextField(
                controller: _myCustomCtrl,
                keyboardType: TextInputType.number,
                onChanged: (v) => _formatCtrl(_myCustomCtrl, v),
                decoration: const InputDecoration(
                  labelText: 'Bagian Saya',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: cats.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : cats.first.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    items: cats
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              c.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _categoryId = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: wallets.any((w) => w.id == _walletId)
                        ? _walletId
                        : wallets.first.id,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Dompet Pembayar',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    items: wallets
                        .map(
                          (w) => DropdownMenuItem(
                            value: w.id,
                            child: Text(
                              w.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _walletId = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _friendNameCtrl,
                    textCapitalization: TextCapitalization.words,
                    onSubmitted: (_) => _addFriend(),
                    decoration: const InputDecoration(
                      labelText: 'Tambah Nama Teman',
                      hintText: 'mis. Budi',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _addFriend,
                  style: FilledButton.styleFrom(
                    backgroundColor: PastelColors.mintDeep,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                  ),
                  child: const Text('Tambah'),
                ),
              ],
            ),
            if (_friends.isNotEmpty) ...[
              const SizedBox(height: 10),
              if (_equalSplit)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(_friends.length, (i) {
                    final f = _friends[i];
                    return InputChip(
                      label: Text(f.name),
                      onDeleted: () {
                        setState(() {
                          f.amountCtrl.dispose();
                          _friends.removeAt(i);
                        });
                      },
                    );
                  }),
                )
              else
                Column(
                  children: List.generate(_friends.length, (i) {
                    final f = _friends[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              f.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: PastelColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: f.amountCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (v) => _formatCtrl(f.amountCtrl, v),
                              decoration: const InputDecoration(
                                prefixText: 'Rp ',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                f.amountCtrl.dispose();
                                _friends.removeAt(i);
                              });
                            },
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: PastelColors.muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
            ],
            if (_friends.isNotEmpty && (myShare > 0 || friendsTotal > 0)) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: PastelColors.softSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: PastelColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Patungan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: PastelColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• Bagian saya: ${IdFormatters.rupiahRaw(myShare)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PastelColors.ink,
                      ),
                    ),
                    Text(
                      '• Talangan teman: ${IdFormatters.rupiahRaw(friendsTotal)} (kategori Lainnya)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PastelColors.ink,
                      ),
                    ),
                    Text(
                      '• Auto Piutang (+7 hari): ${friendShares.map((f) => "${f.name} ${IdFormatters.rupiahRaw(f.amount)}").join(", ")}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PastelColors.mintDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: PastelColors.expense,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.receipt_long_rounded, size: 18),
              label: const Text(
                'Simpan Patungan & Buat Piutang',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: PastelColors.mintDeep,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 5. Backup & Restore JSON Sheet
// =============================================================================

Future<void> showBackupRestoreSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _BackupRestoreSheetBody(store: store),
  );
}

class _BackupRestoreSheetBody extends StatefulWidget {
  const _BackupRestoreSheetBody({required this.store});

  final FinanceStore store;

  @override
  State<_BackupRestoreSheetBody> createState() =>
      _BackupRestoreSheetBodyState();
}

class _BackupRestoreSheetBodyState extends State<_BackupRestoreSheetBody> {
  final _restoreCtrl = TextEditingController();
  String? _statusMsg;
  bool _isError = false;

  @override
  void dispose() {
    _restoreCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyBackup() async {
    final json = widget.store.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    setState(() {
      _statusMsg =
          'Backup JSON disalin (${widget.store.transactions.length} transaksi, ${widget.store.debts.length} hutang/piutang, ${widget.store.savingsGoals.length} tabungan). Simpan di Catatan/Drive.';
      _isError = false;
    });
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty) {
      setState(() {
        _statusMsg = 'Clipboard kosong.';
        _isError = true;
      });
      return;
    }
    setState(() {
      _restoreCtrl.text = text;
      _statusMsg = null;
      _isError = false;
    });
  }

  Future<void> _restoreBackup() async {
    final raw = _restoreCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _statusMsg = 'Tempel teks JSON backup terlebih dulu.';
        _isError = true;
      });
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pulihkan data dari Backup JSON?'),
        content: const Text(
          'Data lokal saat ini (transaksi, dompet, hutang, tabungan, anggaran, rutin) akan diganti dengan isi backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PastelColors.mintDeep,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final summary = await widget.store.importBackupJson(raw);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Backup dipulihkan: ${summary.transactions} transaksi, ${summary.debts} hutang/piutang, ${summary.savingsGoals} tabungan.',
          ),
        ),
      );
    } on FormatException catch (e) {
      setState(() {
        _statusMsg = e.message;
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: PastelColors.cardBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Backup & Restore JSON',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: PastelColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Cadangkan seluruh data lokal dalam format JSON via clipboard, atau pulihkan dari teks backup kapan saja.',
              style: TextStyle(
                fontSize: 12.5,
                color: PastelColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _copyBackup,
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text(
                'Salin Backup JSON ke Clipboard',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: PastelColors.mintDeep,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pulihkan dari Backup JSON',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: PastelColors.ink,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _pasteClipboard,
                  icon: const Icon(Icons.paste_rounded, size: 16),
                  label: const Text('Tempel'),
                ),
              ],
            ),
            TextField(
              controller: _restoreCtrl,
              maxLines: 5,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
              decoration: const InputDecoration(
                hintText: '{"app": "CatatUang", "version": 2, ...}',
                border: OutlineInputBorder(),
              ),
            ),
            if (_statusMsg != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMsg!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _isError ? PastelColors.expense : PastelColors.income,
                ),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _restoreBackup,
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: const Text(
                'Pulihkan Data Lokal',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 6. Pengingat Harian & Jatuh Tempo Sheet
// =============================================================================

Future<void> showReminderSettingsSheet(
  BuildContext context, {
  required FinanceStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PastelColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _ReminderSettingsSheetBody(store: store),
  );
}

class _ReminderSettingsSheetBody extends StatelessWidget {
  const _ReminderSettingsSheetBody({required this.store});

  final FinanceStore store;

  String _formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final upcoming = store.upcomingDueItems();
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: PastelColors.cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pengingat Transaksi & Jatuh Tempo',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: PastelColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Notifikasi lokal di perangkat agar catatan harian, tagihan rutin, dan hutang/piutang tidak terlewat.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: PastelColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Material(
                  color: PastelColors.softSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: PastelColors.cardBorder),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(
                          'Pengingat Harian',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PastelColors.ink,
                          ),
                        ),
                        subtitle: Text(
                          'Pukul ${_formatTime(store.reminderHour, store.reminderMinute)} · "Sudah catat transaksi hari ini?"',
                          style: TextStyle(
                            fontSize: 12,
                            color: PastelColors.muted,
                          ),
                        ),
                        value: store.dailyReminderEnabled,
                        onChanged: (v) =>
                            store.updateReminderSettings(dailyEnabled: v),
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.schedule_rounded,
                          color: PastelColors.mintDeep,
                        ),
                        title: Text(
                          'Jam Pengingat Harian',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: PastelColors.ink,
                          ),
                        ),
                        trailing: Text(
                          _formatTime(store.reminderHour, store.reminderMinute),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: PastelColors.mintDeep,
                          ),
                        ),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: store.reminderHour,
                              minute: store.reminderMinute,
                            ),
                          );
                          if (picked != null) {
                            await store.updateReminderSettings(
                              hour: picked.hour,
                              minute: picked.minute,
                            );
                          }
                        },
                      ),
                      Divider(height: 1, color: PastelColors.cardBorder),
                      SwitchListTile(
                        title: Text(
                          'Tagihan Rutin (H-1)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PastelColors.ink,
                          ),
                        ),
                        subtitle: Text(
                          'Ingatkan jam 09:00 sehari sebelum tanggal tagihan',
                          style: TextStyle(
                            fontSize: 12,
                            color: PastelColors.muted,
                          ),
                        ),
                        value: store.billReminderEnabled,
                        onChanged: (v) =>
                            store.updateReminderSettings(billEnabled: v),
                      ),
                      Divider(height: 1, color: PastelColors.cardBorder),
                      SwitchListTile(
                        title: Text(
                          'Jatuh Tempo Hutang & Piutang (H-1)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PastelColors.ink,
                          ),
                        ),
                        subtitle: Text(
                          'Ingatkan jam 09:00 sehari sebelum jatuh tempo',
                          style: TextStyle(
                            fontSize: 12,
                            color: PastelColors.muted,
                          ),
                        ),
                        value: store.debtReminderEnabled,
                        onChanged: (v) =>
                            store.updateReminderSettings(debtEnabled: v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Jatuh Tempo Terdekat (≤ 3 hari)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: PastelColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (upcoming.isEmpty)
                  Text(
                    'Tidak ada tagihan atau hutang jatuh tempo dalam 3 hari ke depan.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: PastelColors.muted,
                    ),
                  )
                else
                  for (final item in upcoming)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: PastelColors.softSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: PastelColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            item.kind == 'recurring'
                                ? Icons.event_repeat_rounded
                                : Icons.handshake_rounded,
                            size: 18,
                            color: PastelColors.savings,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: PastelColors.ink,
                                  ),
                                ),
                                Text(
                                  item.daysUntilDue == 0
                                      ? 'Jatuh tempo hari ini'
                                      : item.daysUntilDue < 0
                                          ? 'Terlambat ${item.daysUntilDue.abs()} hari'
                                          : 'H-${item.daysUntilDue} · ${IdFormatters.shortDate(item.dueDate)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: PastelColors.muted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            IdFormatters.rupiah(item.amount),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: PastelColors.ink,
                            ),
                          ),
                        ],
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
