import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../widgets/animated_icons.dart';
import '../widgets/savings_sheets.dart';

class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key, required this.store});

  final FinanceStore store;

  Future<void> _confirmDelete(BuildContext context, SavingsGoal goal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus target tabungan?'),
        content: Text('Target "${goal.name}" akan dihapus dari daftar.'),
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
    if (ok == true) await store.deleteSavingsGoal(goal.id);
  }

  @override
  Widget build(BuildContext context) {
    final goals = store.savingsGoals;
    final totalSaved = store.totalSavings;
    final totalTarget = goals.fold<int>(0, (sum, g) => sum + g.targetAmount);
    final overallProgress =
        totalTarget > 0 ? (totalSaved / totalTarget).clamp(0.0, 1.0) : 0.0;

    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          pinned: true,
          backgroundColor: PastelColors.creamBg,
          surfaceTintColor: Colors.transparent,
          title: Text(
            'Tabungan & Target',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: PastelColors.ink,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    PastelColors.butterYellow,
                    PastelColors.peachStart,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: const Color(0xFFF6DFA6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: PastelColors.savings.withValues(alpha: 0.16),
                    blurRadius: 16,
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
                              'Total Tabungan Terkumpul',
                              style: TextStyle(
                                color: PastelColors.muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            AnimatedBalanceText(
                              amount: totalSaved,
                              style: const TextStyle(
                                color: PastelColors.ink,
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const AnimatedPastelMascot(size: 60),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: overallProgress),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (context, val, _) {
                        return LinearProgressIndicator(
                          value: val,
                          minHeight: 9,
                          backgroundColor: Colors.white.withValues(alpha: 0.7),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            PastelColors.savings,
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
                          '${goals.length} target tabungan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: PastelColors.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          totalTarget > 0
                              ? '${(overallProgress * 100).toStringAsFixed(0)}% dari ${IdFormatters.compactRupiah(totalTarget)}'
                              : 'Belum ada target',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: PastelColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (goals.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedPastelMascot(size: 76),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada target tabungan',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: PastelColors.ink,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Buat celengan untuk dana darurat, gadget baru, liburan, atau impianmu lainnya.',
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
              itemCount: goals.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) {
                final g = goals[i];
                final opt = g.iconOption;

                return Container(
                  padding: const EdgeInsets.all(16),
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
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: opt.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(opt.icon, color: opt.color, size: 22),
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
                                        g.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                          color: PastelColors.ink,
                                        ),
                                      ),
                                    ),
                                    if (g.isReached)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: PastelColors.incomeSoft,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: const Text(
                                          'Tercapai!',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: PastelColors.income,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (g.note.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    g.note,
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
                        children: [
                          Expanded(
                            child: Text(
                              IdFormatters.rupiah(g.savedAmount),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: opt.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Target ${IdFormatters.rupiah(g.targetAmount)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: PastelColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: g.progress),
                          duration: const Duration(milliseconds: 520),
                          curve: Curves.easeOutCubic,
                          builder: (context, val, _) {
                            return LinearProgressIndicator(
                              value: val,
                              minHeight: 8,
                              backgroundColor: const Color(0xFFF3ECE2),
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(opt.color),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${(g.progress * 100).toStringAsFixed(0)}% · Kurang ${IdFormatters.compactRupiah(g.remainingAmount)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: PastelColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (g.targetDate != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              IdFormatters.shortDate(g.targetDate!),
                              style: const TextStyle(
                                fontSize: 12,
                                color: PastelColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => showSavingsAdjustSheet(
                                context,
                                store: store,
                                goal: g,
                                isDeposit: true,
                              ),
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: const Text('Setor'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: g.savedAmount > 0
                                  ? () => showSavingsAdjustSheet(
                                        context,
                                        store: store,
                                        goal: g,
                                        isDeposit: false,
                                      )
                                  : null,
                              icon: const Icon(Icons.remove_rounded, size: 17),
                              label: const Text('Tarik'),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ubah',
                            onPressed: () => showSavingsGoalSheet(
                              context,
                              store: store,
                              existing: g,
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            onPressed: () => _confirmDelete(context, g),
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
