import '../models/finance_models.dart';

class QuickInputResult {
  const QuickInputResult({
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.walletId,
    required this.date,
    required this.note,
    required this.rawText,
  });

  final TransactionType type;
  final int amount;
  final String categoryId;
  final String walletId;
  final DateTime date;
  final String note;
  final String rawText;
}

/// Parses casual Indonesian quick-input text such as
/// "kopi kenangan 29rb gopay" or "gaji masuk 5,5jt bca".
class QuickInputParser {
  static QuickInputResult? parse(
    String rawText, {
    required List<WalletAccount> wallets,
    List<CustomCategory> customCategories = const [],
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;

    final ref = now ?? DateTime.now();
    var working = _normalizeSpokenNumbers(trimmed);

    final amountHit = _parseAmount(working);
    if (amountHit == null || amountHit.value <= 0) return null;
    working = _cutRange(working, amountHit.start, amountHit.end);

    final dateHit = _parseRelativeDate(working, ref);
    working = dateHit.remaining;

    final lowerAll = trimmed.toLowerCase();
    final txType = _inferType(lowerAll);

    final walletHit = _inferWallet(working, lowerAll, wallets);
    working = walletHit.remaining;

    final catId = _inferCategory(lowerAll, txType, customCategories);
    final note = _polishNote(working, fallback: trimmed);

    return QuickInputResult(
      type: txType,
      amount: amountHit.value,
      categoryId: catId,
      walletId: walletHit.walletId,
      date: dateHit.date,
      note: note,
      rawText: trimmed,
    );
  }

  /// Converts spoken Indonesian number phrases (from Apple Speech / Google Voice)
  /// into digit shorthand so `_parseAmount` handles them cleanly.
  static String _normalizeSpokenNumbers(String input) {
    var out = input;

    // Shorthand prefix units: sejuta, seribu, setengah juta, setengah ribu
    out = out.replaceAllMapped(
      RegExp(r'\bsetengah\s+juta\b', caseSensitive: false),
      (_) => '500000',
    );
    out = out.replaceAllMapped(
      RegExp(r'\bsejuta\b', caseSensitive: false),
      (_) => '1 juta',
    );
    out = out.replaceAllMapped(
      RegExp(r'\bseribu\b', caseSensitive: false),
      (_) => '1 ribu',
    );

    // Spoken decimal before unit: e.g. "lima koma lima juta", "5 setengah juta"
    out = out.replaceAllMapped(
      RegExp(
        r'\b(\d+|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan)\s+(?:setengah)\s+(juta|jt|ribu|rb)\b',
        caseSensitive: false,
      ),
      (m) {
        final whole = _wordToDigit(m.group(1)!) ?? m.group(1)!;
        return '$whole,5 ${m.group(2)!}';
      },
    );
    out = out.replaceAllMapped(
      RegExp(
        r'\b(\d+|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan)\s+koma\s+(\d+|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan)\s+(juta|jt|ribu|rb)\b',
        caseSensitive: false,
      ),
      (m) {
        final whole = _wordToDigit(m.group(1)!) ?? m.group(1)!;
        final frac = _wordToDigit(m.group(2)!) ?? m.group(2)!;
        return '$whole,$frac ${m.group(3)!}';
      },
    );

    // Spoken 1..999 number words immediately followed by juta/ribu/miliar
    const numWordPat =
        r'(?:seratus|sebelas|sepuluh|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|ratus|puluh|belas)';
    out = out.replaceAllMapped(
      RegExp(
        '\\b($numWordPat(?:\\s+$numWordPat)*)\\s+(miliar|milyar|juta|jt|ribu|rb)\\b',
        caseSensitive: false,
      ),
      (m) {
        final parsed = _parseIndonesianWords(m.group(1)!);
        if (parsed == null || parsed <= 0) return m.group(0)!;
        return '$parsed ${m.group(2)!}';
      },
    );

    return out;
  }

  static String? _wordToDigit(String word) {
    return switch (word.toLowerCase()) {
      'satu' => '1',
      'dua' => '2',
      'tiga' => '3',
      'empat' => '4',
      'lima' => '5',
      'enam' => '6',
      'tujuh' => '7',
      'delapan' => '8',
      'sembilan' => '9',
      _ => null,
    };
  }

  static int? _parseIndonesianWords(String phrase) {
    final tokens = phrase
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return null;

    const units = <String, int>{
      'satu': 1,
      'dua': 2,
      'tiga': 3,
      'empat': 4,
      'lima': 5,
      'enam': 6,
      'tujuh': 7,
      'delapan': 8,
      'sembilan': 9,
      'sepuluh': 10,
      'sebelas': 11,
      'seratus': 100,
    };

    var total = 0;
    var current = 0;
    for (final t in tokens) {
      if (units.containsKey(t)) {
        final v = units[t]!;
        if (v == 100) {
          total += 100;
        } else {
          current += v;
        }
      } else if (t == 'ratus') {
        total += (current == 0 ? 1 : current) * 100;
        current = 0;
      } else if (t == 'puluh') {
        total += (current == 0 ? 1 : current) * 10;
        current = 0;
      } else if (t == 'belas') {
        total += (current == 0 ? 1 : current) + 10;
        current = 0;
      } else {
        return null;
      }
    }
    total += current;
    return total > 0 ? total : null;
  }

  static _NumHit? _parseAmount(String text) {
    final scaledRe = RegExp(
      r'(?:rp\.?\s*)?(\d+(?:[.,]\d+)?)\s*(miliar|milyar|juta|jt|ribu|rb|k)\b',
      caseSensitive: false,
    );
    final m1 = scaledRe.firstMatch(text);
    if (m1 != null) {
      final rawNum = m1.group(1)!.replaceAll(',', '.');
      final unit = m1.group(2)!.toLowerCase();
      final parsed = double.tryParse(rawNum);
      if (parsed != null && parsed > 0) {
        final factor = (unit == 'miliar' || unit == 'milyar')
            ? 1000000000
            : (unit == 'juta' || unit == 'jt')
                ? 1000000
                : 1000;
        final amt = (parsed * factor).round();
        if (amt > 0) {
          return _NumHit(amt, m1.start, m1.end);
        }
      }
    }

    final plainRe = RegExp(
      r'(?:rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{3,})(?!\s*hari\b)',
      caseSensitive: false,
    );
    final m2 = plainRe.firstMatch(text);
    if (m2 != null) {
      final clean = m2.group(1)!.replaceAll(RegExp(r'[^0-9]'), '');
      final amt = int.tryParse(clean) ?? 0;
      if (amt > 0) {
        return _NumHit(amt, m2.start, m2.end);
      }
    }

    return null;
  }

  static _DateHit _parseRelativeDate(String text, DateTime ref) {
    final daysAgoRe = RegExp(
      r'\b(\d{1,2})\s*hari\s*(?:yg\s+|yang\s+)?lalu\b',
      caseSensitive: false,
    );
    final mDays = daysAgoRe.firstMatch(text);
    if (mDays != null) {
      final n = int.tryParse(mDays.group(1)!) ?? 0;
      return _DateHit(
        ref.subtract(Duration(days: n)),
        _cutRange(text, mDays.start, mDays.end),
      );
    }

    final yesterdayRe = RegExp(r'\b(kemarin|kmrn)\b', caseSensitive: false);
    final mYest = yesterdayRe.firstMatch(text);
    if (mYest != null) {
      return _DateHit(
        ref.subtract(const Duration(days: 1)),
        _cutRange(text, mYest.start, mYest.end),
      );
    }

    final todayRe = RegExp(r'\b(hari\s+ini|tadi)\b', caseSensitive: false);
    final mToday = todayRe.firstMatch(text);
    if (mToday != null) {
      return _DateHit(ref, _cutRange(text, mToday.start, mToday.end));
    }

    return _DateHit(ref, text);
  }

  static TransactionType _inferType(String lower) {
    const cues = [
      'gaji',
      'gajian',
      'masuk',
      'bonus',
      'thr',
      'komisi',
      'dividen',
      'freelance',
      'honor',
      'cashback',
      'refund',
      'terima',
      'omzet',
      'omset',
      'jualan',
      'pemasukan',
      'cair',
    ];
    for (final cue in cues) {
      if (_containsWord(lower, cue)) return TransactionType.income;
    }
    return TransactionType.expense;
  }

  static _WalletHit _inferWallet(
    String working,
    String lowerAll,
    List<WalletAccount> wallets,
  ) {
    final fallback = wallets.isNotEmpty ? wallets.first.id : 'wallet_cash';

    const specs = <(String, WalletKind)>[
      ('shopeepay', WalletKind.ewallet),
      ('spay', WalletKind.ewallet),
      ('gopay', WalletKind.ewallet),
      ('ovo', WalletKind.ewallet),
      ('dana', WalletKind.ewallet),
      ('linkaja', WalletKind.ewallet),
      ('qris', WalletKind.ewallet),
      ('ewallet', WalletKind.ewallet),
      ('seabank', WalletKind.bank),
      ('mandiri', WalletKind.bank),
      ('jenius', WalletKind.bank),
      ('bca', WalletKind.bank),
      ('bri', WalletKind.bank),
      ('bni', WalletKind.bank),
      ('bsi', WalletKind.bank),
      ('jago', WalletKind.bank),
      ('blu', WalletKind.bank),
      ('bank', WalletKind.bank),
      ('rekening', WalletKind.bank),
      ('paylater', WalletKind.credit),
      ('kredit', WalletKind.credit),
      ('cc', WalletKind.credit),
      ('tunai', WalletKind.cash),
      ('cash', WalletKind.cash),
    ];

    for (final (kw, kind) in specs) {
      final rx = RegExp('\\b${RegExp.escape(kw)}\\b', caseSensitive: false);
      final hit = rx.firstMatch(working);
      if (hit != null) {
        return _WalletHit(
          _resolveWallet(wallets, kw, kind, fallback),
          _cutRange(working, hit.start, hit.end),
        );
      }
    }

    for (final w in wallets) {
      final words = w.name
          .toLowerCase()
          .split(RegExp(r'[\s/,-]+'))
          .where((t) => t.length >= 3);
      for (final token in words) {
        final rx = RegExp('\\b${RegExp.escape(token)}\\b', caseSensitive: false);
        final hit = rx.firstMatch(working);
        if (hit != null) {
          return _WalletHit(w.id, _cutRange(working, hit.start, hit.end));
        }
      }
    }

    for (final (kw, kind) in specs) {
      if (_containsWord(lowerAll, kw)) {
        return _WalletHit(_resolveWallet(wallets, kw, kind, fallback), working);
      }
    }

    return _WalletHit(fallback, working);
  }

  static String _resolveWallet(
    List<WalletAccount> wallets,
    String keyword,
    WalletKind kind,
    String fallback,
  ) {
    final lo = keyword.toLowerCase();
    for (final w in wallets) {
      if (w.name.toLowerCase().contains(lo)) return w.id;
    }
    for (final w in wallets) {
      if (w.kind == kind) return w.id;
    }
    return fallback;
  }

  static String _inferCategory(
    String lower,
    TransactionType type,
    List<CustomCategory> customCategories,
  ) {
    for (final c in customCategories) {
      if (c.type != type) continue;
      final parts = c.label
          .toLowerCase()
          .split(RegExp(r'[\s&/,-]+'))
          .where((p) => p.length >= 3);
      for (final p in parts) {
        if (_containsWord(lower, p)) return c.id;
      }
    }

    if (type == TransactionType.income) {
      if (_anyWord(lower, ['gaji', 'gajian', 'upah'])) return 'gaji';
      if (_anyWord(lower, ['usaha', 'jualan', 'omzet', 'omset', 'freelance', 'order', 'pesanan'])) {
        return 'usaha';
      }
      if (_anyWord(lower, ['bonus', 'thr', 'komisi', 'cashback', 'dividen', 'hadiah'])) {
        return 'bonus';
      }
      if (_anyWord(lower, ['piutang', 'balikin', 'lunas'])) {
        return 'terima_piutang';
      }
      if (_anyWord(lower, ['tabungan', 'cair'])) return 'tarik_tabungan';
      return 'lainnya_masuk';
    }

    if (_anyWord(lower, [
      'kopi', 'ngopi', 'makan', 'sarapan', 'nasi', 'ayam', 'bakso', 'mie',
      'soto', 'sate', 'warteg', 'padang', 'kafe', 'cafe', 'resto', 'jajan',
      'snack', 'minum', 'boba', 'roti', 'gofood', 'grabfood', 'kenangan',
    ])) {
      return 'makan';
    }
    if (_anyWord(lower, [
      'bensin', 'bbm', 'pertalite', 'pertamax', 'parkir', 'tol', 'gojek',
      'grab', 'ojol', 'kereta', 'krl', 'mrt', 'bus', 'tiket', 'servis', 'oli',
    ])) {
      return 'transport';
    }
    if (_anyWord(lower, [
      'listrik', 'pln', 'token', 'air', 'pdam', 'wifi', 'internet', 'pulsa',
      'kuota', 'bpjs', 'asuransi', 'kos', 'kost', 'sewa', 'tagihan', 'pajak',
    ])) {
      return 'tagihan';
    }
    if (_anyWord(lower, [
      'belanja', 'indomaret', 'alfamart', 'pasar', 'sayur', 'dapur', 'beras',
      'sabun', 'susu', 'popok', 'shopee', 'tokopedia', 'baju', 'galon', 'gas',
    ])) {
      return 'belanja';
    }
    if (_anyWord(lower, [
      'obat', 'apotek', 'dokter', 'klinik', 'vitamin', 'gigi', 'gym',
    ])) {
      return 'kesehatan';
    }
    if (_anyWord(lower, [
      'nonton', 'bioskop', 'game', 'wisata', 'liburan', 'hotel', 'buku', 'hobi',
    ])) {
      return 'hiburan';
    }
    if (_anyWord(lower, ['nabung', 'tabungan', 'investasi', 'emas', 'saham'])) {
      return 'tabungan_keluar';
    }
    if (_anyWord(lower, ['hutang', 'utang', 'cicilan', 'pinjaman'])) {
      return 'bayar_hutang';
    }
    return 'lainnya_keluar';
  }

  static bool _containsWord(String lower, String word) {
    return RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(lower);
  }

  static bool _anyWord(String lower, List<String> words) {
    for (final w in words) {
      if (_containsWord(lower, w)) return true;
    }
    return false;
  }

  static String _cutRange(String s, int start, int end) {
    final left = s.substring(0, start).trimRight();
    final right = s.substring(end).trimLeft();
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    return '$left $right';
  }

  static String _polishNote(String raw, {required String fallback}) {
    var out = raw
        .replaceAll(
          RegExp(r'\b(via|pakai|pake|dengan|dari|ke)\s*$', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r'^\s*(beli|bayar|buat|untuk)\s+', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'^[\s,.\-]+|[\s,.\-]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (out.isEmpty) out = fallback.trim();
    if (out.isEmpty) return '';
    return out[0].toUpperCase() + out.substring(1);
  }
}

class _NumHit {
  const _NumHit(this.value, this.start, this.end);
  final int value;
  final int start;
  final int end;
}

class _DateHit {
  const _DateHit(this.date, this.remaining);
  final DateTime date;
  final String remaining;
}

class _WalletHit {
  const _WalletHit(this.walletId, this.remaining);
  final String walletId;
  final String remaining;
}
