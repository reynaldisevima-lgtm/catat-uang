import 'package:catat_uang/app.dart';
import 'package:catat_uang/models/finance_models.dart';
import 'package:catat_uang/state/finance_store.dart';
import 'package:catat_uang/utils/formatters.dart';
import 'package:catat_uang/utils/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
    test('extracts total, merchant, date, and category from Indomaret receipt', () {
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

  group('FinanceStore', () {
    test('tracks transactions, debts, savings, family role, and persists across reload', () async {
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
  });

  group('CatatUangApp widget', () {
    testWidgets('renders 4 tabs, Baca Nota sheet, and Family Book sheet', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final store = FinanceStore();
      await store.load();
      await store.loadSampleData();

      await tester.pumpWidget(CatatUangApp(store: store));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Beranda with Baca Nota & Family Book pill
      expect(find.text('CatatUang'), findsOneWidget);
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
      Navigator.of(tester.element(find.text('Buku Keuangan Suami–Istri'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Statistik
      await tester.tap(find.text('Statistik'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Statistik & Grafik'), findsOneWidget);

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
}
