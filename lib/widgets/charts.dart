import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';

class ExpenseDonutChart extends StatelessWidget {
  const ExpenseDonutChart({
    super.key,
    required this.items,
    required this.totalExpense,
  });

  final List<CategoryBreakdown> items;
  final int totalExpense;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty || totalExpense <= 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(
            'Belum ada pengeluaran pada periode ini.',
            style: TextStyle(color: PastelColors.muted),
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 196,
          width: 196,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 780),
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(196, 196),
                    painter: _DonutPainter(items: items, progress: progress),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Total Keluar',
                        style: TextStyle(
                          fontSize: 12,
                          color: PastelColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        IdFormatters.compactRupiah(
                          (totalExpense * progress).round(),
                        ),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: PastelColors.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        ...items.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: item.category.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    item.category.icon,
                    color: item.category.color,
                    size: 19,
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
                              item.category.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: PastelColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            IdFormatters.rupiah(item.total),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: PastelColors.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0,
                                  end: (item.percentage / 100).clamp(0.0, 1.0),
                                ),
                                duration: const Duration(milliseconds: 680),
                                curve: Curves.easeOutCubic,
                                builder: (context, val, _) {
                                  return LinearProgressIndicator(
                                    value: val,
                                    minHeight: 7,
                                    backgroundColor: const Color(0xFFF3ECE2),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      item.category.color,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 42,
                            child: Text(
                              '${item.percentage.toStringAsFixed(0)}%',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PastelColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.items, required this.progress});

  final List<CategoryBreakdown> items;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 14;
    const strokeWidth = 24.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = const Color(0xFFF3ECE2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    double startAngle = -math.pi / 2;
    const gap = 0.035;

    for (final item in items) {
      final sweep = (item.percentage / 100) * (2 * math.pi) * progress;
      if (sweep <= 0.005) continue;
      final drawSweep = items.length > 1 ? math.max(0.02, sweep - gap) : sweep;
      final paint = Paint()
        ..color = item.category.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, drawSweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.items != items || oldDelegate.progress != progress;
  }
}

class WeeklyCashflowBarChart extends StatelessWidget {
  const WeeklyCashflowBarChart({
    super.key,
    required this.points,
  });

  final List<DailyCashflowPoint> points;

  @override
  Widget build(BuildContext context) {
    int maxVal = 0;
    for (final p in points) {
      if (p.income > maxVal) maxVal = p.income;
      if (p.expense > maxVal) maxVal = p.expense;
    }

    if (maxVal == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(
            'Belum ada aktivitas 7 hari terakhir.',
            style: TextStyle(color: PastelColors.muted),
          ),
        ),
      );
    }

    return Column(
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _LegendDot(color: PastelColors.income, label: 'Pemasukan'),
            SizedBox(width: 14),
            _LegendDot(color: PastelColors.expense, label: 'Pengeluaran'),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 170,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: points.map((p) {
              final incomeFrac = p.income / maxVal;
              final expenseFrac = p.expense / maxVal;
              return Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _BarStick(
                              fraction: incomeFrac,
                              color: PastelColors.income,
                            ),
                            const SizedBox(width: 4),
                            _BarStick(
                              fraction: expenseFrac,
                              color: PastelColors.expense,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      IdFormatters.dayShort(p.date),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: PastelColors.ink,
                      ),
                    ),
                    Text(
                      '${p.date.day}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: PastelColors.muted,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _BarStick extends StatelessWidget {
  const _BarStick({
    required this.fraction,
    required this.color,
  });

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final targetHeight =
        fraction <= 0 ? 5.0 : (fraction * 124).clamp(10.0, 124.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 5.0, end: targetHeight),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutBack,
      builder: (context, h, _) {
        return Container(
          width: 11,
          height: h.clamp(4.0, 124.0),
          decoration: BoxDecoration(
            color: fraction <= 0 ? const Color(0xFFF3ECE2) : color,
            borderRadius: BorderRadius.circular(99),
          ),
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: PastelColors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
