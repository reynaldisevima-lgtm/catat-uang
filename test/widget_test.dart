import 'package:catat_uang/app.dart';
import 'package:catat_uang/models/finance_models.dart';
import 'package:catat_uang/state/finance_store.dart';
import 'package:catat_uang/theme/pastel_theme.dart';
import 'package:catat_uang/utils/bank_notif_parser.dart';
import 'package:catat_uang/utils/formatters.dart';
import 'package:catat_uang/utils/quick_input_parser.dart';
import 'package:catat_uang/utils/receipt_parser.dart';
import 'package:catat_uang/utils/report_exporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IdFormatters.maskAmounts = false;
    PastelColors.isDark = false;
  });

  group('IdFormatters', () {
    test('formats Rupiah with dots and optional sign', () {
      expect(IdFormatters.rupiah(0), 'Rp 0');
      expect(IdFormatters.rupiah(25000), 'Rp 25.000');
      expect(IdFormatters.rupiah(1250000), 'Rp 1.250.000');
      expect(IdFormatters.rupiah(-50000), '-Rp 50.000');
      expect(IdFormatters.rupiah(50000, showSign: true), '+Rp 50.000');
      expect(IdFormatters.parseRupiahInput('Rp 1.250.000'), 1250000);
    });
  });

  group('ReceiptParser', () {
    test('extracts total, merchant, date, and category from Indomaret receipt',
        () {
      const sample = '''
INDOMARET SUDIRMAN
JL. JEND SUDIRMAN NO 12
27/12/2026 14:22
SUSU UHT 1L         19.500
ROTI TAWAR          16.000
KOPI BOTOL          12.500
TOTAL BELANJA       48.000
KEMBALIAN           2.000
''';
      final parsed = ReceiptParser.parse(sample);
      expect(parsed.amount, 48000);
      expect(parsed.merchant, 'INDOMARET SUDIRMAN');
      expect(parsed.date, DateTime(2026, 12, 27));
      expect(parsed.suggestedCategoryId, 'belanja');
    });

    test('detects transport category from SPBU receipt', () {
      const sample = '''
SPBU PERTAMINA 34.12901
26-12-2026
PERTAMAX 3.0L
GRAND TOTAL Rp 42.000
''';
      final parsed = ReceiptParser.parse(sample);
      expect(parsed.amount, 42000);
      expect(parsed.suggestedCategoryId, 'transport');
    });

    test('detects makan category from cafe receipt', () {
      const sample = '''
KOPI KENANGAN
25 Des 2026
Es Kopi Susu   24.000
Total Bayar    24.000
''';
      final parsed = ReceiptParser.parse(sample);
      expect(parsed.amount, 24000);
      expect(parsed.date, DateTime(2026, 12, 25));
      expect(parsed.suggestedCategoryId, 'makan');
    });
  });

  group('FinanceStore core & 6 features', () {
    test('tracks transactions, debts, savings, family role, and persists',
        () async {
      final store = FinanceStore();
      await store.load();
      await store.setFamilyRole(FamilyRoles.istri);

      await store.addTransaction(
        type: TransactionType.income,
        amount: 1000000,
        categoryId: 'gaji',
        date: DateTime(2026, 12, 27),
        note: 'Gaji mingguan',
      );
      await store.addTransaction(
        type: TransactionType.expense,
        amount: 150000,
        categoryId: 'makan',
        date: DateTime(2026, 12, 27),
        note: 'Makan bareng',
      );

      expect(store.totalBalance, 850000);
      expect(store.transactions.first.addedByRole, FamilyRoles.istri);
      expect(store.expenseBreakdown(store.transactions).first.total, 150000);

      final debt = await store.addDebt(
        personName: 'Andi',
        type: DebtType.owe,
        totalAmount: 300000,
        note: 'Pinjam sementara',
      );
      expect(store.totalRemainingOwe, 300000);

      await store.recordDebtPayment(
        debtId: debt.id,
        amount: 100000,
        alsoAddTransaction: true,
      );
      expect(store.totalRemainingOwe, 200000);
      expect(store.totalBalance, 750000);

      final goal = await store.addSavingsGoal(
        name: 'Dana Darurat',
        targetAmount: 2000000,
        initialSaved: 500000,
        iconId: 'darurat',
      );
      await store.adjustSavings(
        goalId: goal.id,
        amount: 250000,
        isDeposit: true,
        alsoAddTransaction: true,
      );
      expect(store.totalSavings, 750000);
      expect(store.totalBalance, 500000);

      await store.adjustSavings(
        goalId: goal.id,
        amount: 50000,
        isDeposit: false,
        alsoAddTransaction: false,
      );
      expect(store.totalSavings, 700000);

      final reloaded = FinanceStore();
      await reloaded.load();
      expect(reloaded.familyRole, FamilyRoles.istri);
      expect(reloaded.transactions.length, 4);
      expect(reloaded.totalBalance, 500000);
      expect(reloaded.totalRemainingOwe, 200000);
      expect(reloaded.totalSavings, 700000);
    });

    test(
        'supports multi-wallet transfers, budgets, recurring bills, custom categories, search/export, and Suami-Istri split',
        () async {
      final store = FinanceStore();
      await store.load();
      final now = DateTime(2026, 12, 31);

      // 1. Multi-Dompet + Transfer
      final bca = await store.addWallet(
        name: 'BCA Utama',
        kind: WalletKind.bank,
        initialBalance: 2000000,
      );
      final gopay = await store.addWallet(
        name: 'GoPay',
        kind: WalletKind.ewallet,
        initialBalance: 100000,
      );
      expect(store.totalBalance, 2100000);

      await store.addTransfer(
        fromWalletId: bca.id,
        toWalletId: gopay.id,
        amount: 500000,
        date: now,
        note: 'Top up',
      );
      expect(store.walletBalance(bca.id), 1500000);
      expect(store.walletBalance(gopay.id), 600000);
      // Transfer leaves total net balance unchanged
      expect(store.totalBalance, 2100000);

      // 5. Custom Category
      final custom = await store.addCustomCategory(
        label: 'Susu Anak',
        type: TransactionType.expense,
        iconId: 'baby',
        colorHex: '#DB2777',
      );
      expect(
        store.categoriesForType(TransactionType.expense).any((c) => c.id == custom.id),
        isTrue,
      );

      // Transactions from Suami & Istri
      await store.setFamilyRole(FamilyRoles.suami);
      await store.addTransaction(
        type: TransactionType.income,
        amount: 4000000,
        categoryId: 'gaji',
        date: now,
        note: 'Gaji Desember',
        walletId: bca.id,
      );
      await store.setFamilyRole(FamilyRoles.istri);
      await store.addTransaction(
        type: TransactionType.expense,
        amount: 450000,
        categoryId: custom.id,
        date: now,
        note: 'Beli susu formula',
        walletId: gopay.id,
      );

      // 2. Budgets
      await store.setBudget(categoryId: custom.id, monthlyLimit: 500000);
      final budgetStatuses = store.budgetStatusesForMonth(now);
      expect(budgetStatuses.length, 1);
      expect(budgetStatuses.first.spent, 450000);
      expect(budgetStatuses.first.isWarning, isTrue); // 90% >= 80%

      // 3. Recurring bills
      final rec = await store.addRecurring(
        title: 'WiFi Rumah',
        type: TransactionType.expense,
        amount: 350000,
        categoryId: 'tagihan',
        walletId: bca.id,
        dayOfMonth: 5,
      );
      expect(store.unpaidRecurringForMonth(now).length, 1);
      await store.payRecurringNow(rec.id, date: now);
      expect(store.unpaidRecurringForMonth(now), isEmpty);

      // 4. Search, role filter, wallet filter & CSV export
      final searchHits = store.filteredTransactions(
        period: PeriodFilter.monthly,
        anchorDate: now,
        searchQuery: 'susu',
      );
      expect(searchHits.length, 1);
      expect(searchHits.first.categoryId, custom.id);

      final istriHits = store.filteredTransactions(
        period: PeriodFilter.monthly,
        anchorDate: now,
        roleFilter: FamilyRoles.istri,
      );
      expect(istriHits.length, 2); // susu + wifi paid as istri

      final csv = ReportExporter.buildCsv(
        store: store,
        transactions: store.transactions,
        periodLabel: 'Desember 2026',
      );
      expect(csv, contains('Susu Anak'));
      expect(csv, contains('BCA Utama'));
      expect(csv, contains('Transfer'));

      // 6. Suami-Istri split summary
      final splits = store.roleSplitSummary(store.transactions);
      expect(splits.any((s) => s.role == FamilyRoles.suami && s.income == 4000000), isTrue);
      expect(splits.any((s) => s.role == FamilyRoles.istri && s.expense == 800000), isTrue);

      // Persistence check
      final reloaded = FinanceStore();
      await reloaded.load();
      expect(reloaded.wallets.any((w) => w.name == 'BCA Utama'), isTrue);
      expect(reloaded.budgets.length, 1);
      expect(reloaded.recurringTemplates.length, 1);
      expect(reloaded.customCategories.length, 1);
    });
  });

  group('CatatUangApp widget', () {
    testWidgets('renders 4 tabs, new 6 features, Baca Nota, and Family Book',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final store = FinanceStore();
      await store.load();
      await store.loadSampleData();

      await tester.pumpWidget(CatatUangApp(store: store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Beranda with Wallets, Budget alert, Recurring reminder & Baca Nota
      expect(find.text('CatatUang'), findsOneWidget);
      expect(find.text('Dompet & Rekening'), findsOneWidget);
      expect(find.text('BCA Keluarga'), findsOneWidget);
      expect(find.text('Baca Nota'), findsOneWidget);

      // Open Baca Nota sheet & test sample receipt parsing
      await tester.tap(find.text('Baca Nota'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Baca Nota Otomatis'), findsOneWidget);
      await tester.tap(find.text('Coba Struk Contoh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Rp 48.000'), findsOneWidget);
      Navigator.of(tester.element(find.text('Baca Nota Otomatis'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Open Family Book sheet
      await tester.tap(find.byTooltip('Buku Keluarga Suami–Istri'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Buku Keuangan Suami–Istri'), findsOneWidget);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      Navigator.of(tester.element(find.text('Buku Keuangan Suami–Istri')))
          .pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Statistik (Suami-Istri split & Anggaran Bulanan)
      await tester.tap(find.text('Statistik'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Statistik & Grafik'), findsOneWidget);
      expect(find.text('Ringkasan Suami–Istri'), findsOneWidget);

      // Hutang
      await tester.tap(find.text('Hutang'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Hutang & Piutang'), findsOneWidget);

      // Tabungan
      await tester.tap(find.text('Tabungan').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Tabungan & Target'), findsOneWidget);
    });
  });

  group('BankNotifParser & Auto-Reader', () {
    test('parses BCA income, Livin QRIS expense, GoPay cafe, and ignores OTP/promo',
        () {
      final bca = BankNotifParser.parse(
        title: 'myBCA',
        text: 'Transfer masuk sebesar Rp 1.500.000 dari PT MAJU JAYA berhasil diterima',
        packageName: 'com.bca.mybca.omni.android',
      );
      expect(bca, isNotNull);
      expect(bca!.type, TransactionType.income);
      expect(bca.amount, 1500000);
      expect(bca.sourceId, 'bca');
      expect(bca.suggestedWalletKind, WalletKind.bank);

      final livin = BankNotifParser.parse(
        title: "Livin' by Mandiri",
        text: 'Pembayaran QRIS di INDOMARET sebesar Rp 48.500 berhasil',
        packageName: 'id.bmri.livin',
      );
      expect(livin, isNotNull);
      expect(livin!.type, TransactionType.expense);
      expect(livin.amount, 48500);
      expect(livin.sourceId, 'mandiri');
      expect(livin.suggestedCategoryId, 'belanja');

      final gopay = BankNotifParser.parse(
        title: 'GoPay',
        text: 'Pembayaran berhasil Rp 29.000 di Kopi Kenangan menggunakan GoPay',
        packageName: 'com.gojek.gopay',
      );
      expect(gopay, isNotNull);
      expect(gopay!.type, TransactionType.expense);
      expect(gopay.amount, 29000);
      expect(gopay.sourceId, 'gopay');
      expect(gopay.suggestedWalletKind, WalletKind.ewallet);
      expect(gopay.suggestedCategoryId, 'makan');

      final otp = BankNotifParser.parse(
        title: 'BCA',
        text: 'Kode OTP Anda adalah 482910 untuk transaksi Rp 500.000. Jangan berikan kepada siapapun!',
      );
      expect(otp, isNull);

      final promo = BankNotifParser.parse(
        title: 'GoPay',
        text: 'Promo spesial! Cashback hingga Rp 50.000 klaim sekarang!',
      );
      expect(promo, isNull);
    });

    test('queues, deduplicates, matches wallet, approves, and supports auto-save',
        () async {
      final store = FinanceStore();
      await store.load();
      final bca = await store.addWallet(
        name: 'BCA Keluarga',
        kind: WalletKind.bank,
        initialBalance: 0,
      );

      final ts = DateTime(2026, 12, 31, 10, 0);
      final first = await store.ingestRawBankNotif(
        title: 'myBCA',
        text: 'Transfer masuk sebesar Rp 750.000 dari Budi berhasil diterima',
        packageName: 'com.bca',
        timestamp: ts,
      );
      expect(first, isNotNull);
      expect(first!.walletId, bca.id);
      expect(store.pendingBankNotifs.length, 1);

      // Duplicate within 2-minute window is ignored
      final dup = await store.ingestRawBankNotif(
        title: 'myBCA',
        text: 'Transfer masuk sebesar Rp 750.000 dari Budi berhasil diterima',
        packageName: 'com.bca',
        timestamp: ts.add(const Duration(seconds: 30)),
      );
      expect(dup, isNull);
      expect(store.pendingBankNotifs.length, 1);

      // Approve converts pending notif into real transaction
      await store.approveBankNotif(first.id);
      expect(store.pendingBankNotifs, isEmpty);
      expect(store.transactions.length, 1);
      expect(store.walletBalance(bca.id), 750000);

      // Auto-save mode records immediately without queuing
      await store.setAutoSaveBankNotifs(true);
      final auto = await store.ingestRawBankNotif(
        title: 'GoPay',
        text: 'Pembayaran berhasil Rp 35.000 di Kopi Kenangan menggunakan GoPay',
        timestamp: ts.add(const Duration(minutes: 5)),
      );
      expect(auto, isNotNull);
      expect(store.pendingBankNotifs, isEmpty);
      expect(store.transactions.length, 2);
      expect(store.totalBalance, 715000);
    });

    testWidgets('opens BankNotifSheet and parses sample bank notification',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final store = FinanceStore();
      await store.load();

      await tester.pumpWidget(CatatUangApp(store: store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.ensureVisible(find.text('Notif Bank'));
      await tester.pump();
      await tester.tap(find.text('Notif Bank'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Auto-Baca Notif Bank'), findsOneWidget);

      // Tap BCA Masuk preset sample -> enters Kotak Tinjau
      await tester.tap(find.text('BCA Masuk'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Kotak Tinjau (1)'), findsOneWidget);
      expect(find.text('+Rp 1.500.000'), findsOneWidget);

      // Tap Simpan inside review queue (last matches the topmost modal sheet)
      await tester.tap(find.text('Simpan').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(store.pendingBankNotifs, isEmpty);
      expect(store.transactions.length, 1);
      expect(store.transactions.first.amount, 1500000);
    });
  });

  group('Smart 6 Features (v1.3)', () {
    test('QuickInputParser parses casual Indonesian inputs accurately', () {
      final now = DateTime(2026, 12, 15, 14, 0);
      final wallets = [
        WalletAccount(
          id: 'w_cash',
          name: 'Tunai',
          kind: WalletKind.cash,
          initialBalance: 0,
          colorHex: '#0F9D8A',
          iconId: 'cash',
          createdAt: now,
        ),
        WalletAccount(
          id: 'w_bca',
          name: 'BCA Keluarga',
          kind: WalletKind.bank,
          initialBalance: 0,
          colorHex: '#2563EB',
          iconId: 'bank',
          createdAt: now,
        ),
        WalletAccount(
          id: 'w_gopay',
          name: 'GoPay / QRIS',
          kind: WalletKind.ewallet,
          initialBalance: 0,
          colorHex: '#7C3AED',
          iconId: 'ewallet',
          createdAt: now,
        ),
      ];

      final r1 = QuickInputParser.parse(
        'kopi kenangan 29rb gopay',
        wallets: wallets,
        now: now,
      );
      expect(r1, isNotNull);
      expect(r1!.type, TransactionType.expense);
      expect(r1.amount, 29000);
      expect(r1.categoryId, 'makan');
      expect(r1.walletId, 'w_gopay');
      expect(r1.note.toLowerCase(), contains('kopi kenangan'));

      final r2 = QuickInputParser.parse(
        'bensin 35k tunai',
        wallets: wallets,
        now: now,
      );
      expect(r2, isNotNull);
      expect(r2!.type, TransactionType.expense);
      expect(r2.amount, 35000);
      expect(r2.categoryId, 'transport');
      expect(r2.walletId, 'w_cash');

      final r3 = QuickInputParser.parse(
        'gaji masuk 5,5jt bca',
        wallets: wallets,
        now: now,
      );
      expect(r3, isNotNull);
      expect(r3!.type, TransactionType.income);
      expect(r3.amount, 5500000);
      expect(r3.categoryId, 'gaji');
      expect(r3.walletId, 'w_bca');

      final r4 = QuickInputParser.parse(
        'listrik 250rb kemarin',
        wallets: wallets,
        now: now,
      );
      expect(r4, isNotNull);
      expect(r4!.type, TransactionType.expense);
      expect(r4.amount, 250000);
      expect(r4.categoryId, 'tagihan');
      expect(r4.date.day, 14);

      final r5 = QuickInputParser.parse(
        'makan siang 45.000',
        wallets: wallets,
        now: now,
      );
      expect(r5, isNotNull);
      expect(r5!.amount, 45000);
      expect(r5.categoryId, 'makan');

      final r6 = QuickInputParser.parse(
        'hanya teks tanpa angka',
        wallets: wallets,
        now: now,
      );
      expect(r6, isNull);

      // Spoken Indonesian phrases from Apple Speech / Google Voice
      final v1 = QuickInputParser.parse(
        'kopi kenangan dua puluh sembilan ribu gopay',
        wallets: wallets,
        now: now,
      );
      expect(v1, isNotNull);
      expect(v1!.amount, 29000);
      expect(v1.categoryId, 'makan');
      expect(v1.walletId, 'w_gopay');

      final v2 = QuickInputParser.parse(
        'gaji masuk lima koma lima juta bca',
        wallets: wallets,
        now: now,
      );
      expect(v2, isNotNull);
      expect(v2!.type, TransactionType.income);
      expect(v2.amount, 5500000);
      expect(v2.walletId, 'w_bca');

      final v3 = QuickInputParser.parse(
        'belanja dapur seratus lima puluh ribu tunai',
        wallets: wallets,
        now: now,
      );
      expect(v3, isNotNull);
      expect(v3!.amount, 150000);
      expect(v3.categoryId, 'belanja');

      final v4 = QuickInputParser.parse(
        'bonus setengah juta bca',
        wallets: wallets,
        now: now,
      );
      expect(v4, isNotNull);
      expect(v4!.type, TransactionType.income);
      expect(v4.amount, 500000);
    });

    test('Sensor Saldo masking, PIN lock hash, and Dark Pastel theme persist',
        () async {
      final store = FinanceStore();
      await store.load();

      expect(IdFormatters.rupiah(125000), 'Rp 125.000');
      await store.toggleHideAmounts();
      expect(store.hideAmounts, isTrue);
      expect(IdFormatters.rupiah(125000), 'Rp ••••••');
      expect(IdFormatters.compactRupiah(125000), 'Rp •••');
      expect(IdFormatters.rupiahRaw(125000), 'Rp 125.000');
      expect(IdFormatters.digitsWithDots(125000), '125.000');

      await store.setPin('1234');
      expect(store.hasPin, isTrue);
      expect(store.verifyPin('1234'), isTrue);
      expect(store.verifyPin('9999'), isFalse);

      await store.toggleDarkTheme();
      expect(store.isDarkTheme, isTrue);
      expect(PastelColors.isDark, isTrue);

      final reloaded = FinanceStore();
      await reloaded.load();
      expect(reloaded.hideAmounts, isTrue);
      expect(reloaded.hasPin, isTrue);
      expect(reloaded.verifyPin('1234'), isTrue);
      expect(reloaded.isDarkTheme, isTrue);

      await reloaded.removePin();
      expect(reloaded.hasPin, isFalse);
    });

    test('MonthlyInsight, Split Bill, Backup/Restore JSON, and UpcomingDueItems work',
        () async {
      final store = FinanceStore();
      await store.load();
      final now = DateTime(2026, 12, 20, 10, 0);

      // Last month same period (Nov 1..20): expense 1.000.000
      await store.addTransaction(
        type: TransactionType.expense,
        amount: 1000000,
        categoryId: 'makan',
        date: DateTime(2026, 11, 10),
        note: 'Makan Nov',
      );
      // This month (Dec 1..20): income 5.000.000, expense 1.400.000
      await store.addTransaction(
        type: TransactionType.income,
        amount: 5000000,
        categoryId: 'gaji',
        date: DateTime(2026, 12, 1),
        note: 'Gaji Des',
      );
      await store.addTransaction(
        type: TransactionType.expense,
        amount: 1400000,
        categoryId: 'makan',
        date: DateTime(2026, 12, 12),
        note: 'Makan Des',
      );

      final insight = store.monthlyInsight(now);
      expect(insight.thisMonthIncome, 5000000);
      expect(insight.thisMonthExpense, 1400000);
      expect(insight.lastMonthSamePeriodExpense, 1000000);
      expect(insight.changePct, closeTo(40.0, 0.01));
      expect(insight.status, InsightStatus.boros); // +40% >= 25%
      expect(insight.remainingDays, 12); // Dec 20..31 inclusive
      expect(insight.safeDailyAllowance, (3600000 / 12).floor());
      expect(insight.topCategoryChanges.first.category.id, 'makan');

      // Split Bill -> 2 expense tx + 2 owedToMe debts
      final beforeTx = store.transactions.length;
      await store.addSplitBill(
        description: 'Makan Sushi',
        myShare: 100000,
        friendShares: const [
          SplitFriendShare(name: 'Budi', amount: 100000),
          SplitFriendShare(name: 'Sari', amount: 100000),
        ],
        categoryId: 'makan',
        walletId: store.defaultWalletId,
        date: now,
      );
      expect(store.transactions.length, beforeTx + 2);
      expect(store.debts.length, 2);
      expect(store.totalRemainingOwedToMe, 200000);
      expect(
        store.debts.every((d) => d.type == DebtType.owedToMe),
        isTrue,
      );

      // Upcoming due items within 3 days
      await store.addRecurring(
        title: 'Internet Rumah',
        type: TransactionType.expense,
        amount: 350000,
        categoryId: 'tagihan',
        walletId: store.defaultWalletId,
        dayOfMonth: 22,
      );
      final dueSoon = store.upcomingDueItems(now: now, withinDays: 3);
      expect(dueSoon.any((u) => u.title == 'Internet Rumah'), isTrue);

      // Backup & Restore JSON round-trip
      final backupJson = store.exportBackupJson();
      await store.clearAllData();
      expect(store.transactions, isEmpty);
      expect(store.debts, isEmpty);

      final summary = await store.importBackupJson(backupJson);
      expect(summary.transactions, beforeTx + 2);
      expect(summary.debts, 2);
      expect(store.transactions.length, beforeTx + 2);
      expect(store.totalRemainingOwedToMe, 200000);

      expect(
        () => store.importBackupJson('not json'),
        throwsA(isA<FormatException>()),
      );
    });

    testWidgets('PIN lock screen unlocks app and Dark Pastel theme renders cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final store = FinanceStore();
      await store.load();
      await store.setPin('4321');
      await store.setDarkTheme(true);

      await tester.pumpWidget(CatatUangApp(store: store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('CatatUang Terkunci'), findsOneWidget);

      // Enter PIN 4-3-2-1
      for (final d in ['4', '3', '2', '1']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('CatatUang Terkunci'), findsNothing);
      expect(find.text('CatatUang'), findsOneWidget);
      expect(find.text('Jatah Harian Aman'), findsOneWidget);
    });
  });
}
