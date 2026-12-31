import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/finance_models.dart';
import '../services/ios_native_bridge.dart';
import '../state/finance_store.dart';
import '../theme/pastel_theme.dart';
import '../utils/formatters.dart';
import '../utils/quick_input_parser.dart';
import '../widgets/animated_icons.dart';
import '../widgets/bank_notif_sheet.dart';
import '../widgets/family_book_sheet.dart';
import '../widgets/feature_sheets.dart';
import '../widgets/receipt_scanner_sheet.dart';
import '../widgets/smart_tools_sheets.dart';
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
  String? _roleFilter;
  String? _walletFilter;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _quickCtrl = TextEditingController();
  String _searchQuery = '';
  bool _isListeningVoice = false;

  @override
  void dispose() {
    if (_isListeningVoice) {
      IosNativeBridge.stopVoiceInput();
    }
    IosNativeBridge.setOnVoicePartial(null);
    _searchCtrl.dispose();
    _quickCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceQuickInput() async {
    HapticFeedback.lightImpact();
    if (_isListeningVoice) {
      await IosNativeBridge.stopVoiceInput();
      return;
    }

    setState(() => _isListeningVoice = true);
    IosNativeBridge.setOnVoicePartial((partial) {
      if (!mounted) return;
      _quickCtrl.text = partial;
      _quickCtrl.selection = TextSelection.collapsed(offset: partial.length);
    });

    try {
      final spoken = await IosNativeBridge.startVoiceInput(locale: 'id-ID');
      if (!mounted) return;
      if (spoken != null && spoken.isNotEmpty) {
        _quickCtrl.text = spoken;
        _quickCtrl.selection = TextSelection.collapsed(offset: spoken.length);
        setState(() => _isListeningVoice = false);
        await _submitQuickInput();
      }
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      IosNativeBridge.setOnVoicePartial(null);
      if (mounted && _isListeningVoice) {
        setState(() => _isListeningVoice = false);
      }
    }
  }

  Future<void> _submitQuickInput() async {
    final text = _quickCtrl.text.trim();
    if (text.isEmpty) return;
    final parsed = QuickInputParser.parse(
      text,
      wallets: widget.store.wallets,
      customCategories: widget.store.customCategories,
    );
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nominal belum terbaca. Contoh: "kopi 29rb gopay" atau "gaji 5,5jt bca".',
          ),
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    final saved = await showQuickInputConfirmSheet(
      context,
      store: widget.store,
      parsed: parsed,
    );
    if (saved == true && mounted) {
      _quickCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tercatat: ${parsed.note} (${IdFormatters.rupiah(parsed.amount)})',
          ),
        ),
      );
    }
  }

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
    final cat = widget.store.categoryForTransaction(tx);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Text(
          '${cat.label} sebesar ${IdFormatters.rupiah(tx.amount)} akan dihapus.',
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
    final visibleItems = widget.store.filteredTransactions(
      period: _period,
      anchorDate: _anchorDate,
      typeFilter: _typeFilter,
      roleFilter: _roleFilter,
      walletIdFilter: _walletFilter,
      searchQuery: _searchQuery,
    );

    final periodIncome =
        widget.store.sumByType(periodItems, TransactionType.income);
    final periodExpense =
        widget.store.sumByType(periodItems, TransactionType.expense);
    final netBalance = widget.store.totalBalance;

    final activeBook = widget.store.activeBook;
    final bookTitle = activeBook?.name ?? 'Buku Lokal';
    final now = DateTime.now();
    final alertBudgets = widget.store.alertBudgetsForMonth(now);
    final unpaidRecurring = widget.store.unpaidRecurringForMonth(now);
    final pendingNotifs = widget.store.pendingBankNotifs;
    final wallets = widget.store.wallets;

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
            title: Text(
              'CatatUang',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 22,
                color: PastelColors.ink,
                letterSpacing: -0.4,
              ),
            ),
            actions: [
              IconButton(
                tooltip: widget.store.hideAmounts
                    ? 'Tampilkan Saldo'
                    : 'Sensor Saldo',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  widget.store.toggleHideAmounts();
                },
                icon: Icon(
                  widget.store.hideAmounts
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: widget.store.hideAmounts
                      ? PastelColors.mintDeep
                      : PastelColors.muted,
                ),
              ),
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
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: PastelColors.ink,
                ),
                onSelected: (val) async {
                  if (val == 'notifs') {
                    await showBankNotifSheet(context, store: widget.store);
                  } else if (val == 'split_bill') {
                    await showSplitBillSheet(context, store: widget.store);
                  } else if (val == 'transfer') {
                    await showTransferSheet(context, store: widget.store);
                  } else if (val == 'budgets') {
                    await showBudgetsSheet(
                      context,
                      store: widget.store,
                      monthRef: _anchorDate,
                    );
                  } else if (val == 'recurring') {
                    await showRecurringSheet(context, store: widget.store);
                  } else if (val == 'categories') {
                    await showCustomCategoriesSheet(
                      context,
                      store: widget.store,
                    );
                  } else if (val == 'reminders') {
                    await showReminderSettingsSheet(
                      context,
                      store: widget.store,
                    );
                  } else if (val == 'pin') {
                    await showPinSettingsSheet(context, store: widget.store);
                  } else if (val == 'theme') {
                    await widget.store.toggleDarkTheme();
                  } else if (val == 'backup') {
                    await showBackupRestoreSheet(context, store: widget.store);
                  } else if (val == 'export') {
                    await showExportReportSheet(
                      context,
                      store: widget.store,
                      transactions: visibleItems,
                      periodLabel: _periodLabel(),
                    );
                  } else if (val == 'sample') {
                    await widget.store.loadSampleData();
                  } else if (val == 'clear') {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Reset semua data?'),
                        content: const Text(
                          'Semua transaksi, hutang, tabungan, anggaran, dan jadwal rutin akan dihapus permanen.',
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
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'notifs',
                    child: Text('Auto-Baca Notif Bank & E-Wallet'),
                  ),
                  const PopupMenuItem(
                    value: 'split_bill',
                    child: Text('Patungan / Split Bill'),
                  ),
                  const PopupMenuItem(
                    value: 'transfer',
                    child: Text('Transfer Antar Dompet'),
                  ),
                  const PopupMenuItem(
                    value: 'budgets',
                    child: Text('Anggaran Bulanan'),
                  ),
                  const PopupMenuItem(
                    value: 'recurring',
                    child: Text('Tagihan & Transaksi Rutin'),
                  ),
                  const PopupMenuItem(
                    value: 'categories',
                    child: Text('Kategori Kustom'),
                  ),
                  const PopupMenuItem(
                    value: 'reminders',
                    child: Text('Pengingat Harian & Jatuh Tempo'),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'pin',
                    child: Text(
                      widget.store.hasPin
                          ? 'Kunci PIN (Aktif)'
                          : 'Pasang Kunci PIN',
                    ),
                  ),
                  PopupMenuItem(
                    value: 'theme',
                    child: Text(
                      widget.store.isDarkTheme
                          ? 'Mode Terang (Pastel)'
                          : 'Mode Gelap (Dark Pastel)',
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'backup',
                    child: Text('Backup & Restore JSON'),
                  ),
                  const PopupMenuItem(
                    value: 'export',
                    child: Text('Ekspor Laporan (CSV / Ringkasan)'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'sample',
                    child: Text('Isi Data Contoh'),
                  ),
                  const PopupMenuItem(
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
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: PastelColors.ink,
                                    ),
                                  ),
                                ),
                                Icon(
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
                          child: Row(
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

                  // Playful Pastel Hero Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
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
                          color:
                              const Color(0xFFF4A29E).withValues(alpha: 0.18),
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
                                  Text(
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
                                    style: TextStyle(
                                      color: PastelColors.ink,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            const AnimatedPastelMascot(size: 58),
                          ],
                        ),
                        const SizedBox(height: 16),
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

                  // 0.5 Catat Cepat (Smart Quick Input — ketik atau suara native)
                  Container(
                    padding: const EdgeInsets.fromLTRB(11, 6, 6, 6),
                    decoration: BoxDecoration(
                      color: PastelColors.cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _isListeningVoice
                            ? PastelColors.expense
                            : PastelColors.cardBorder,
                        width: _isListeningVoice ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: PastelColors.butterYellow,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.bolt_rounded,
                            size: 18,
                            color: Color(0xFFD97706),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _quickCtrl,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submitQuickInput(),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: PastelColors.ink,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: _isListeningVoice
                                  ? 'Mendengarkan... ucapkan transaksi'
                                  : 'Catat cepat: "kopi 29rb gopay"',
                              hintStyle: TextStyle(
                                fontSize: 12.2,
                                color: _isListeningVoice
                                    ? PastelColors.expense
                                    : PastelColors.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Tooltip(
                          message: _isListeningVoice
                              ? 'Hentikan rekaman suara'
                              : 'Catat dengan Suara',
                          child: InkWell(
                            onTap: _toggleVoiceQuickInput,
                            borderRadius: BorderRadius.circular(12),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: _isListeningVoice
                                    ? PastelColors.expenseSoft
                                    : PastelColors.softSurface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _isListeningVoice
                                      ? PastelColors.expense
                                      : PastelColors.cardBorder,
                                ),
                              ),
                              child: Icon(
                                _isListeningVoice
                                    ? Icons.stop_rounded
                                    : Icons.mic_rounded,
                                size: 18,
                                color: _isListeningVoice
                                    ? PastelColors.expense
                                    : PastelColors.mintDeep,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed: _submitQuickInput,
                          style: FilledButton.styleFrom(
                            backgroundColor: PastelColors.mintDeep,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Catat',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 1. Multi-Dompet / Sumber Dana strip
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Dompet & Rekening',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: PastelColors.ink,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: const Color(0xFF0284C7),
                        ),
                        onPressed: () =>
                            showTransferSheet(context, store: widget.store),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                        label: const Text(
                          'Transfer',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: PastelColors.mintDeep,
                        ),
                        onPressed: () =>
                            showWalletFormSheet(context, store: widget.store),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text(
                          'Dompet',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: wallets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 9),
                      itemBuilder: (ctx, i) {
                        final w = wallets[i];
                        final bal = widget.store.walletBalance(w.id);
                        final selected = _walletFilter == w.id;
                        return InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _walletFilter = selected ? null : w.id;
                            });
                          },
                          onLongPress: () => showWalletFormSheet(
                            context,
                            store: widget.store,
                            existing: w,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 146,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: selected
                                  ? w.color.withValues(alpha: 0.16)
                                  : PastelColors.cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? w.color
                                    : PastelColors.cardBorder,
                                width: selected ? 1.6 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: w.color.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: Icon(w.icon,
                                          size: 14, color: w.color),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        w.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: PastelColors.ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  IdFormatters.rupiah(bal),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                    color: bal < 0
                                        ? PastelColors.expense
                                        : PastelColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // 1.5 Pending Bank & E-Wallet Notification Banner (1-tap Simpan / Tinjau)
                  if (pendingNotifs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: PastelColors.skySoft,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFBAE6FD)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.notifications_active_rounded,
                            size: 20,
                            color: Color(0xFF0284C7),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () => showBankNotifSheet(
                                context,
                                store: widget.store,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${pendingNotifs.length} Notif Bank terdeteksi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: PastelColors.ink,
                                    ),
                                  ),
                                  Text(
                                    '${pendingNotifs.first.sourceName} · ${pendingNotifs.first.type == TransactionType.income ? "+" : "-"}${IdFormatters.rupiah(pendingNotifs.first.amount)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: PastelColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            onPressed: () => widget.store
                                .approveBankNotif(pendingNotifs.first.id),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0284C7),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                            ),
                            child: const Text(
                              'Simpan',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 2. Budget Alert Banner (when >= 80% or over budget)
                  if (alertBudgets.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () => showBudgetsSheet(
                        context,
                        store: widget.store,
                        monthRef: now,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: alertBudgets.first.isOverBudget
                              ? PastelColors.expenseSoft
                              : PastelColors.butterYellow,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: alertBudgets.first.isOverBudget
                                ? const Color(0xFFFDA4AF)
                                : const Color(0xFFFDE68A),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 20,
                              color: alertBudgets.first.isOverBudget
                                  ? PastelColors.expense
                                  : PastelColors.savings,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                alertBudgets.first.isOverBudget
                                    ? 'Anggaran ${alertBudgets.first.category.label} melebihi batas (${(alertBudgets.first.ratio * 100).toStringAsFixed(0)}%)!'
                                    : 'Anggaran ${alertBudgets.first.category.label} sudah ${(alertBudgets.first.ratio * 100).toStringAsFixed(0)}% dari batas bulan ini.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: PastelColors.ink,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: PastelColors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // 3. Unpaid Recurring Bills Banner (1-tap Catat)
                  if (unpaidRecurring.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: PastelColors.lavenderSoft,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFDDD6FE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_repeat_rounded,
                            size: 20,
                            color: Color(0xFF7C3AED),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () => showRecurringSheet(
                                context,
                                store: widget.store,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${unpaidRecurring.length} Rutin belum dicatat bulan ini',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: PastelColors.ink,
                                    ),
                                  ),
                                  Text(
                                    '${unpaidRecurring.first.title} · ${IdFormatters.rupiah(unpaidRecurring.first.amount)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: PastelColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            onPressed: () => widget.store
                                .payRecurringNow(unpaidRecurring.first.id),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF7C3AED),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                            ),
                            child: const Text(
                              'Catat',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Quick Summary Strip (Tabungan, Hutang, Piutang)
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
                          color: PastelColors.mintDeep,
                          label: 'Piutang',
                          value: IdFormatters.compactRupiah(
                            widget.store.totalRemainingOwedToMe,
                          ),
                          onTap: () => widget.onJumpToTab(2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Insight Harian Aman (compact card -> tap untuk detail Statistik)
                  MonthlyInsightCard(
                    insight: widget.store.monthlyInsight(now),
                    compact: true,
                    onTapDetail: () => widget.onJumpToTab(1),
                  ),
                  const SizedBox(height: 10),

                  // Quick Tools Row (Notif Bank, Patungan, Anggaran, Rutin, Pengingat, Kategori, Ekspor)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _QuickToolPill(
                          icon: Icons.notifications_active_rounded,
                          label: pendingNotifs.isNotEmpty
                              ? 'Notif Bank (${pendingNotifs.length})'
                              : 'Notif Bank',
                          color: const Color(0xFF0284C7),
                          onTap: () => showBankNotifSheet(
                            context,
                            store: widget.store,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _QuickToolPill(
                          icon: Icons.receipt_long_rounded,
                          label: 'Patungan',
                          color: const Color(0xFFEA580C),
                          onTap: () => showSplitBillSheet(
                            context,
                            store: widget.store,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _QuickToolPill(
                          icon: Icons.pie_chart_rounded,
                          label: 'Anggaran',
                          color: PastelColors.savings,
                          onTap: () => showBudgetsSheet(
                            context,
                            store: widget.store,
                            monthRef: _anchorDate,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _QuickToolPill(
                          icon: Icons.event_repeat_rounded,
                          label: 'Rutin',
                          color: const Color(0xFF7C3AED),
                          onTap: () => showRecurringSheet(
                            context,
                            store: widget.store,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _QuickToolPill(
                          icon: Icons.alarm_rounded,
                          label: 'Pengingat',
                          color: const Color(0xFF0891B2),
                          onTap: () => showReminderSettingsSheet(
                            context,
                            store: widget.store,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _QuickToolPill(
                          icon: Icons.category_rounded,
                          label: 'Kategori',
                          color: const Color(0xFFDB2777),
                          onTap: () => showCustomCategoriesSheet(
                            context,
                            store: widget.store,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _QuickToolPill(
                          icon: Icons.download_rounded,
                          label: 'Ekspor CSV',
                          color: PastelColors.mintDeep,
                          onTap: () => showExportReportSheet(
                            context,
                            store: widget.store,
                            transactions: visibleItems,
                            periodLabel: _periodLabel(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Period Switcher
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
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _period = sel.first;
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
                            style: TextStyle(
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
                  const SizedBox(height: 10),

                  // 4. Search Bar
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Cari catatan, toko, kategori, dompet...',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: PastelColors.muted,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: PastelColors.muted,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      filled: true,
                      fillColor: PastelColors.cardBg,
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

                  // Type + Role + Active Wallet Filter chips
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
                      _FilterChipPill(
                        label: 'Transfer',
                        selected: _typeFilter == TransactionType.transfer,
                        onTap: () => setState(
                          () => _typeFilter = TransactionType.transfer,
                        ),
                      ),
                      _FilterChipPill(
                        label: 'Suami',
                        selected: _roleFilter == FamilyRoles.suami,
                        onTap: () => setState(() {
                          _roleFilter = _roleFilter == FamilyRoles.suami
                              ? null
                              : FamilyRoles.suami;
                        }),
                      ),
                      _FilterChipPill(
                        label: 'Istri',
                        selected: _roleFilter == FamilyRoles.istri,
                        onTap: () => setState(() {
                          _roleFilter = _roleFilter == FamilyRoles.istri
                              ? null
                              : FamilyRoles.istri;
                        }),
                      ),
                      if (_walletFilter != null)
                        _FilterChipPill(
                          label:
                              'Dompet: ${widget.store.walletNameById(_walletFilter!)} ×',
                          selected: true,
                          onTap: () => setState(() => _walletFilter = null),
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
                    Text(
                      'Belum ada transaksi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: PastelColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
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
                            : tx.type == TransactionType.expense
                                ? -tx.amount
                                : 0),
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
                                  style: TextStyle(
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
                                  store: widget.store,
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

class _QuickToolPill extends StatelessWidget {
  const _QuickToolPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: PastelColors.cardBg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: PastelColors.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: PastelColors.ink,
              ),
            ),
          ],
        ),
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
                  style: TextStyle(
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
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
              style: TextStyle(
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
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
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
            fontSize: 12,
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
    required this.store,
    required this.tx,
    required this.onTap,
    required this.onDelete,
  });

  final FinanceStore store;
  final FinanceTransaction tx;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cat = store.categoryForTransaction(tx);
    final isIncome = tx.type == TransactionType.income;
    final isTransfer = tx.type == TransactionType.transfer;
    final showRoleBadge = tx.addedByRole == FamilyRoles.suami ||
        tx.addedByRole == FamilyRoles.istri;
    final roleColor = FamilyRoles.colorFor(tx.addedByRole);
    final walletName = store.walletNameById(tx.walletId);
    final subtitleParts = <String>[
      if (tx.note.isNotEmpty) tx.note,
      if (!isTransfer) walletName,
    ];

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
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        cat.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: PastelColors.ink,
                        ),
                      ),
                      if (showRoleBadge)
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
                  ),
                  if (subtitleParts.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: PastelColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isTransfer
                  ? IdFormatters.rupiah(tx.amount)
                  : IdFormatters.rupiah(
                      isIncome ? tx.amount : -tx.amount,
                      showSign: true,
                    ),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: isTransfer
                    ? const Color(0xFF0284C7)
                    : isIncome
                        ? PastelColors.income
                        : PastelColors.expense,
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
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
