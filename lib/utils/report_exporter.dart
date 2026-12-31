import '../models/finance_models.dart';
import '../state/finance_store.dart';
import 'formatters.dart';

class ReportExporter {
  static String _csvCell(String raw) {
    final escaped = raw.replaceAll('"', '""');
    if (escaped.contains(',') ||
        escaped.contains('"') ||
        escaped.contains('\n') ||
        escaped.contains('\r')) {
      return '"$escaped"';
    }
    return escaped;
  }

  /// Menghasilkan string CSV (Excel-ready dengan UTF-8 BOM).
  static String buildCsv({
    required FinanceStore store,
    required List<FinanceTransaction> transactions,
    required String periodLabel,
  }) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln(
      'Tanggal,Tipe,Kategori,Dompet,Dompet Tujuan,Nominal,Pencatat,Toko,Catatan',
    );
    for (final tx in transactions) {
      final cat = store.categoryForTransaction(tx);
      final fromWallet = store.walletNameById(tx.walletId);
      final toWallet =
          tx.toWalletId.isNotEmpty ? store.walletNameById(tx.toWalletId) : '';
      final typeLabel = tx.type == TransactionType.income
          ? 'Pemasukan'
          : tx.type == TransactionType.transfer
              ? 'Transfer'
              : 'Pengeluaran';
      final dateStr =
          '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}';

      buf.writeln([
        _csvCell(dateStr),
        _csvCell(typeLabel),
        _csvCell(cat.label),
        _csvCell(fromWallet),
        _csvCell(toWallet),
        tx.amount.toString(),
        _csvCell(tx.addedByRole),
        _csvCell(tx.merchant),
        _csvCell(tx.note),
      ].join(','));
    }

    final totalInc = store.sumByType(transactions, TransactionType.income);
    final totalExp = store.sumByType(transactions, TransactionType.expense);
    buf.writeln();
    buf.writeln('Ringkasan,$periodLabel,,,,,,,');
    buf.writeln('Total Pemasukan,,,,,$totalInc,,,');
    buf.writeln('Total Pengeluaran,,,,,$totalExp,,,');
    buf.writeln('Selisih Arus Kas,,,,,${totalInc - totalExp},,,');
    return buf.toString();
  }

  /// Menghasilkan ringkasan teks rapi untuk ditempel ke WhatsApp/Catatan/Email.
  static String buildReadableSummary({
    required FinanceStore store,
    required List<FinanceTransaction> transactions,
    required String periodLabel,
  }) {
    final inc = store.sumByType(transactions, TransactionType.income);
    final exp = store.sumByType(transactions, TransactionType.expense);
    final net = inc - exp;
    final splits = store.roleSplitSummary(transactions);

    final buf = StringBuffer()
      ..writeln('=== LAPORAN CATATUANG ($periodLabel) ===')
      ..writeln('Total Saldo Bersih : ${IdFormatters.rupiahRaw(store.totalBalance)}')
      ..writeln('Pemasukan          : ${IdFormatters.rupiahRaw(inc)}')
      ..writeln('Pengeluaran        : ${IdFormatters.rupiahRaw(exp)}')
      ..writeln('Selisih Arus Kas   : ${IdFormatters.rupiahRaw(net, showSign: true)}')
      ..writeln('Jumlah Transaksi   : ${transactions.length}');

    if (splits.isNotEmpty) {
      buf.writeln('\n--- Ringkasan Suami–Istri ---');
      for (final s in splits) {
        buf.writeln(
          '• ${s.role}: Masuk ${IdFormatters.rupiahRaw(s.income)} | Keluar ${IdFormatters.rupiahRaw(s.expense)} (${s.transactionCount}x)',
        );
      }
    }

    final breakdown = store.expenseBreakdown(transactions);
    if (breakdown.isNotEmpty) {
      buf.writeln('\n--- Pengeluaran per Kategori ---');
      for (final b in breakdown) {
        buf.writeln(
          '• ${b.category.label}: ${IdFormatters.rupiahRaw(b.total)} (${b.percentage.toStringAsFixed(0)}%)',
        );
      }
    }

    buf.writeln('\n--- Saldo Dompet ---');
    for (final w in store.wallets) {
      buf.writeln(
        '• ${w.name} (${w.kindLabel}): ${IdFormatters.rupiahRaw(store.walletBalance(w.id))}',
      );
    }

    return buf.toString();
  }
}
