import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../widgets/charts.dart';
import '../widgets/feature_sheets.dart';
import '../widgets/smart_tools_sheets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.store});

  final FinanceStore store;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  PeriodFilter _period = PeriodFilter.monthly;
  DateTime _anchorDate = DateTime.now();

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

  @override
  Widget build(BuildContext context) {
    final items = widget.store.filteredTransactions(
      period: _period,
      anchorDate: _anchorDate,
    );
    final totalIncome = widget.store.sumByType(items, TransactionType.income);
    final totalExpense = widget.store.sumByType(items, TransactionType.expense);
    final net = totalIncome - totalExpense;
    final breakdown = widget.store.expenseBreakdown(items);
    final roleSplits = widget.store.roleSplitSummary(items);
    final budgetStatuses = widget.store.budgetStatusesForMonth(_anchorDate);
    final weeklyPoints = widget.store.last7DaysCashflow();

    final savingsRate =
        totalIncome > 0 ? ((net / totalIncome) * 100).clamp(-100.0, 100.0) : 0.0;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: PastelColors.creamBg,
          surfaceTintColor: Colors.transparent,
          title: Text(
            'Statistik & Grafik',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: PastelColors.ink,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Ekspor Laporan',
              onPressed: () => showExportReportSheet(
                context,
                store: widget.store,
                transactions: items,
                periodLabel: _periodLabel(),
              ),
              icon: Icon(
                Icons.download_rounded,
                color: PastelColors.mintDeep,
              ),
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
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
                onSelectionChanged: (s) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _period = s.first;
                    _anchorDate = DateTime.now();
                  });
                },
              ),
              if (_period != PeriodFilter.all) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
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
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Pemasukan',
                      value: IdFormatters.rupiah(totalIncome),
                      bg: PastelColors.incomeSoft,
                      accent: PastelColors.income,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Pengeluaran',
                      value: IdFormatters.rupiah(totalExpense),
                      bg: PastelColors.expenseSoft,
                      accent: PastelColors.expense,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: PastelColors.cardBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: PastelColors.cardBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Selisih Arus Kas',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: PastelColors.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            IdFormatters.rupiah(net, showSign: true),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: net >= 0
                                  ? PastelColors.income
                                  : PastelColors.expense,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PastelColors.butterYellow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Rasio Hemat',
                            style: TextStyle(
                              fontSize: 11,
                              color: PastelColors.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${savingsRate.toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 15,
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
              const SizedBox(height: 16),

              // Insight Bulanan & Jatah Harian Aman
              MonthlyInsightCard(
                insight: widget.store.monthlyInsight(_anchorDate),
              ),
              const SizedBox(height: 16),

              // 6. Ringkasan Kontribusi Suami–Istri
              _ChartSectionCard(
                title: 'Ringkasan Suami–Istri',
                subtitle: 'Kontribusi pemasukan & pengeluaran per pencatat',
                child: roleSplits.isEmpty
                    ? Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Belum ada transaksi pada periode ini.',
                          style: TextStyle(color: PastelColors.muted),
                        ),
                      )
                    : Column(
                        children: roleSplits.map((sp) {
                          final roleColor = FamilyRoles.colorFor(sp.role);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: roleColor.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: roleColor.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${sp.role} · ${sp.transactionCount} transaksi',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13.5,
                                          color: roleColor,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${sp.expenseShare.toStringAsFixed(0)}% keluar',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: PastelColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Masuk: ${IdFormatters.rupiah(sp.income)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: PastelColors.income,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Keluar: ${IdFormatters.rupiah(sp.expense)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: PastelColors.expense,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: (sp.expenseShare / 100)
                                        .clamp(0.0, 1.0),
                                    minHeight: 6,
                                    backgroundColor: Colors.white,
                                    valueColor:
                                        AlwaysStoppedAnimation(roleColor),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(height: 16),

              // 2. Anggaran Bulanan (Budget Limit per Kategori)
              _ChartSectionCard(
                title: 'Anggaran Bulanan',
                subtitle:
                    'Batas pengeluaran per kategori · ${IdFormatters.monthYear(_anchorDate)}',
                trailing: TextButton(
                  onPressed: () => showBudgetsSheet(
                    context,
                    store: widget.store,
                    monthRef: _anchorDate,
                  ),
                  child: const Text(
                    'Atur',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                child: budgetStatuses.isEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Belum ada batas anggaran bulanan.',
                            style: TextStyle(
                              fontSize: 13,
                              color: PastelColors.muted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => showBudgetsSheet(
                              context,
                              store: widget.store,
                              monthRef: _anchorDate,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Buat Batas Anggaran'),
                          ),
                        ],
                      )
                    : Column(
                        children: budgetStatuses.map((st) {
                          final barColor = st.isOverBudget
                              ? PastelColors.expense
                              : st.isWarning
                                  ? PastelColors.savings
                                  : PastelColors.mintPrimary;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(st.category.icon,
                                        size: 16, color: st.category.color),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        st.category.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: PastelColors.ink,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${(st.ratio * 100).toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: barColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: st.ratio.clamp(0.0, 1.0),
                                    minHeight: 7,
                                    backgroundColor: const Color(0xFFF3ECE2),
                                    valueColor:
                                        AlwaysStoppedAnimation(barColor),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${IdFormatters.rupiah(st.spent)} / ${IdFormatters.rupiah(st.budget.monthlyLimit)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: PastelColors.muted,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      st.isOverBudget
                                          ? 'Lebih ${IdFormatters.compactRupiah(-st.remaining)}'
                                          : 'Sisa ${IdFormatters.compactRupiah(st.remaining)}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: st.isOverBudget
                                            ? PastelColors.expense
                                            : PastelColors.mintDeep,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(height: 16),
              _ChartSectionCard(
                title: 'Pengeluaran per Kategori',
                subtitle: 'Distribusi pengeluaran pada periode terpilih',
                child: ExpenseDonutChart(
                  items: breakdown,
                  totalExpense: totalExpense,
                ),
              ),
              const SizedBox(height: 16),
              _ChartSectionCard(
                title: 'Arus Kas 7 Hari Terakhir',
                subtitle: 'Perbandingan pemasukan & pengeluaran harian',
                child: WeeklyCashflowBarChart(points: weeklyPoints),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.bg,
    required this.accent,
  });

  final String label;
  final String value;
  final Color bg;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: bg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PastelColors.muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartSectionCard extends StatelessWidget {
  const _ChartSectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: PastelColors.cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: PastelColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: PastelColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: PastelColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
