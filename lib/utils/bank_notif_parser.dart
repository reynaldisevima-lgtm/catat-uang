import '../models/finance_models.dart';

class SupportedBankApp {
  const SupportedBankApp({
    required this.id,
    required this.name,
    required this.walletKind,
    required this.packages,
    required this.keywords,
  });

  final String id;
  final String name;
  final WalletKind walletKind;
  final List<String> packages;
  final List<String> keywords;
}

class ParsedBankNotif {
  const ParsedBankNotif({
    required this.type,
    required this.amount,
    required this.sourceId,
    required this.sourceName,
    required this.suggestedWalletKind,
    required this.suggestedCategoryId,
    required this.merchant,
    required this.note,
    required this.rawText,
    required this.timestamp,
    required this.fingerprint,
  });

  final TransactionType type; // income or expense
  final int amount;
  final String sourceId;
  final String sourceName;
  final WalletKind suggestedWalletKind;
  final String suggestedCategoryId;
  final String merchant;
  final String note;
  final String rawText;
  final DateTime timestamp;
  final String fingerprint;
}

class CapturedBankNotif {
  const CapturedBankNotif({
    required this.id,
    required this.type,
    required this.amount,
    required this.sourceName,
    required this.walletId,
    required this.categoryId,
    required this.merchant,
    required this.note,
    required this.rawText,
    required this.timestamp,
    required this.fingerprint,
  });

  final String id;
  final TransactionType type;
  final int amount;
  final String sourceName;
  final String walletId;
  final String categoryId;
  final String merchant;
  final String note;
  final String rawText;
  final DateTime timestamp;
  final String fingerprint;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type == TransactionType.income ? 'income' : 'expense',
        'amount': amount,
        'sourceName': sourceName,
        'walletId': walletId,
        'categoryId': categoryId,
        'merchant': merchant,
        'note': note,
        'rawText': rawText,
        'timestamp': timestamp.toIso8601String(),
        'fingerprint': fingerprint,
      };

  factory CapturedBankNotif.fromJson(Map<String, dynamic> json) {
    final t = json['type'] as String? ?? 'expense';
    return CapturedBankNotif(
      id: json['id'] as String? ?? '',
      type: t == 'income' ? TransactionType.income : TransactionType.expense,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      sourceName: json['sourceName'] as String? ?? 'Bank / E-Wallet',
      walletId: json['walletId'] as String? ?? 'wallet_bank',
      categoryId: json['categoryId'] as String? ?? 'belanja',
      merchant: json['merchant'] as String? ?? '',
      note: json['note'] as String? ?? '',
      rawText: json['rawText'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
      fingerprint: json['fingerprint'] as String? ?? '',
    );
  }
}

class BankNotifParser {
  static const List<SupportedBankApp> supportedApps = [
    SupportedBankApp(
      id: 'bca',
      name: 'BCA / myBCA',
      walletKind: WalletKind.bank,
      packages: ['com.bca', 'com.bca.mybca.omni.android', 'com.bcadigital.blu'],
      keywords: ['bca', 'mybca', 'm-bca', 'flazz', 'blu'],
    ),
    SupportedBankApp(
      id: 'mandiri',
      name: "Livin' Mandiri",
      walletKind: WalletKind.bank,
      packages: ['id.bmri.livin', 'com.bankmandiri.mandirionline'],
      keywords: ['mandiri', "livin'", 'livin'],
    ),
    SupportedBankApp(
      id: 'bri',
      name: 'BRImo',
      walletKind: WalletKind.bank,
      packages: ['id.co.bri.brimo'],
      keywords: ['brimo', 'bri'],
    ),
    SupportedBankApp(
      id: 'bni',
      name: 'wondr / BNI',
      walletKind: WalletKind.bank,
      packages: ['id.bni.wondr', 'src.com.bni'],
      keywords: ['wondr', 'bni'],
    ),
    SupportedBankApp(
      id: 'bsi',
      name: 'BSI / BYOND',
      walletKind: WalletKind.bank,
      packages: ['com.bsm.activity2', 'id.co.bankbsi.superapp'],
      keywords: ['bsi', 'byond'],
    ),
    SupportedBankApp(
      id: 'seabank',
      name: 'SeaBank',
      walletKind: WalletKind.bank,
      packages: ['id.co.bankbkemobile.digitalbank'],
      keywords: ['seabank'],
    ),
    SupportedBankApp(
      id: 'jago',
      name: 'Bank Jago',
      walletKind: WalletKind.bank,
      packages: ['com.jago.digitalBanking'],
      keywords: ['jago'],
    ),
    SupportedBankApp(
      id: 'cimb',
      name: 'OCTO / CIMB',
      walletKind: WalletKind.bank,
      packages: ['id.co.cimbniaga.mobile.android'],
      keywords: ['octo', 'cimb'],
    ),
    SupportedBankApp(
      id: 'gopay',
      name: 'GoPay',
      walletKind: WalletKind.ewallet,
      packages: ['com.gojek.gopay', 'com.gojek.app'],
      keywords: ['gopay', 'gojek'],
    ),
    SupportedBankApp(
      id: 'ovo',
      name: 'OVO',
      walletKind: WalletKind.ewallet,
      packages: ['ovo.id'],
      keywords: ['ovo'],
    ),
    SupportedBankApp(
      id: 'dana',
      name: 'DANA',
      walletKind: WalletKind.ewallet,
      packages: ['id.dana'],
      keywords: ['dana'],
    ),
    SupportedBankApp(
      id: 'shopeepay',
      name: 'ShopeePay',
      walletKind: WalletKind.ewallet,
      packages: ['com.shopee.id', 'com.shopeepay.id'],
      keywords: ['shopeepay', 'spay'],
    ),
    SupportedBankApp(
      id: 'linkaja',
      name: 'LinkAja',
      walletKind: WalletKind.ewallet,
      packages: ['com.telkom.mwallet'],
      keywords: ['linkaja'],
    ),
  ];

  static List<String> packagesForBankIds(Set<String> enabledIds) {
    final out = <String>[];
    for (final app in supportedApps) {
      if (enabledIds.contains(app.id)) {
        out.addAll(app.packages);
      }
    }
    return out;
  }

  static final RegExp _ignoreOtpOrPromo = RegExp(
    r'\b(kode\s*otp|otp\b|pin\s*rahasia|jangan\s+berikan|rahasia|verifikasi\s+login|promo\b|diskon\s+s/d|cashback\s+hingga|voucher\s+gratis|klaim\s+sekarang|menangkan|undian)\b',
    caseSensitive: false,
  );

  static final RegExp _confirmedTxKeyword = RegExp(
    r'\b(berhasil|sukses|diterima|masuk|terpotong|pembayaran|bayar|transfer|qris|debit|kredit|debited|credited|top\s*up|tarik\s+tunai|pembelian)\b',
    caseSensitive: false,
  );

  static final RegExp _incomePattern = RegExp(
    r'\b(uang\s+masuk|dana\s+masuk|transfer\s+masuk|saldo\s+bertambah|menerima\s+(?:dana|transfer|uang|pembayaran)?|berhasil\s+diterima|telah\s+diterima|pembayaran\s+diterima|top\s*up\s+(?:saldo\s+)?berhasil|isi\s+saldo\s+berhasil|cashback\s+diterima|terima\s+dana|terima\s+transfer|kiriman\s+dari|incoming\s+transfer|credited|kredit\s+sebesar|masuk\s+sebesar|masuk\s+rp)\b',
    caseSensitive: false,
  );

  static final RegExp _expensePattern = RegExp(
    r'\b(pembayaran|bayar|dibayar|qris|transfer\s+(?:berhasil\s+)?ke\b|kirim\s+(?:uang|dana)\s+ke|debit|debited|terpotong|pengeluaran|transaksi\s+(?:di|berhasil)|pembelian|tagihan|tarik\s+tunai|keluar\s+sebesar|berhasil\s+dikirim|payment\s+to|purchase\s+at)\b',
    caseSensitive: false,
  );

  static final RegExp _moneyPattern = RegExp(
    r'(?:rp\.?\s*|idr\s*)(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d{4,10})(?!\d)',
    caseSensitive: false,
  );

  static final RegExp _fallbackAmountPattern = RegExp(
    r'\b(?:sebesar|nominal|jumlah|total)\s*(?:rp\.?\s*|idr\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{4,10})\b',
    caseSensitive: false,
  );

  static final RegExp _merchantPattern = RegExp(
    r'(?:\b(?:di|ke|dari|merchant|penerima|pengirim|at|to|from)\s+)([A-Za-z0-9][A-Za-z0-9 .&/\-]{2,36})',
    caseSensitive: false,
  );

  static ParsedBankNotif? parse({
    required String text,
    String title = '',
    String packageName = '',
    DateTime? timestamp,
  }) {
    final combined = [title.trim(), text.trim()]
        .where((s) => s.isNotEmpty)
        .join(' — ');
    if (combined.length < 6) return null;

    // Filter out OTPs / marketing promos unless clearly a real transaction.
    if (_ignoreOtpOrPromo.hasMatch(combined) &&
        !_confirmedTxKeyword.hasMatch(combined)) {
      return null;
    }
    if (RegExp(r'\b(kode\s*otp|jangan\s+berikan|pin\s*rahasia)\b',
            caseSensitive: false)
        .hasMatch(combined)) {
      return null;
    }

    final amount = _extractAmount(combined);
    if (amount == null || amount < 500 || amount > 1000000000000) {
      return null;
    }

    // Must contain at least one financial transaction signal to avoid parsing random text.
    if (!_confirmedTxKeyword.hasMatch(combined) &&
        !_incomePattern.hasMatch(combined) &&
        !_expensePattern.hasMatch(combined)) {
      return null;
    }

    final source = _detectSource(packageName: packageName, text: combined);
    final type = _detectType(combined);
    final merchant = _extractMerchant(combined, sourceName: source?.name ?? '');
    final categoryId = _suggestCategory(
      type: type,
      merchant: merchant,
      fullText: combined,
    );

    final srcName = source?.name ?? 'Notif Bank';
    final cleanNote = merchant.isNotEmpty
        ? '$merchant ($srcName)'
        : '$srcName: ${_truncate(text.trim().isNotEmpty ? text.trim() : title.trim(), 70)}';

    final ts = timestamp ?? DateTime.now();
    final bucket = ts.millisecondsSinceEpoch ~/ 120000; // 2-minute dedup window
    final norm = combined.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final fp = '${source?.id ?? "gen"}_${type.name}_${amount}_${bucket}_${norm.hashCode}';

    return ParsedBankNotif(
      type: type,
      amount: amount,
      sourceId: source?.id ?? 'generic',
      sourceName: srcName,
      suggestedWalletKind: source?.walletKind ?? WalletKind.bank,
      suggestedCategoryId: categoryId,
      merchant: merchant,
      note: cleanNote,
      rawText: combined,
      timestamp: ts,
      fingerprint: fp,
    );
  }

  static int? _extractAmount(String text) {
    final m = _moneyPattern.firstMatch(text) ??
        _fallbackAmountPattern.firstMatch(text);
    if (m == null) return null;
    return _parseMoneyToken(m.group(1)!);
  }

  static int? _parseMoneyToken(String raw) {
    var s = raw.trim();
    // Strip trailing decimal fraction like ",00" or ".00"
    if (RegExp(r'[.,]\d{1,2}$').hasMatch(s)) {
      final sepIdx = s.lastIndexOf(RegExp(r'[.,]'));
      final afterLen = s.length - sepIdx - 1;
      if (afterLen == 1 || afterLen == 2) {
        s = s.substring(0, sepIdx);
      }
    }
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits);
  }

  static SupportedBankApp? _detectSource({
    required String packageName,
    required String text,
  }) {
    final pkg = packageName.trim().toLowerCase();
    if (pkg.isNotEmpty) {
      for (final app in supportedApps) {
        if (app.packages.any((p) => p.toLowerCase() == pkg)) {
          return app;
        }
      }
    }
    final lo = text.toLowerCase();
    for (final app in supportedApps) {
      for (final kw in app.keywords) {
        if (RegExp(r'\b' + RegExp.escape(kw) + r'\b', caseSensitive: false)
            .hasMatch(lo)) {
          return app;
        }
      }
    }
    return null;
  }

  static TransactionType _detectType(String text) {
    final hasIncome = _incomePattern.hasMatch(text);
    final hasExpense = _expensePattern.hasMatch(text);
    if (hasIncome && !hasExpense) return TransactionType.income;
    if (hasExpense && !hasIncome) return TransactionType.expense;
    if (hasIncome && hasExpense) {
      // e.g. "Transfer masuk dari Budi" or "Top up saldo berhasil" -> income
      if (RegExp(
              r'\b(uang\s+masuk|dana\s+masuk|transfer\s+masuk|menerima|diterima|top\s*up\s+(?:saldo\s+)?berhasil|isi\s+saldo|kredit|credited)\b',
              caseSensitive: false)
          .hasMatch(text)) {
        return TransactionType.income;
      }
    }
    return TransactionType.expense;
  }

  static String _extractMerchant(String text, {required String sourceName}) {
    final m = _merchantPattern.firstMatch(text);
    if (m == null) return '';
    var cand = (m.group(1) ?? '').trim();
    // Cut off before money / status keywords
    cand = cand.split(RegExp(
      r'\b(sebesar|rp\.?|idr|berhasil|sukses|pada|tgl|tanggal|dengan|via|menggunakan|saldo|sisa)\b',
      caseSensitive: false,
    )).first.trim();
    cand = cand.replaceAll(RegExp(r'[\s\-.,:;!]+$'), '').trim();
    if (cand.length < 2) return '';
    if (sourceName.isNotEmpty &&
        cand.toLowerCase() == sourceName.toLowerCase()) {
      return '';
    }
    return cand.length > 40 ? cand.substring(0, 40).trim() : cand;
  }

  static String _suggestCategory({
    required TransactionType type,
    required String merchant,
    required String fullText,
  }) {
    if (type == TransactionType.income) {
      final lo = '$merchant $fullText'.toLowerCase();
      if (RegExp(r'\b(gaji|payroll|salary)\b').hasMatch(lo)) return 'gaji';
      if (RegExp(r'\b(bonus|cashback|hadiah|reward)\b').hasMatch(lo)) {
        return 'bonus';
      }
      if (RegExp(r'\b(usaha|toko|jualan|invoice|freelance)\b').hasMatch(lo)) {
        return 'usaha';
      }
      return 'lainnya_masuk';
    }

    String? matchExpense(String t) {
      if (t.isEmpty) return null;
      final lo = t.toLowerCase();
      if (RegExp(
              r'\b(indomaret|alfamart|alfamidi|superindo|hypermart|transmart|tokopedia|shopee|blibli|lazada|minimarket|swalayan)\b')
          .hasMatch(lo)) {
        return 'belanja';
      }
      if (RegExp(
              r'\b(pertamina|shell|spbu|bensin|parkir|tol|gojek|grab|maxim|kai|mrt|transjakarta|bluebird)\b')
          .hasMatch(lo)) {
        return 'transport';
      }
      if (RegExp(r'\b(apotek|apotik|kimia farma|k24|klinik|rs |rumah sakit|dokter|halodoc)\b')
          .hasMatch(lo)) {
        return 'kesehatan';
      }
      if (RegExp(
              r'\b(pln|listrik|token|pdam|indihome|biznet|telkomsel|indosat|xl|pulsa|paket data|bpjs|wifi|tagihan)\b')
          .hasMatch(lo)) {
        return 'tagihan';
      }
      if (RegExp(r'\b(xxi|cgv|bioskop|netflix|spotify|youtube|tiket|traveloka)\b')
          .hasMatch(lo)) {
        return 'hiburan';
      }
      if (RegExp(
              r'\b(kopi|coffee|starbucks|kenangan|fore|cafe|resto|warung|bakso|mie|ayam|soto|nasi|burger|kfc|mcd|hokben|gofood|grabfood|shopeefood|bakery|roti)\b')
          .hasMatch(lo)) {
        return 'makan';
      }
      return null;
    }

    return matchExpense(merchant) ?? matchExpense(fullText) ?? 'belanja';
  }

  static String _truncate(String s, int maxLen) =>
      s.length <= maxLen ? s : '${s.substring(0, maxLen)}…';
}
