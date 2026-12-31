import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../widgets/charts.dart';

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
    final weeklyPoints = widget.store.last7DaysCashflow();

    final savingsRate =
        totalIncome > 0 ? ((net / totalIncome) * 100).clamp(-100.0, 100.0) : 0.0;

    return CustomScrollView(
      slivers: [
        const SliverAppBar(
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
                        _period == PeriodFilter.daily
                            ? IdFormatters.groupDateLabel(_anchorDate)
                            : IdFormatters.monthYear(_anchorDate),
                        style: const TextStyle(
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
                          const Text(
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
                          const Text(
                            'Rasio Hemat',
                            style: TextStyle(
                              fontSize: 11,
                              color: PastelColors.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${savingsRate.toStringAsFixed(0)}%',
                            style: const TextStyle(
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
            style: const TextStyle(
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
  });

  final String title;
  final String subtitle;
  final Widget child;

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
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PastelColors.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12.5,
              color: PastelColors.muted,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}
