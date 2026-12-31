import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../widgets/animated_icons.dart';
import '../widgets/debt_sheets.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key, required this.store});

  final FinanceStore store;

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  DebtType? _filter;
  bool _showSettled = true;

  Future<void> _confirmDelete(DebtRecord d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus catatan hutang?'),
        content: Text('Catatan dengan ${d.personName} akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PastelColors.expense,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.store.deleteDebt(d.id);
  }

  @override
  Widget build(BuildContext context) {
    final debts = widget.store.debts.where((d) {
      if (_filter != null && d.type != _filter) return false;
      if (!_showSettled && d.isSettled) return false;
      return true;
    }).toList();

    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          pinned: true,
          backgroundColor: PastelColors.creamBg,
          surfaceTintColor: Colors.transparent,
          title: Text(
            'Hutang & Piutang',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: PastelColors.ink,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _DebtSummaryCard(
                        title: 'Hutang Saya',
                        subtitle: 'Harus dibayar',
                        amount: widget.store.totalRemainingOwe,
                        bg: PastelColors.expenseSoft,
                        color: PastelColors.expense,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DebtSummaryCard(
                        title: 'Piutang',
                        subtitle: 'Akan diterima',
                        amount: widget.store.totalRemainingOwedToMe,
                        bg: PastelColors.incomeSoft,
                        color: PastelColors.income,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: const Text('Semua'),
                              selected: _filter == null,
                              onSelected: (_) => setState(() => _filter = null),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Hutang Saya'),
                              selected: _filter == DebtType.owe,
                              onSelected: (_) =>
                                  setState(() => _filter = DebtType.owe),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Piutang'),
                              selected: _filter == DebtType.owedToMe,
                              onSelected: (_) =>
                                  setState(() => _filter = DebtType.owedToMe),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _showSettled
                          ? 'Sembunyikan yang lunas'
                          : 'Tampilkan yang lunas',
                      onPressed: () =>
                          setState(() => _showSettled = !_showSettled),
                      icon: Icon(
                        _showSettled
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        color: PastelColors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (debts.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedPastelMascot(size: 74),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada catatan hutang / piutang',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: PastelColors.ink,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Catat pinjaman atau piutang agar cicilan dan tanggal jatuh temponya mudah dipantau.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PastelColors.muted, height: 1.4),
                  ),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            sliver: SliverList.separated(
              itemCount: debts.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) {
                final d = debts[i];
                final isOwe = d.type == DebtType.owe;
                final accent = d.isSettled
                    ? PastelColors.muted
                    : (isOwe ? PastelColors.expense : PastelColors.income);

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: PastelColors.cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: d.isOverdue
                          ? const Color(0xFFFCA5A5)
                          : PastelColors.cardBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isOwe
                                  ? Icons.arrow_upward_rounded
                                  : Icons.arrow_downward_rounded,
                              color: accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        d.personName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                          color: PastelColors.ink,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: d.isSettled
                                            ? PastelColors.incomeSoft
                                            : accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        d.isSettled
                                            ? 'Lunas!'
                                            : (isOwe ? 'Hutang' : 'Piutang'),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: d.isSettled
                                              ? PastelColors.income
                                              : accent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (d.note.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    d.note,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: PastelColors.muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Sisa Tagihan',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: PastelColors.muted,
                                ),
                              ),
                              Text(
                                IdFormatters.rupiah(d.remainingAmount),
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Total Awal',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: PastelColors.muted,
                                ),
                              ),
                              Text(
                                IdFormatters.rupiah(d.totalAmount),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: PastelColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: d.progress),
                          duration: const Duration(milliseconds: 520),
                          curve: Curves.easeOutCubic,
                          builder: (context, val, _) {
                            return LinearProgressIndicator(
                              value: val,
                              minHeight: 8,
                              backgroundColor: const Color(0xFFF3ECE2),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                d.isSettled ? PastelColors.income : accent,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Terbayar ${(d.progress * 100).toStringAsFixed(0)}% (${IdFormatters.compactRupiah(d.paidAmount)})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: PastelColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (d.dueDate != null) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                d.isOverdue
                                    ? 'Lewat tempo: ${IdFormatters.shortDate(d.dueDate!)}'
                                    : 'Tempo: ${IdFormatters.shortDate(d.dueDate!)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: d.isOverdue
                                      ? PastelColors.expense
                                      : PastelColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (!d.isSettled)
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () => showDebtPaymentSheet(
                                  context,
                                  store: widget.store,
                                  record: d,
                                ),
                                icon:
                                    const Icon(Icons.payments_rounded, size: 17),
                                label: Text(
                                  isOwe ? 'Bayar / Cicil' : 'Terima Bayar',
                                ),
                              ),
                            ),
                          if (!d.isSettled) const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Ubah',
                            onPressed: () => showDebtFormSheet(
                              context,
                              store: widget.store,
                              existing: d,
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            onPressed: () => _confirmDelete(d),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: Color(0xFFB5A79D),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _DebtSummaryCard extends StatelessWidget {
  const _DebtSummaryCard({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.bg,
    required this.color,
  });

  final String title;
  final String subtitle;
  final int amount;
  final Color bg;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: bg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: PastelColors.ink,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: PastelColors.muted),
          ),
          const SizedBox(height: 8),
          Text(
            IdFormatters.rupiah(amount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
