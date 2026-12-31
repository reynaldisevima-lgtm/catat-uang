import 'package:material_ui/material_ui.dart';

enum TransactionType { expense, income, transfer }

enum WalletKind { cash, bank, ewallet, credit }

enum DebtType {
  /// Uang yang harus saya bayar ke orang lain
  owe,

  /// Uang orang lain yang harus dibayar ke saya (piutang)
  owedToMe,
}

Color parseHexColor(String hex, {Color fallback = const Color(0xFF0F9D8A)}) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final v = int.tryParse('FF$clean', radix: 16);
    if (v != null) return Color(v);
  } else if (clean.length == 8) {
    final v = int.tryParse(clean, radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

class FamilyRoles {
  static const String suami = 'Suami';
  static const String istri = 'Istri';
  static const String pribadi = 'Pribadi';

  static const List<String> all = [suami, istri, pribadi];

  static Color colorFor(String role) {
    switch (role) {
      case suami:
        return const Color(0xFF1D4ED8);
      case istri:
        return const Color(0xFFBE185D);
      default:
        return const Color(0xFF475569);
    }
  }
}

class FamilyBook {
  const FamilyBook({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    required this.invitedEmails,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final List<String> invitedEmails;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool isMember(String uid) => memberIds.contains(uid);
  bool isOwner(String uid) => ownerId == uid;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ownerId': ownerId,
        'memberIds': memberIds,
        'invitedEmails': invitedEmails,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory FamilyBook.fromJson(Map<String, dynamic> json) {
    return FamilyBook(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Buku Keluarga',
      ownerId: json['ownerId'] as String? ?? '',
      memberIds: (json['memberIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      invitedEmails: (json['invitedEmails'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

// -----------------------------------------------------------------------------
// Wallets (Multi-Dompet / Sumber Dana)
// -----------------------------------------------------------------------------

class WalletIcons {
  static const Map<String, IconData> byId = {
    'cash': Icons.payments_rounded,
    'bank': Icons.account_balance_rounded,
    'ewallet': Icons.phone_android_rounded,
    'credit': Icons.credit_card_rounded,
    'savings': Icons.savings_rounded,
    'wallet': Icons.account_balance_wallet_rounded,
  };

  static const List<String> palette = [
    '#0F9D8A',
    '#2563EB',
    '#7C3AED',
    '#DB2777',
    '#EA580C',
    '#D97706',
    '#059669',
    '#0891B2',
  ];

  static IconData iconFor(String id) =>
      byId[id] ?? Icons.account_balance_wallet_rounded;

  static String labelForKind(WalletKind kind) {
    switch (kind) {
      case WalletKind.cash:
        return 'Tunai';
      case WalletKind.bank:
        return 'Rekening Bank';
      case WalletKind.ewallet:
        return 'E-Wallet';
      case WalletKind.credit:
        return 'Kartu Kredit';
    }
  }
}

class WalletAccount {
  const WalletAccount({
    required this.id,
    required this.name,
    required this.kind,
    required this.initialBalance,
    required this.colorHex,
    required this.iconId,
    required this.createdAt,
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
  });

  final String id;
  final String name;
  final WalletKind kind;
  final int initialBalance;
  final String colorHex;
  final String iconId;
  final DateTime createdAt;
  final String addedByUid;
  final String addedByName;
  final String addedByRole;

  Color get color => parseHexColor(colorHex);
  IconData get icon => WalletIcons.iconFor(iconId);
  String get kindLabel => WalletIcons.labelForKind(kind);

  WalletAccount copyWith({
    String? id,
    String? name,
    WalletKind? kind,
    int? initialBalance,
    String? colorHex,
    String? iconId,
    DateTime? createdAt,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
  }) {
    return WalletAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      initialBalance: initialBalance ?? this.initialBalance,
      colorHex: colorHex ?? this.colorHex,
      iconId: iconId ?? this.iconId,
      createdAt: createdAt ?? this.createdAt,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'initialBalance': initialBalance,
        'colorHex': colorHex,
        'iconId': iconId,
        'createdAt': createdAt.toIso8601String(),
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
      };

  factory WalletAccount.fromJson(Map<String, dynamic> json) {
    final kindName = json['kind'] as String? ?? 'cash';
    final kind = WalletKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => WalletKind.cash,
    );
    return WalletAccount(
      id: json['id'] as String? ?? 'wallet_cash',
      name: json['name'] as String? ?? 'Tunai',
      kind: kind,
      initialBalance: (json['initialBalance'] as num?)?.toInt() ?? 0,
      colorHex: json['colorHex'] as String? ?? '#0F9D8A',
      iconId: json['iconId'] as String? ?? kind.name,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
    );
  }

  static List<WalletAccount> defaults() {
    final base = DateTime(2026, 1, 1);
    return [
      WalletAccount(
        id: 'wallet_cash',
        name: 'Tunai',
        kind: WalletKind.cash,
        initialBalance: 0,
        colorHex: '#0F9D8A',
        iconId: 'cash',
        createdAt: base,
      ),
      WalletAccount(
        id: 'wallet_bank',
        name: 'Rekening Bank',
        kind: WalletKind.bank,
        initialBalance: 0,
        colorHex: '#2563EB',
        iconId: 'bank',
        createdAt: base,
      ),
      WalletAccount(
        id: 'wallet_ewallet',
        name: 'E-Wallet',
        kind: WalletKind.ewallet,
        initialBalance: 0,
        colorHex: '#7C3AED',
        iconId: 'ewallet',
        createdAt: base,
      ),
    ];
  }
}

// -----------------------------------------------------------------------------
// Categories (Built-in + Custom Categories)
// -----------------------------------------------------------------------------

class CategoryOption {
  const CategoryOption({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.type,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final TransactionType type;
  final bool isCustom;
}

class CustomCategoryIcons {
  static const Map<String, IconData> byId = {
    'star': Icons.star_rounded,
    'coffee': Icons.local_cafe_rounded,
    'baby': Icons.child_friendly_rounded,
    'pet': Icons.pets_rounded,
    'home': Icons.home_rounded,
    'school': Icons.school_rounded,
    'gift': Icons.card_giftcard_rounded,
    'flight': Icons.flight_rounded,
    'gym': Icons.fitness_center_rounded,
    'car': Icons.directions_car_rounded,
    'shop': Icons.shopping_cart_rounded,
    'bill': Icons.bolt_rounded,
    'heart': Icons.favorite_rounded,
    'book': Icons.menu_book_rounded,
    'work': Icons.work_rounded,
    'invest': Icons.trending_up_rounded,
  };

  static const List<String> palette = [
    '#EA580C',
    '#DB2777',
    '#7C3AED',
    '#2563EB',
    '#0F9D8A',
    '#059669',
    '#D97706',
    '#E11D48',
    '#0891B2',
  ];

  static IconData iconFor(String id) => byId[id] ?? Icons.label_rounded;
}

class CustomCategory {
  const CustomCategory({
    required this.id,
    required this.label,
    required this.type,
    required this.iconId,
    required this.colorHex,
    required this.createdAt,
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
  });

  final String id;
  final String label;
  final TransactionType type; // expense or income
  final String iconId;
  final String colorHex;
  final DateTime createdAt;
  final String addedByUid;
  final String addedByName;
  final String addedByRole;

  CategoryOption toOption() => CategoryOption(
        id: id,
        label: label,
        icon: CustomCategoryIcons.iconFor(iconId),
        color: parseHexColor(colorHex),
        type: type,
        isCustom: true,
      );

  CustomCategory copyWith({
    String? id,
    String? label,
    TransactionType? type,
    String? iconId,
    String? colorHex,
    DateTime? createdAt,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
  }) {
    return CustomCategory(
      id: id ?? this.id,
      label: label ?? this.label,
      type: type ?? this.type,
      iconId: iconId ?? this.iconId,
      colorHex: colorHex ?? this.colorHex,
      createdAt: createdAt ?? this.createdAt,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'type': type == TransactionType.income ? 'income' : 'expense',
        'iconId': iconId,
        'colorHex': colorHex,
        'createdAt': createdAt.toIso8601String(),
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
      };

  factory CustomCategory.fromJson(Map<String, dynamic> json) {
    final t = json['type'] as String? ?? 'expense';
    return CustomCategory(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? 'Kustom',
      type: t == 'income' ? TransactionType.income : TransactionType.expense,
      iconId: json['iconId'] as String? ?? 'star',
      colorHex: json['colorHex'] as String? ?? '#0F9D8A',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
    );
  }
}

class FinanceCategories {
  static const CategoryOption transferCategory = CategoryOption(
    id: 'transfer',
    label: 'Transfer Dompet',
    icon: Icons.swap_horiz_rounded,
    color: Color(0xFF0284C7),
    type: TransactionType.transfer,
  );

  static const List<CategoryOption> expense = [
    CategoryOption(
      id: 'makan',
      label: 'Makan & Minum',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFEA580C),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'transport',
      label: 'Transportasi',
      icon: Icons.directions_car_rounded,
      color: Color(0xFF2563EB),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'belanja',
      label: 'Belanja',
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFFDB2777),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'tagihan',
      label: 'Tagihan & Pulsa',
      icon: Icons.receipt_long_rounded,
      color: Color(0xFF7C3AED),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'kesehatan',
      label: 'Kesehatan',
      icon: Icons.favorite_rounded,
      color: Color(0xFFDC2626),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'hiburan',
      label: 'Hiburan',
      icon: Icons.movie_rounded,
      color: Color(0xFF0891B2),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'tabungan_keluar',
      label: 'Setor Tabungan',
      icon: Icons.savings_rounded,
      color: Color(0xFFD97706),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'bayar_hutang',
      label: 'Bayar Hutang',
      icon: Icons.handshake_rounded,
      color: Color(0xFF9333EA),
      type: TransactionType.expense,
    ),
    CategoryOption(
      id: 'lainnya_keluar',
      label: 'Lainnya',
      icon: Icons.more_horiz_rounded,
      color: Color(0xFF64748B),
      type: TransactionType.expense,
    ),
  ];

  static const List<CategoryOption> income = [
    CategoryOption(
      id: 'gaji',
      label: 'Gaji',
      icon: Icons.work_rounded,
      color: Color(0xFF059669),
      type: TransactionType.income,
    ),
    CategoryOption(
      id: 'usaha',
      label: 'Usaha / Freelance',
      icon: Icons.storefront_rounded,
      color: Color(0xFF0D9488),
      type: TransactionType.income,
    ),
    CategoryOption(
      id: 'bonus',
      label: 'Bonus / Hadiah',
      icon: Icons.card_giftcard_rounded,
      color: Color(0xFF16A34A),
      type: TransactionType.income,
    ),
    CategoryOption(
      id: 'terima_piutang',
      label: 'Terima Piutang',
      icon: Icons.payments_rounded,
      color: Color(0xFF0284C7),
      type: TransactionType.income,
    ),
    CategoryOption(
      id: 'tarik_tabungan',
      label: 'Tarik Tabungan',
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFFD97706),
      type: TransactionType.income,
    ),
    CategoryOption(
      id: 'lainnya_masuk',
      label: 'Lainnya',
      icon: Icons.add_circle_outline_rounded,
      color: Color(0xFF475569),
      type: TransactionType.income,
    ),
  ];

  static List<CategoryOption> forType(
    TransactionType type, {
    List<CustomCategory> custom = const [],
  }) {
    if (type == TransactionType.transfer) return const [transferCategory];
    final builtIn = type == TransactionType.expense ? expense : income;
    final extras = custom
        .where((c) => c.type == type)
        .map((c) => c.toOption())
        .toList();
    return [...builtIn, ...extras];
  }

  static CategoryOption findById(
    String id,
    TransactionType type, {
    List<CustomCategory> custom = const [],
  }) {
    if (type == TransactionType.transfer) return transferCategory;
    final list = forType(type, custom: custom);
    for (final item in list) {
      if (item.id == id) return item;
    }
    return (type == TransactionType.expense ? expense : income).last;
  }
}

// -----------------------------------------------------------------------------
// Monthly Category Budget (Anggaran Bulanan)
// -----------------------------------------------------------------------------

class CategoryBudget {
  const CategoryBudget({
    required this.id,
    required this.categoryId,
    required this.monthlyLimit,
    required this.createdAt,
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
  });

  final String id;
  final String categoryId;
  final int monthlyLimit;
  final DateTime createdAt;
  final String addedByUid;
  final String addedByName;
  final String addedByRole;

  CategoryBudget copyWith({
    String? id,
    String? categoryId,
    int? monthlyLimit,
    DateTime? createdAt,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
  }) {
    return CategoryBudget(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      createdAt: createdAt ?? this.createdAt,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'categoryId': categoryId,
        'monthlyLimit': monthlyLimit,
        'createdAt': createdAt.toIso8601String(),
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
      };

  factory CategoryBudget.fromJson(Map<String, dynamic> json) {
    return CategoryBudget(
      id: json['id'] as String? ?? '',
      categoryId: json['categoryId'] as String? ?? 'makan',
      monthlyLimit: (json['monthlyLimit'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
    );
  }
}

// -----------------------------------------------------------------------------
// Recurring Transactions / Bills (Tagihan & Transaksi Rutin)
// -----------------------------------------------------------------------------

class RecurringTemplate {
  const RecurringTemplate({
    required this.id,
    required this.title,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.walletId,
    required this.dayOfMonth,
    required this.createdAt,
    this.note = '',
    this.lastPaidMonth = '',
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
  });

  final String id;
  final String title;
  final TransactionType type; // expense or income
  final int amount;
  final String categoryId;
  final String walletId;
  final int dayOfMonth; // 1..31
  final DateTime createdAt;
  final String note;
  final String lastPaidMonth; // "YYYY-MM"
  final String addedByUid;
  final String addedByName;
  final String addedByRole;

  static String monthKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}';

  bool isPaidForMonth(DateTime ref) => lastPaidMonth == monthKey(ref);

  bool isDueNow(DateTime ref) => !isPaidForMonth(ref) && ref.day >= dayOfMonth;

  RecurringTemplate copyWith({
    String? id,
    String? title,
    TransactionType? type,
    int? amount,
    String? categoryId,
    String? walletId,
    int? dayOfMonth,
    DateTime? createdAt,
    String? note,
    String? lastPaidMonth,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
  }) {
    return RecurringTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      walletId: walletId ?? this.walletId,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      createdAt: createdAt ?? this.createdAt,
      note: note ?? this.note,
      lastPaidMonth: lastPaidMonth ?? this.lastPaidMonth,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type == TransactionType.income ? 'income' : 'expense',
        'amount': amount,
        'categoryId': categoryId,
        'walletId': walletId,
        'dayOfMonth': dayOfMonth,
        'createdAt': createdAt.toIso8601String(),
        'note': note,
        'lastPaidMonth': lastPaidMonth,
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
      };

  factory RecurringTemplate.fromJson(Map<String, dynamic> json) {
    final t = json['type'] as String? ?? 'expense';
    return RecurringTemplate(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      type: t == 'income' ? TransactionType.income : TransactionType.expense,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      categoryId: json['categoryId'] as String? ?? 'tagihan',
      walletId: json['walletId'] as String? ?? 'wallet_cash',
      dayOfMonth: ((json['dayOfMonth'] as num?)?.toInt() ?? 1).clamp(1, 31),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      note: json['note'] as String? ?? '',
      lastPaidMonth: json['lastPaidMonth'] as String? ?? '',
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
    );
  }
}

// -----------------------------------------------------------------------------
// Transactions, Debts, Savings
// -----------------------------------------------------------------------------

class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.date,
    this.note = '',
    this.merchant = '',
    this.walletId = 'wallet_cash',
    this.toWalletId = '',
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
    this.createdAt,
  });

  final String id;
  final TransactionType type;
  final int amount;
  final String categoryId;
  final DateTime date;
  final String note;
  final String merchant;
  final String walletId;
  final String toWalletId;
  final String addedByUid;
  final String addedByName;
  final String addedByRole;
  final DateTime? createdAt;

  CategoryOption get category => FinanceCategories.findById(categoryId, type);

  FinanceTransaction copyWith({
    String? id,
    TransactionType? type,
    int? amount,
    String? categoryId,
    DateTime? date,
    String? note,
    String? merchant,
    String? walletId,
    String? toWalletId,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
    DateTime? createdAt,
  }) {
    return FinanceTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      date: date ?? this.date,
      note: note ?? this.note,
      merchant: merchant ?? this.merchant,
      walletId: walletId ?? this.walletId,
      toWalletId: toWalletId ?? this.toWalletId,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'categoryId': categoryId,
        'date': date.toIso8601String(),
        'note': note,
        'merchant': merchant,
        'walletId': walletId,
        'toWalletId': toWalletId,
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
        'createdAt': (createdAt ?? date).toIso8601String(),
      };

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'expense';
    final type = typeName == 'income'
        ? TransactionType.income
        : typeName == 'transfer'
            ? TransactionType.transfer
            : TransactionType.expense;
    final parsedDate =
        DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now();
    return FinanceTransaction(
      id: json['id'] as String? ?? '',
      type: type,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      categoryId: json['categoryId'] as String? ??
          (type == TransactionType.transfer
              ? 'transfer'
              : type == TransactionType.expense
                  ? 'lainnya_keluar'
                  : 'lainnya_masuk'),
      date: parsedDate,
      note: json['note'] as String? ?? '',
      merchant: json['merchant'] as String? ?? '',
      walletId: (json['walletId'] as String?)?.isNotEmpty == true
          ? json['walletId'] as String
          : 'wallet_cash',
      toWalletId: json['toWalletId'] as String? ?? '',
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? parsedDate,
    );
  }
}

class DebtPayment {
  const DebtPayment({
    required this.id,
    required this.amount,
    required this.date,
    this.note = '',
  });

  final String id;
  final int amount;
  final DateTime date;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory DebtPayment.fromJson(Map<String, dynamic> json) {
    return DebtPayment(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      note: json['note'] as String? ?? '',
    );
  }
}

class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.personName,
    required this.type,
    required this.totalAmount,
    required this.paidAmount,
    required this.createdAt,
    this.dueDate,
    this.note = '',
    this.payments = const [],
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
  });

  final String id;
  final String personName;
  final DebtType type;
  final int totalAmount;
  final int paidAmount;
  final DateTime createdAt;
  final DateTime? dueDate;
  final String note;
  final List<DebtPayment> payments;
  final String addedByUid;
  final String addedByName;
  final String addedByRole;

  int get remainingAmount => (totalAmount - paidAmount).clamp(0, totalAmount);

  bool get isSettled => remainingAmount == 0 && totalAmount > 0;

  double get progress =>
      totalAmount <= 0 ? 0 : (paidAmount / totalAmount).clamp(0.0, 1.0);

  bool get isOverdue {
    if (isSettled || dueDate == null) return false;
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final dueOnly = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return dueOnly.isBefore(todayOnly);
  }

  DebtRecord copyWith({
    String? id,
    String? personName,
    DebtType? type,
    int? totalAmount,
    int? paidAmount,
    DateTime? createdAt,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? note,
    List<DebtPayment>? payments,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
  }) {
    return DebtRecord(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      type: type ?? this.type,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      createdAt: createdAt ?? this.createdAt,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      note: note ?? this.note,
      payments: payments ?? this.payments,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'personName': personName,
        'type': type.name,
        'totalAmount': totalAmount,
        'paidAmount': paidAmount,
        'createdAt': createdAt.toIso8601String(),
        'dueDate': dueDate?.toIso8601String(),
        'note': note,
        'payments': payments.map((p) => p.toJson()).toList(),
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
      };

  factory DebtRecord.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'owe';
    final rawPayments = json['payments'] as List<dynamic>? ?? const [];
    return DebtRecord(
      id: json['id'] as String? ?? '',
      personName: json['personName'] as String? ?? '',
      type: typeName == 'owedToMe' ? DebtType.owedToMe : DebtType.owe,
      totalAmount: (json['totalAmount'] as num?)?.toInt() ?? 0,
      paidAmount: (json['paidAmount'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      note: json['note'] as String? ?? '',
      payments: rawPayments
          .whereType<Map<String, dynamic>>()
          .map(DebtPayment.fromJson)
          .toList(),
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
    );
  }
}

class SavingsEntry {
  const SavingsEntry({
    required this.id,
    required this.amount,
    required this.isDeposit,
    required this.date,
    this.note = '',
  });

  final String id;
  final int amount;
  final bool isDeposit;
  final DateTime date;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'isDeposit': isDeposit,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory SavingsEntry.fromJson(Map<String, dynamic> json) {
    return SavingsEntry(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      isDeposit: json['isDeposit'] as bool? ?? true,
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      note: json['note'] as String? ?? '',
    );
  }
}

class SavingsIconOption {
  const SavingsIconOption({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color color;
}

class SavingsIcons {
  static const List<SavingsIconOption> all = [
    SavingsIconOption(
      id: 'darurat',
      label: 'Dana Darurat',
      icon: Icons.shield_rounded,
      color: Color(0xFF0F766E),
    ),
    SavingsIconOption(
      id: 'gadget',
      label: 'Gadget',
      icon: Icons.phone_iphone_rounded,
      color: Color(0xFF2563EB),
    ),
    SavingsIconOption(
      id: 'liburan',
      label: 'Liburan',
      icon: Icons.flight_takeoff_rounded,
      color: Color(0xFF0891B2),
    ),
    SavingsIconOption(
      id: 'rumah',
      label: 'Rumah',
      icon: Icons.home_rounded,
      color: Color(0xFFD97706),
    ),
    SavingsIconOption(
      id: 'kendaraan',
      label: 'Kendaraan',
      icon: Icons.two_wheeler_rounded,
      color: Color(0xFF7C3AED),
    ),
    SavingsIconOption(
      id: 'pendidikan',
      label: 'Pendidikan',
      icon: Icons.school_rounded,
      color: Color(0xFFDB2777),
    ),
    SavingsIconOption(
      id: 'umum',
      label: 'Tabungan',
      icon: Icons.savings_rounded,
      color: Color(0xFF16A34A),
    ),
  ];

  static SavingsIconOption findById(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return all.last;
  }
}

class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.targetAmount,
    required this.savedAmount,
    required this.iconId,
    required this.createdAt,
    this.targetDate,
    this.note = '',
    this.entries = const [],
    this.addedByUid = '',
    this.addedByName = 'Saya',
    this.addedByRole = FamilyRoles.pribadi,
  });

  final String id;
  final String name;
  final int targetAmount;
  final int savedAmount;
  final String iconId;
  final DateTime createdAt;
  final DateTime? targetDate;
  final String note;
  final List<SavingsEntry> entries;
  final String addedByUid;
  final String addedByName;
  final String addedByRole;

  SavingsIconOption get iconOption => SavingsIcons.findById(iconId);

  int get remainingAmount =>
      targetAmount > savedAmount ? targetAmount - savedAmount : 0;

  bool get isReached => targetAmount > 0 && savedAmount >= targetAmount;

  double get progress =>
      targetAmount <= 0 ? 0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  SavingsGoal copyWith({
    String? id,
    String? name,
    int? targetAmount,
    int? savedAmount,
    String? iconId,
    DateTime? createdAt,
    DateTime? targetDate,
    bool clearTargetDate = false,
    String? note,
    List<SavingsEntry>? entries,
    String? addedByUid,
    String? addedByName,
    String? addedByRole,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      iconId: iconId ?? this.iconId,
      createdAt: createdAt ?? this.createdAt,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      note: note ?? this.note,
      entries: entries ?? this.entries,
      addedByUid: addedByUid ?? this.addedByUid,
      addedByName: addedByName ?? this.addedByName,
      addedByRole: addedByRole ?? this.addedByRole,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'targetAmount': targetAmount,
        'savedAmount': savedAmount,
        'iconId': iconId,
        'createdAt': createdAt.toIso8601String(),
        'targetDate': targetDate?.toIso8601String(),
        'note': note,
        'entries': entries.map((e) => e.toJson()).toList(),
        'addedByUid': addedByUid,
        'addedByName': addedByName,
        'addedByRole': addedByRole,
      };

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'] as List<dynamic>? ?? const [];
    return SavingsGoal(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      targetAmount: (json['targetAmount'] as num?)?.toInt() ?? 0,
      savedAmount: (json['savedAmount'] as num?)?.toInt() ?? 0,
      iconId: json['iconId'] as String? ?? 'umum',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      targetDate: json['targetDate'] != null
          ? DateTime.tryParse(json['targetDate'] as String)
          : null,
      note: json['note'] as String? ?? '',
      entries: rawEntries
          .whereType<Map<String, dynamic>>()
          .map(SavingsEntry.fromJson)
          .toList(),
      addedByUid: json['addedByUid'] as String? ?? '',
      addedByName: json['addedByName'] as String? ?? 'Saya',
      addedByRole: json['addedByRole'] as String? ?? FamilyRoles.pribadi,
    );
  }
}
