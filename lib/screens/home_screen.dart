import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../widgets/animated_icons.dart';
import '../widgets/family_book_sheet.dart';
import '../widgets/receipt_scanner_sheet.dart';
import '../widgets/transaction_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.onJumpToTab,
  });

  final FinanceStore store;
  final ValueChanged<int> onJumpToTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PeriodFilter _period = PeriodFilter.monthly;
  DateTime _anchorDate = DateTime.now();
  TransactionType? _typeFilter;

  void _stepDate(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_period == PeriodFilter.daily) {
        _anchorDate = _anchorDate.add(Duration(days: delta));
      } else if (_period == PeriodFilter.monthly) {
        _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + delta, 1);
      }
    });
  }

  String _periodLabel() {
    switch (_period) {
      case PeriodFilter.daily:
        return IdFormatters.groupDateLabel(_anchorDate);
      case PeriodFilter.monthly:
        return IdFormatters.monthYear(_anchorDate);
      case PeriodFilter.all:
        return 'Semua Waktu';
    }
  }

  Future<void> _scanReceiptFlow() async {
    HapticFeedback.lightImpact();
    final parsed = await showReceiptScannerSheet(context);
    if (parsed == null || !mounted) return;
    await showTransactionSheet(
      context,
      store: widget.store,
      prefillReceipt: parsed,
    );
  }

  Future<void> _confirmDelete(FinanceTransaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Text(
          '${tx.category.label} sebesar ${IdFormatters.rupiah(tx.amount)} akan dihapus.',
        ),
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
    if (confirmed == true) {
      await widget.store.deleteTransaction(tx.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final periodItems = widget.store.filteredTransactions(
      period: _period,
      anchorDate: _anchorDate,
    );
    final visibleItems = _typeFilter == null
        ? periodItems
        : periodItems.where((t) => t.type == _typeFilter).toList();

    final periodIncome =
        widget.store.sumByType(periodItems, TransactionType.income);
    final periodExpense =
        widget.store.sumByType(periodItems, TransactionType.expense);
    final netBalance = widget.store.totalBalance;

    final activeBook = widget.store.activeBook;
    final bookTitle = activeBook?.name ?? 'Buku Lokal';

    final grouped = <String, List<FinanceTransaction>>{};
    for (final tx in visibleItems) {
      final key =
          '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}';
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    final groupKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return RefreshIndicator(
      color: PastelColors.mintDeep,
      onRefresh: () => widget.store.syncNow(),
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: PastelColors.creamBg,
            surfaceTintColor: Colors.transparent,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'CatatUang',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                    color: PastelColors.ink,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Baca Nota',
                onPressed: _scanReceiptFlow,
                icon: const AnimatedScanReceiptIcon(size: 22),
              ),
              IconButton(
                tooltip: 'Buku Keluarga Suami–Istri',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  showFamilyBookSheet(context, store: widget.store);
                },
                icon: Icon(
                  widget.store.isUsingSharedCloudBook
                      ? Icons.cloud_done_rounded
                      : Icons.people_alt_rounded,
                  color: widget.store.isUsingSharedCloudBook
                      ? PastelColors.mintDeep
                      : PastelColors.muted,
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_horiz_rounded,
                  color: PastelColors.ink,
                ),
                onSelected: (val) async {
                  if (val == 'sample') {
                    await widget.store.loadSampleData();
                  } else if (val == 'clear') {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Reset semua data?'),
                        content: const Text(
                          'Semua transaksi, hutang, dan tabungan akan dihapus permanen.',
                        ),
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
                            child: const Text('Hapus Semua'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) await widget.store.clearAllData();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'sample',
                    child: Text('Isi Data Contoh'),
                  ),
                  PopupMenuItem(
                    value: 'clear',
                    child: Text('Reset Semua Data'),
                  ),
                ],
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Family Book & Animated Baca Nota pill bar
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            showFamilyBookSheet(context, store: widget.store);
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: PastelColors.cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border:
                                  Border.all(color: PastelColors.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: PastelColors.mintSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    widget.store.isUsingSharedCloudBook
                                        ? Icons.people_alt_rounded
                                        : Icons.book_rounded,
                                    size: 14,
                                    color: PastelColors.mintDeep,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '$bookTitle · ${widget.store.familyRole}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: PastelColors.ink,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: PastelColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _scanReceiptFlow,
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: PastelColors.skyMint,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: PastelColors.mintPrimary
                                  .withValues(alpha: 0.28),
                            ),
                          ),
                          child: const Row(
                            children: [
                              AnimatedScanReceiptIcon(size: 18),
                              SizedBox(width: 6),
                              Text(
                                'Baca Nota',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: PastelColors.mintDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Playful Pastel Hero Card with animated mascot & count-up balance
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          PastelColors.peachStart,
                          PastelColors.blushEnd,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: const Color(0xFFF6D5C8),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF4A29E).withValues(alpha: 0.18),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Total Saldo Bersih',
                                    style: TextStyle(
                                      color: PastelColors.muted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  AnimatedBalanceText(
                                    amount: netBalance,
                                    style: const TextStyle(
                                      color: PastelColors.ink,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const AnimatedPastelMascot(size: 62),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _HeroMiniStat(
                                icon: Icons.arrow_downward_rounded,
                                badgeBg: PastelColors.incomeSoft,
                                iconColor: PastelColors.income,
                                label: 'Pemasukan',
                                value: IdFormatters.rupiah(periodIncome),
                                valueColor: PastelColors.income,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _HeroMiniStat(
                                icon: Icons.arrow_upward_rounded,
                                badgeBg: PastelColors.expenseSoft,
                                iconColor: PastelColors.expense,
                                label: 'Pengeluaran',
                                value: IdFormatters.rupiah(periodExpense),
                                valueColor: PastelColors.expense,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Pastel Quick Summary Cards
                  Row(
                    children: [
                      Expanded(
                        child: _QuickSummaryCard(
                          icon: Icons.savings_rounded,
                          bgColor: PastelColors.butterYellow,
                          color: PastelColors.savings,
                          label: 'Tabungan',
                          value: IdFormatters.compactRupiah(
                            widget.store.totalSavings,
                          ),
                          onTap: () => widget.onJumpToTab(3),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickSummaryCard(
                          icon: Icons.handshake_rounded,
                          bgColor: PastelColors.lavenderSoft,
                          color: const Color(0xFF7C3AED),
                          label: 'Sisa Hutang',
                          value: IdFormatters.compactRupiah(
                            widget.store.totalRemainingOwe,
                          ),
                          onTap: () => widget.onJumpToTab(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickSummaryCard(
                          icon: Icons.payments_rounded,
                          bgColor: PastelColors.mintSoft,
                          color: PastelColors.income,
                          label: 'Piutang',
                          value: IdFormatters.compactRupiah(
                            widget.store.totalRemainingOwedToMe,
                          ),
                          onTap: () => widget.onJumpToTab(2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Period Filter
                  SegmentedButton<PeriodFilter>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: PeriodFilter.daily,
                        label: Text('Harian'),
                      ),
                      ButtonSegment(
                        value: PeriodFilter.monthly,
                        label: Text('Bulanan'),
                      ),
                      ButtonSegment(
                        value: PeriodFilter.all,
                        label: Text('Semua'),
                      ),
                    ],
                    selected: {_period},
                    onSelectionChanged: (set) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _period = set.first;
                        _anchorDate = DateTime.now();
                      });
                    },
                  ),
                  if (_period != PeriodFilter.all) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: PastelColors.cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: PastelColors.cardBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () => _stepDate(-1),
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Text(
                            _periodLabel(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: PastelColors.ink,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _stepDate(1),
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Type Filter chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _FilterChipPill(
                        label: 'Semua (${periodItems.length})',
                        selected: _typeFilter == null,
                        onTap: () => setState(() => _typeFilter = null),
                      ),
                      _FilterChipPill(
                        label: 'Keluar',
                        selected: _typeFilter == TransactionType.expense,
                        onTap: () => setState(
                          () => _typeFilter = TransactionType.expense,
                        ),
                      ),
                      _FilterChipPill(
                        label: 'Masuk',
                        selected: _typeFilter == TransactionType.income,
                        onTap: () => setState(
                          () => _typeFilter = TransactionType.income,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (visibleItems.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const AnimatedPastelMascot(size: 76),
                    const SizedBox(height: 12),
                    const Text(
                      'Belum ada transaksi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: PastelColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tekan + Catat atau Baca Nota untuk mulai mencatat pemasukan & pengeluaran bersama.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: PastelColors.muted, height: 1.4),
                    ),
                    if (widget.store.transactions.isEmpty) ...[
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () => widget.store.loadSampleData(),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: const Text('Coba dengan Data Contoh'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              sliver: SliverList.builder(
                itemCount: groupKeys.length,
                itemBuilder: (ctx, idx) {
                  final key = groupKeys[idx];
                  final items = grouped[key]!;
                  final groupDate = items.first.date;
                  final dayNet = items.fold<int>(
                    0,
                    (sum, tx) =>
                        sum +
                        (tx.type == TransactionType.income
                            ? tx.amount
                            : -tx.amount),
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  IdFormatters.groupDateLabel(groupDate),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: PastelColors.muted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                IdFormatters.rupiah(dayNet, showSign: true),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: dayNet >= 0
                                      ? PastelColors.income
                                      : PastelColors.expense,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: PastelColors.cardBg,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: PastelColors.cardBorder),
                          ),
                          child: Column(
                            children: [
                              for (int i = 0; i < items.length; i++) ...[
                                _TransactionRow(
                                  tx: items[i],
                                  onTap: () => showTransactionSheet(
                                    context,
                                    store: widget.store,
                                    existing: items[i],
                                  ),
                                  onDelete: () => _confirmDelete(items[i]),
                                ),
                                if (i < items.length - 1)
                                  const Divider(
                                    height: 1,
                                    indent: 66,
                                    color: Color(0xFFF6EFE6),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({
    required this.icon,
    required this.badgeBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final IconData icon;
  final Color badgeBg;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: PastelColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSummaryCard extends StatelessWidget {
  const _QuickSummaryCard({
    required this.icon,
    required this.bgColor,
    required this.color,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final Color bgColor;
  final Color color;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: bgColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: PastelColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: PastelColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(99),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? PastelColors.ink : PastelColors.cardBg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? PastelColors.ink : PastelColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : PastelColors.muted,
          ),
        ),
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.tx,
    required this.onTap,
    required this.onDelete,
  });

  final FinanceTransaction tx;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cat = tx.category;
    final isIncome = tx.type == TransactionType.income;
    final showRoleBadge = tx.addedByRole == FamilyRoles.suami ||
        tx.addedByRole == FamilyRoles.istri;
    final roleColor = FamilyRoles.colorFor(tx.addedByRole);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: cat.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(cat.icon, color: cat.color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          cat.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: PastelColors.ink,
                          ),
                        ),
                      ),
                      if (showRoleBadge) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: roleColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            tx.addedByRole,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: roleColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (tx.note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      tx.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PastelColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              IdFormatters.rupiah(
                isIncome ? tx.amount : -tx.amount,
                showSign: true,
              ),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: isIncome ? PastelColors.income : PastelColors.expense,
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: Color(0xFFB5A79D),
              ),
              onPressed: onDelete,
              tooltip: 'Hapus',
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
