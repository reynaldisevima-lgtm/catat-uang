import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/finance_models.dart';
import '../services/firebase_sync_service.dart';
import '../services/ios_native_bridge.dart';
import '../utils/bank_notif_parser.dart';
import '../utils/formatters.dart';

enum PeriodFilter { daily, monthly, all }

class CategoryBreakdown {
  const CategoryBreakdown({
    required this.category,
    required this.total,
    required this.percentage,
    required this.count,
  });

  final CategoryOption category;
  final int total;
  final double percentage;
  final int count;
}

class DailyCashflowPoint {
  const DailyCashflowPoint({
    required this.date,
    required this.income,
    required this.expense,
  });

  final DateTime date;
  final int income;
  final int expense;
}

class BudgetStatus {
  const BudgetStatus({
    required this.budget,
    required this.category,
    required this.spent,
  });

  final CategoryBudget budget;
  final CategoryOption category;
  final int spent;

  int get remaining => budget.monthlyLimit - spent;
  double get ratio =>
      budget.monthlyLimit <= 0 ? 0 : spent / budget.monthlyLimit;
  bool get isOverBudget => spent > budget.monthlyLimit;
  bool get isWarning => !isOverBudget && ratio >= 0.8;
}

class RoleSplitSummary {
  const RoleSplitSummary({
    required this.role,
    required this.income,
    required this.expense,
    required this.transactionCount,
    required this.expenseShare,
    required this.incomeShare,
  });

  final String role;
  final int income;
  final int expense;
  final int transactionCount;
  final double expenseShare;
  final double incomeShare;

  int get net => income - expense;
}

class FinanceStore extends ChangeNotifier {
  FinanceStore({FirebaseSyncService? syncService})
      : _syncService = syncService ?? FirebaseSyncService();

  static const String _storageKey = 'catatuang_store_v1';
  static const String _cloudPrefsKey = 'catatuang_cloud_v1';
  static const String _notifPrefsKey = 'catatuang_notif_store_v1';

  final FirebaseSyncService _syncService;
  final List<FinanceTransaction> _transactions = [];
  final List<DebtRecord> _debts = [];
  final List<SavingsGoal> _savingsGoals = [];
  final List<WalletAccount> _wallets = [];
  final List<CategoryBudget> _budgets = [];
  final List<RecurringTemplate> _recurring = [];
  final List<CustomCategory> _customCategories = [];

  final List<CapturedBankNotif> _pendingBankNotifs = [];
  final List<String> _seenNotifFingerprints = [];
  bool _autoSaveBankNotifs = false;
  Set<String> _enabledBankIds =
      BankNotifParser.supportedApps.map((a) => a.id).toSet();

  CloudUserSession? _cloudUser;
  String _familyRole = FamilyRoles.suami;
  List<FamilyBook> _familyBooks = [];
  String? _activeBookId;
  bool _isSyncing = false;
  String? _syncError;
  DateTime? _lastSyncedAt;
  Timer? _pollTimer;

  bool _loaded = false;
  int _idSeed = 0;

  bool get isLoaded => _loaded;
  List<FinanceTransaction> get transactions => List.unmodifiable(_transactions);
  List<DebtRecord> get debts => List.unmodifiable(_debts);
  List<SavingsGoal> get savingsGoals => List.unmodifiable(_savingsGoals);
  List<WalletAccount> get wallets => List.unmodifiable(
        _wallets.isEmpty ? WalletAccount.defaults() : _wallets,
      );
  List<CategoryBudget> get budgets => List.unmodifiable(_budgets);
  List<RecurringTemplate> get recurringTemplates =>
      List.unmodifiable(_recurring);
  List<CustomCategory> get customCategories =>
      List.unmodifiable(_customCategories);

  List<CapturedBankNotif> get pendingBankNotifs =>
      List.unmodifiable(_pendingBankNotifs);
  bool get autoSaveBankNotifs => _autoSaveBankNotifs;
  Set<String> get enabledBankIds => Set.unmodifiable(_enabledBankIds);

  CloudUserSession? get cloudUser => _cloudUser;
  bool get isSignedIn => _cloudUser != null;
  String get familyRole => _familyRole;
  List<FamilyBook> get familyBooks => List.unmodifiable(_familyBooks);
  String? get activeBookId => _activeBookId;
  bool get isSyncing => _isSyncing;
  String? get syncError => _syncError;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  FamilyBook? get activeBook {
    if (_activeBookId == null) return null;
    for (final b in _familyBooks) {
      if (b.id == _activeBookId) return b;
    }
    return null;
  }

  bool get isUsingSharedCloudBook => isSignedIn && activeBook != null;

  List<FamilyBook> get memberBooks {
    final uid = _cloudUser?.uid;
    if (uid == null) return const [];
    return _familyBooks.where((b) => b.isMember(uid)).toList();
  }

  List<FamilyBook> get pendingInviteBooks {
    final uid = _cloudUser?.uid;
    final email = _cloudUser?.email.toLowerCase();
    if (uid == null || email == null || email.isEmpty) return const [];
    return _familyBooks
        .where(
          (b) =>
              !b.isMember(uid) &&
              b.invitedEmails.any((e) => e.toLowerCase() == email),
        )
        .toList();
  }

  String _nextId(String prefix) {
    _idSeed += 1;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSeed';
  }

  String get _currentAuthorUid => _cloudUser?.uid ?? '';
  String get _currentAuthorName =>
      (_cloudUser?.displayName.isNotEmpty == true)
          ? _cloudUser!.displayName
          : _familyRole;

  List<CategoryOption> categoriesForType(TransactionType type) =>
      FinanceCategories.forType(type, custom: _customCategories);

  CategoryOption categoryById(String id, TransactionType type) =>
      FinanceCategories.findById(id, type, custom: _customCategories);

  CategoryOption categoryForTransaction(FinanceTransaction tx) =>
      categoryById(tx.categoryId, tx.type);

  WalletAccount? walletById(String id) {
    for (final w in wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  String walletNameById(String id) {
    final found = walletById(id);
    if (found != null) return found.name;
    return wallets.first.name;
  }

  String get defaultWalletId => wallets.first.id;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    _transactions.clear();
    _debts.clear();
    _savingsGoals.clear();
    _wallets.clear();
    _budgets.clear();
    _recurring.clear();
    _customCategories.clear();

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final txList = decoded['transactions'] as List<dynamic>? ?? const [];
        final debtList = decoded['debts'] as List<dynamic>? ?? const [];
        final goalList = decoded['savingsGoals'] as List<dynamic>? ?? const [];
        final walletList = decoded['wallets'] as List<dynamic>? ?? const [];
        final budgetList = decoded['budgets'] as List<dynamic>? ?? const [];
        final recList = decoded['recurring'] as List<dynamic>? ?? const [];
        final catList =
            decoded['customCategories'] as List<dynamic>? ?? const [];

        _transactions.addAll(
          txList
              .whereType<Map<String, dynamic>>()
              .map(FinanceTransaction.fromJson),
        );
        _debts.addAll(
          debtList.whereType<Map<String, dynamic>>().map(DebtRecord.fromJson),
        );
        _savingsGoals.addAll(
          goalList.whereType<Map<String, dynamic>>().map(SavingsGoal.fromJson),
        );
        _wallets.addAll(
          walletList
              .whereType<Map<String, dynamic>>()
              .map(WalletAccount.fromJson),
        );
        _budgets.addAll(
          budgetList
              .whereType<Map<String, dynamic>>()
              .map(CategoryBudget.fromJson),
        );
        _recurring.addAll(
          recList
              .whereType<Map<String, dynamic>>()
              .map(RecurringTemplate.fromJson),
        );
        _customCategories.addAll(
          catList
              .whereType<Map<String, dynamic>>()
              .map(CustomCategory.fromJson),
        );
        _sortAll();
      } catch (err) {
        debugPrint('CatatUang: gagal memuat data tersimpan: $err');
      }
    }

    if (_wallets.isEmpty) {
      _wallets.addAll(WalletAccount.defaults());
    }

    final cloudRaw = prefs.getString(_cloudPrefsKey);
    if (cloudRaw != null && cloudRaw.isNotEmpty) {
      try {
        final cd = jsonDecode(cloudRaw) as Map<String, dynamic>;
        _familyRole = cd['familyRole'] as String? ?? FamilyRoles.suami;
        _activeBookId = cd['activeBookId'] as String?;
        if (cd['cloudUser'] is Map<String, dynamic>) {
          _cloudUser = CloudUserSession.fromJson(
            cd['cloudUser'] as Map<String, dynamic>,
          );
        }
        final rawBooks = cd['familyBooks'] as List<dynamic>? ?? const [];
        _familyBooks = rawBooks
            .whereType<Map<String, dynamic>>()
            .map(FamilyBook.fromJson)
            .toList();
      } catch (err) {
        debugPrint('CatatUang: gagal memuat konfigurasi cloud: $err');
      }
    }

    final notifRaw = prefs.getString(_notifPrefsKey);
    _pendingBankNotifs.clear();
    _seenNotifFingerprints.clear();
    if (notifRaw != null && notifRaw.isNotEmpty) {
      try {
        final nd = jsonDecode(notifRaw) as Map<String, dynamic>;
        _autoSaveBankNotifs = nd['autoSave'] as bool? ?? false;
        final enabled = nd['enabledBankIds'] as List<dynamic>?;
        if (enabled != null) {
          _enabledBankIds = enabled.whereType<String>().toSet();
        }
        final pending = nd['pending'] as List<dynamic>? ?? const [];
        _pendingBankNotifs.addAll(
          pending
              .whereType<Map<String, dynamic>>()
              .map(CapturedBankNotif.fromJson),
        );
        final seen = nd['seenFingerprints'] as List<dynamic>? ?? const [];
        _seenNotifFingerprints.addAll(seen.whereType<String>());
      } catch (err) {
        debugPrint('CatatUang: gagal memuat konfigurasi notif bank: $err');
      }
    }

    _loaded = true;
    notifyListeners();

    unawaited(
      IosNativeBridge.setAllowedBankPackages(
        BankNotifParser.packagesForBankIds(_enabledBankIds),
      ),
    );
    unawaited(syncNativeBankNotifs());

    if (isUsingSharedCloudBook) {
      _startAutoPoll();
      unawaited(syncNow());
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startAutoPoll() {
    _pollTimer?.cancel();
    if (!isUsingSharedCloudBook) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (isUsingSharedCloudBook && !_isSyncing) {
        unawaited(syncNow(silent: true));
      }
    });
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'version': 2,
      'transactions': _transactions.map((t) => t.toJson()).toList(),
      'debts': _debts.map((d) => d.toJson()).toList(),
      'savingsGoals': _savingsGoals.map((g) => g.toJson()).toList(),
      'wallets': _wallets.map((w) => w.toJson()).toList(),
      'budgets': _budgets.map((b) => b.toJson()).toList(),
      'recurring': _recurring.map((r) => r.toJson()).toList(),
      'customCategories': _customCategories.map((c) => c.toJson()).toList(),
    });
    await prefs.setString(_storageKey, payload);
  }

  Future<void> _persistCloudPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'familyRole': _familyRole,
      'activeBookId': _activeBookId,
      'cloudUser': _cloudUser?.toJson(),
      'familyBooks': _familyBooks.map((b) => b.toJson()).toList(),
    });
    await prefs.setString(_cloudPrefsKey, payload);
  }

  Future<void> _persistNotifPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'autoSave': _autoSaveBankNotifs,
      'enabledBankIds': _enabledBankIds.toList(),
      'pending': _pendingBankNotifs.map((n) => n.toJson()).toList(),
      'seenFingerprints': _seenNotifFingerprints,
    });
    await prefs.setString(_notifPrefsKey, payload);
  }

  void _sortAll() {
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    _debts.sort((a, b) {
      if (a.isSettled != b.isSettled) return a.isSettled ? 1 : -1;
      return b.createdAt.compareTo(a.createdAt);
    });
    _savingsGoals.sort((a, b) {
      if (a.isReached != b.isReached) return a.isReached ? 1 : -1;
      return b.createdAt.compareTo(a.createdAt);
    });
    _recurring.sort((a, b) => a.dayOfMonth.compareTo(b.dayOfMonth));
  }

  // ---------------------------------------------------------------------------
  // Cloud Auth & Family Book Management (Suami–Istri)
  // ---------------------------------------------------------------------------

  Future<void> setFamilyRole(String role) async {
    if (!FamilyRoles.all.contains(role)) return;
    _familyRole = role;
    notifyListeners();
    await _persistCloudPrefs();

    if (_cloudUser != null) {
      try {
        final fresh = await _ensureFreshSession();
        await _syncService.upsertUserProfile(
          session: fresh,
          familyRole: _familyRole,
          activeBookId: _activeBookId ?? '',
        );
      } catch (err) {
        debugPrint('CatatUang: gagal update peran cloud: $err');
      }
    }
  }

  Future<bool> signInWithGoogle() async {
    _isSyncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final session = await _syncService.signInWithGoogleIos();
      if (session == null) {
        _isSyncing = false;
        notifyListeners();
        return false;
      }
      _cloudUser = session;
      await _syncService.upsertUserProfile(
        session: session,
        familyRole: _familyRole,
        activeBookId: _activeBookId ?? '',
      );
      await _refreshBooksInternal(session);
      if (_activeBookId == null && memberBooks.isNotEmpty) {
        _activeBookId = memberBooks.first.id;
      }
      await _persistCloudPrefs();
      if (isUsingSharedCloudBook) {
        await _pullActiveBookData(session);
        _startAutoPoll();
      }
      _isSyncing = false;
      notifyListeners();
      return true;
    } catch (err) {
      _isSyncing = false;
      _syncError = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> signOutCloud() async {
    _pollTimer?.cancel();
    _cloudUser = null;
    _familyBooks = [];
    _activeBookId = null;
    _syncError = null;
    notifyListeners();
    await _persistCloudPrefs();
  }

  Future<CloudUserSession> _ensureFreshSession() async {
    final current = _cloudUser!;
    final fresh = await _syncService.ensureFreshToken(current);
    if (fresh.idToken != current.idToken) {
      _cloudUser = fresh;
      await _persistCloudPrefs();
    }
    return fresh;
  }

  Future<void> _refreshBooksInternal(CloudUserSession session) async {
    _familyBooks = await _syncService.fetchBooksForUser(session);
    if (_activeBookId != null &&
        !_familyBooks
            .any((b) => b.id == _activeBookId && b.isMember(session.uid))) {
      _activeBookId = null;
    }
  }

  Future<void> refreshFamilyBooks() async {
    if (_cloudUser == null) return;
    _isSyncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final fresh = await _ensureFreshSession();
      await _refreshBooksInternal(fresh);
      await _persistCloudPrefs();
      _isSyncing = false;
      notifyListeners();
    } catch (err) {
      _isSyncing = false;
      _syncError = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  Future<FamilyBook?> createFamilyBook({
    required String name,
    String? inviteSpouseEmail,
    bool uploadExistingLocalData = true,
  }) async {
    if (_cloudUser == null) return null;
    _isSyncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final fresh = await _ensureFreshSession();
      final created = await _syncService.createFamilyBook(
        session: fresh,
        name: name,
        inviteSpouseEmail: inviteSpouseEmail,
      );
      _familyBooks = [created, ..._familyBooks];
      _activeBookId = created.id;
      await _syncService.upsertUserProfile(
        session: fresh,
        familyRole: _familyRole,
        activeBookId: created.id,
      );

      if (uploadExistingLocalData) {
        for (final w in _wallets) {
          await _syncService.upsertWallet(
            session: fresh,
            bookId: created.id,
            wallet: w.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
        for (final c in _customCategories) {
          await _syncService.upsertCustomCategory(
            session: fresh,
            bookId: created.id,
            cat: c.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
        for (final b in _budgets) {
          await _syncService.upsertBudget(
            session: fresh,
            bookId: created.id,
            budget: b.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
        for (final r in _recurring) {
          await _syncService.upsertRecurring(
            session: fresh,
            bookId: created.id,
            rec: r.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
        for (final tx in _transactions) {
          await _syncService.upsertTransaction(
            session: fresh,
            bookId: created.id,
            tx: tx.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
        for (final d in _debts) {
          await _syncService.upsertDebt(
            session: fresh,
            bookId: created.id,
            debt: d.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
        for (final g in _savingsGoals) {
          await _syncService.upsertSavingsGoal(
            session: fresh,
            bookId: created.id,
            goal: g.copyWith(
              addedByUid: fresh.uid,
              addedByName: fresh.displayName,
              addedByRole: _familyRole,
            ),
          );
        }
      }

      await _pullActiveBookData(fresh);
      await _persistCloudPrefs();
      _startAutoPoll();
      _isSyncing = false;
      notifyListeners();
      return created;
    } catch (err) {
      _isSyncing = false;
      _syncError = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<bool> inviteSpouse(String email) async {
    final book = activeBook;
    if (_cloudUser == null || book == null) return false;
    _isSyncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final fresh = await _ensureFreshSession();
      final updated = await _syncService.inviteSpouseToBook(
        session: fresh,
        book: book,
        spouseEmail: email,
      );
      _familyBooks = [
        for (final b in _familyBooks) b.id == updated.id ? updated : b,
      ];
      await _persistCloudPrefs();
      _isSyncing = false;
      notifyListeners();
      return true;
    } catch (err) {
      _isSyncing = false;
      _syncError = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> acceptInvitation(FamilyBook book) async {
    if (_cloudUser == null) return false;
    _isSyncing = true;
    _syncError = null;
    notifyListeners();
    try {
      final fresh = await _ensureFreshSession();
      final joined = await _syncService.acceptBookInvitation(
        session: fresh,
        book: book,
      );
      _familyBooks = [
        for (final b in _familyBooks) b.id == joined.id ? joined : b,
      ];
      _activeBookId = joined.id;
      await _syncService.upsertUserProfile(
        session: fresh,
        familyRole: _familyRole,
        activeBookId: joined.id,
      );
      await _pullActiveBookData(fresh);
      await _persistCloudPrefs();
      _startAutoPoll();
      _isSyncing = false;
      notifyListeners();
      return true;
    } catch (err) {
      _isSyncing = false;
      _syncError = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> selectFamilyBook(FamilyBook book) async {
    if (_cloudUser == null) return;
    _activeBookId = book.id;
    await _persistCloudPrefs();
    _startAutoPoll();
    await syncNow();
  }

  Future<void> useLocalPersonalBook() async {
    _pollTimer?.cancel();
    _activeBookId = null;
    _syncError = null;
    await _persistCloudPrefs();
    notifyListeners();
  }

  Future<void> syncNow({bool silent = false}) async {
    if (!isUsingSharedCloudBook) return;
    if (!silent) {
      _isSyncing = true;
      _syncError = null;
      notifyListeners();
    }
    try {
      final fresh = await _ensureFreshSession();
      await _refreshBooksInternal(fresh);
      if (isUsingSharedCloudBook) {
        await _pullActiveBookData(fresh);
      }
      await _persistCloudPrefs();
      _lastSyncedAt = DateTime.now();
      _isSyncing = false;
      notifyListeners();
    } catch (err) {
      _isSyncing = false;
      if (!silent) {
        _syncError = err.toString().replaceFirst('Exception: ', '');
      }
      notifyListeners();
    }
  }

  Future<void> _pullActiveBookData(CloudUserSession session) async {
    final bookId = _activeBookId;
    if (bookId == null) return;
    final snap = await _syncService.fetchBookData(
      session: session,
      bookId: bookId,
    );
    _transactions
      ..clear()
      ..addAll(snap.transactions);
    _debts
      ..clear()
      ..addAll(snap.debts);
    _savingsGoals
      ..clear()
      ..addAll(snap.savingsGoals);
    _wallets
      ..clear()
      ..addAll(
          snap.wallets.isNotEmpty ? snap.wallets : WalletAccount.defaults());
    _budgets
      ..clear()
      ..addAll(snap.budgets);
    _recurring
      ..clear()
      ..addAll(snap.recurringTemplates);
    _customCategories
      ..clear()
      ..addAll(snap.customCategories);
    _sortAll();
    _lastSyncedAt = DateTime.now();
    await _persist();
  }

  Future<void> _syncRun(
      Future<void> Function(CloudUserSession s, String bookId) op) async {
    if (!isUsingSharedCloudBook) return;
    final bookId = _activeBookId!;
    try {
      final fresh = await _ensureFreshSession();
      await op(fresh, bookId);
      _lastSyncedAt = DateTime.now();
      _syncError = null;
    } catch (err) {
      _syncError = err.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // 1. Wallets (Multi-Dompet) & Transfers CRUD
  // ---------------------------------------------------------------------------

  Future<WalletAccount> addWallet({
    required String name,
    required WalletKind kind,
    int initialBalance = 0,
    String colorHex = '#0F9D8A',
    String? iconId,
  }) async {
    final wallet = WalletAccount(
      id: _nextId('wlt'),
      name: name.trim(),
      kind: kind,
      initialBalance: initialBalance,
      colorHex: colorHex,
      iconId: iconId ?? kind.name,
      createdAt: DateTime.now(),
      addedByUid: _currentAuthorUid,
      addedByName: _currentAuthorName,
      addedByRole: _familyRole,
    );
    _wallets.add(wallet);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertWallet(session: s, bookId: bookId, wallet: wallet));
    return wallet;
  }

  Future<void> updateWallet(WalletAccount updated) async {
    final idx = _wallets.indexWhere((w) => w.id == updated.id);
    if (idx == -1) return;
    _wallets[idx] = updated;
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertWallet(session: s, bookId: bookId, wallet: updated));
  }

  Future<void> deleteWallet(String id) async {
    if (_wallets.length <= 1) return;
    _wallets.removeWhere((w) => w.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.deleteWallet(session: s, bookId: bookId, walletId: id));
  }

  int walletBalance(String walletId) {
    final wallet = walletById(walletId);
    int bal = wallet?.initialBalance ?? 0;
    final fallbackId = defaultWalletId;
    for (final tx in _transactions) {
      final src = tx.walletId.isEmpty ? fallbackId : tx.walletId;
      if (tx.type == TransactionType.income) {
        if (src == walletId) bal += tx.amount;
      } else if (tx.type == TransactionType.expense) {
        if (src == walletId) bal -= tx.amount;
      } else if (tx.type == TransactionType.transfer) {
        if (src == walletId) bal -= tx.amount;
        if (tx.toWalletId == walletId) bal += tx.amount;
      }
    }
    return bal;
  }

  Future<FinanceTransaction?> addTransfer({
    required String fromWalletId,
    required String toWalletId,
    required int amount,
    required DateTime date,
    String note = '',
  }) async {
    if (amount <= 0 || fromWalletId == toWalletId) return null;
    final fromName = walletNameById(fromWalletId);
    final toName = walletNameById(toWalletId);
    final autoNote = note.trim().isNotEmpty
        ? '$fromName → $toName (${note.trim()})'
        : '$fromName → $toName';
    return addTransaction(
      type: TransactionType.transfer,
      amount: amount,
      categoryId: 'transfer',
      date: date,
      note: autoNote,
      walletId: fromWalletId,
      toWalletId: toWalletId,
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Monthly Category Budgets (Anggaran Bulanan)
  // ---------------------------------------------------------------------------

  Future<CategoryBudget> setBudget({
    required String categoryId,
    required int monthlyLimit,
  }) async {
    final existingIdx = _budgets.indexWhere((b) => b.categoryId == categoryId);
    final CategoryBudget budget;
    if (existingIdx != -1) {
      budget = _budgets[existingIdx].copyWith(monthlyLimit: monthlyLimit);
      _budgets[existingIdx] = budget;
    } else {
      budget = CategoryBudget(
        id: 'bdg_$categoryId',
        categoryId: categoryId,
        monthlyLimit: monthlyLimit,
        createdAt: DateTime.now(),
        addedByUid: _currentAuthorUid,
        addedByName: _currentAuthorName,
        addedByRole: _familyRole,
      );
      _budgets.add(budget);
    }
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertBudget(session: s, bookId: bookId, budget: budget));
    return budget;
  }

  Future<void> deleteBudget(String id) async {
    _budgets.removeWhere((b) => b.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.deleteBudget(session: s, bookId: bookId, budgetId: id));
  }

  List<BudgetStatus> budgetStatusesForMonth(DateTime monthRef) {
    final monthExpenses = _transactions.where(
      (tx) =>
          tx.type == TransactionType.expense &&
          IdFormatters.isSameMonth(tx.date, monthRef),
    );
    final spentByCat = <String, int>{};
    for (final tx in monthExpenses) {
      spentByCat[tx.categoryId] = (spentByCat[tx.categoryId] ?? 0) + tx.amount;
    }
    final list = _budgets.map((b) {
      final cat = categoryById(b.categoryId, TransactionType.expense);
      return BudgetStatus(
        budget: b,
        category: cat,
        spent: spentByCat[b.categoryId] ?? 0,
      );
    }).toList();
    list.sort((a, b) => b.ratio.compareTo(a.ratio));
    return list;
  }

  List<BudgetStatus> alertBudgetsForMonth(DateTime monthRef) =>
      budgetStatusesForMonth(monthRef)
          .where((s) => s.isOverBudget || s.isWarning)
          .toList();

  // ---------------------------------------------------------------------------
  // 3. Recurring Transactions & Bills (Tagihan & Transaksi Rutin)
  // ---------------------------------------------------------------------------

  Future<RecurringTemplate> addRecurring({
    required String title,
    required TransactionType type,
    required int amount,
    required String categoryId,
    required String walletId,
    required int dayOfMonth,
    String note = '',
  }) async {
    final rec = RecurringTemplate(
      id: _nextId('rec'),
      title: title.trim(),
      type: type == TransactionType.income
          ? TransactionType.income
          : TransactionType.expense,
      amount: amount,
      categoryId: categoryId,
      walletId: walletId.isNotEmpty ? walletId : defaultWalletId,
      dayOfMonth: dayOfMonth.clamp(1, 31),
      note: note.trim(),
      createdAt: DateTime.now(),
      addedByUid: _currentAuthorUid,
      addedByName: _currentAuthorName,
      addedByRole: _familyRole,
    );
    _recurring.add(rec);
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertRecurring(session: s, bookId: bookId, rec: rec));
    return rec;
  }

  Future<void> updateRecurring(RecurringTemplate updated) async {
    final idx = _recurring.indexWhere((r) => r.id == updated.id);
    if (idx == -1) return;
    _recurring[idx] = updated;
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertRecurring(session: s, bookId: bookId, rec: updated));
  }

  Future<void> deleteRecurring(String id) async {
    _recurring.removeWhere((r) => r.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.deleteRecurring(session: s, bookId: bookId, recId: id));
  }

  Future<FinanceTransaction?> payRecurringNow(
    String recId, {
    DateTime? date,
  }) async {
    final idx = _recurring.indexWhere((r) => r.id == recId);
    if (idx == -1) return null;
    final current = _recurring[idx];
    final payDate = date ?? DateTime.now();
    final updatedRec = current.copyWith(
      lastPaidMonth: RecurringTemplate.monthKey(payDate),
    );
    _recurring[idx] = updatedRec;

    final tx = await addTransaction(
      type: current.type,
      amount: current.amount,
      categoryId: current.categoryId,
      date: payDate,
      note: current.note.isNotEmpty
          ? '${current.title} (${current.note})'
          : '${current.title} (Rutin)',
      walletId: current.walletId,
    );

    await _persist();
    await _syncRun((s, bookId) => _syncService.upsertRecurring(
        session: s, bookId: bookId, rec: updatedRec));
    return tx;
  }

  List<RecurringTemplate> unpaidRecurringForMonth(DateTime ref) =>
      _recurring.where((r) => !r.isPaidForMonth(ref)).toList();

  // ---------------------------------------------------------------------------
  // 5. Custom Categories (Kategori Kustom)
  // ---------------------------------------------------------------------------

  Future<CustomCategory> addCustomCategory({
    required String label,
    required TransactionType type,
    required String iconId,
    required String colorHex,
  }) async {
    final cat = CustomCategory(
      id: _nextId('cat'),
      label: label.trim(),
      type: type == TransactionType.income
          ? TransactionType.income
          : TransactionType.expense,
      iconId: iconId,
      colorHex: colorHex,
      createdAt: DateTime.now(),
      addedByUid: _currentAuthorUid,
      addedByName: _currentAuthorName,
      addedByRole: _familyRole,
    );
    _customCategories.add(cat);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) => _syncService.upsertCustomCategory(
        session: s, bookId: bookId, cat: cat));
    return cat;
  }

  Future<void> updateCustomCategory(CustomCategory updated) async {
    final idx = _customCategories.indexWhere((c) => c.id == updated.id);
    if (idx == -1) return;
    _customCategories[idx] = updated;
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) => _syncService.upsertCustomCategory(
        session: s, bookId: bookId, cat: updated));
  }

  Future<void> deleteCustomCategory(String id) async {
    _customCategories.removeWhere((c) => c.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) => _syncService.deleteCustomCategory(
        session: s, bookId: bookId, catId: id));
  }

  // ---------------------------------------------------------------------------
  // Transactions CRUD
  // ---------------------------------------------------------------------------

  Future<FinanceTransaction> addTransaction({
    required TransactionType type,
    required int amount,
    required String categoryId,
    required DateTime date,
    String note = '',
    String merchant = '',
    String? walletId,
    String toWalletId = '',
  }) async {
    final now = DateTime.now();
    final tx = FinanceTransaction(
      id: _nextId('tx'),
      type: type,
      amount: amount,
      categoryId:
          type == TransactionType.transfer ? 'transfer' : categoryId,
      date: date,
      note: note.trim(),
      merchant: merchant.trim(),
      walletId:
          (walletId != null && walletId.isNotEmpty) ? walletId : defaultWalletId,
      toWalletId: type == TransactionType.transfer ? toWalletId : '',
      addedByUid: _currentAuthorUid,
      addedByName: _currentAuthorName,
      addedByRole: _familyRole,
      createdAt: now,
    );
    _transactions.add(tx);
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertTransaction(session: s, bookId: bookId, tx: tx));
    return tx;
  }

  Future<void> updateTransaction(FinanceTransaction updated) async {
    final idx = _transactions.indexWhere((t) => t.id == updated.id);
    if (idx == -1) return;
    _transactions[idx] = updated;
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) => _syncService.upsertTransaction(
        session: s, bookId: bookId, tx: updated));
  }

  Future<void> deleteTransaction(String id) async {
    _transactions.removeWhere((t) => t.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.deleteTransaction(session: s, bookId: bookId, txId: id));
  }

  // ---------------------------------------------------------------------------
  // Debts & Receivables CRUD + Payments
  // ---------------------------------------------------------------------------

  Future<DebtRecord> addDebt({
    required String personName,
    required DebtType type,
    required int totalAmount,
    DateTime? dueDate,
    String note = '',
  }) async {
    final record = DebtRecord(
      id: _nextId('debt'),
      personName: personName.trim(),
      type: type,
      totalAmount: totalAmount,
      paidAmount: 0,
      createdAt: DateTime.now(),
      dueDate: dueDate,
      note: note.trim(),
      addedByUid: _currentAuthorUid,
      addedByName: _currentAuthorName,
      addedByRole: _familyRole,
    );
    _debts.add(record);
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertDebt(session: s, bookId: bookId, debt: record));
    return record;
  }

  Future<void> updateDebt(DebtRecord updated) async {
    final idx = _debts.indexWhere((d) => d.id == updated.id);
    if (idx == -1) return;
    _debts[idx] = updated;
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertDebt(session: s, bookId: bookId, debt: updated));
  }

  Future<void> recordDebtPayment({
    required String debtId,
    required int amount,
    DateTime? date,
    String note = '',
    bool alsoAddTransaction = true,
  }) async {
    final idx = _debts.indexWhere((d) => d.id == debtId);
    if (idx == -1 || amount <= 0) return;
    final current = _debts[idx];
    final effectiveAmount = amount.clamp(0, current.remainingAmount);
    if (effectiveAmount <= 0) return;

    final payDate = date ?? DateTime.now();
    final payment = DebtPayment(
      id: _nextId('dpay'),
      amount: effectiveAmount,
      date: payDate,
      note: note.trim(),
    );

    final updatedDebt = current.copyWith(
      paidAmount: current.paidAmount + effectiveAmount,
      payments: [payment, ...current.payments],
    );
    _debts[idx] = updatedDebt;

    FinanceTransaction? linkedTx;
    if (alsoAddTransaction) {
      final isOwe = current.type == DebtType.owe;
      final defaultNote = isOwe
          ? 'Bayar hutang ke ${current.personName}'
          : 'Terima piutang dari ${current.personName}';
      linkedTx = FinanceTransaction(
        id: _nextId('tx'),
        type: isOwe ? TransactionType.expense : TransactionType.income,
        amount: effectiveAmount,
        categoryId: isOwe ? 'bayar_hutang' : 'terima_piutang',
        date: payDate,
        note: note.trim().isNotEmpty
            ? '$defaultNote (${note.trim()})'
            : defaultNote,
        walletId: defaultWalletId,
        addedByUid: _currentAuthorUid,
        addedByName: _currentAuthorName,
        addedByRole: _familyRole,
        createdAt: DateTime.now(),
      );
      _transactions.add(linkedTx);
    }

    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) async {
      await _syncService.upsertDebt(
        session: s,
        bookId: bookId,
        debt: updatedDebt,
      );
      if (linkedTx != null) {
        await _syncService.upsertTransaction(
          session: s,
          bookId: bookId,
          tx: linkedTx,
        );
      }
    });
  }

  Future<void> deleteDebt(String id) async {
    _debts.removeWhere((d) => d.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.deleteDebt(session: s, bookId: bookId, debtId: id));
  }

  // ---------------------------------------------------------------------------
  // Savings Goals CRUD + Deposit / Withdraw
  // ---------------------------------------------------------------------------

  Future<SavingsGoal> addSavingsGoal({
    required String name,
    required int targetAmount,
    int initialSaved = 0,
    String iconId = 'umum',
    DateTime? targetDate,
    String note = '',
  }) async {
    final now = DateTime.now();
    final entries = initialSaved > 0
        ? [
            SavingsEntry(
              id: _nextId('sav'),
              amount: initialSaved,
              isDeposit: true,
              date: now,
              note: 'Saldo awal',
            ),
          ]
        : <SavingsEntry>[];

    final goal = SavingsGoal(
      id: _nextId('goal'),
      name: name.trim(),
      targetAmount: targetAmount,
      savedAmount: initialSaved,
      iconId: iconId,
      createdAt: now,
      targetDate: targetDate,
      note: note.trim(),
      entries: entries,
      addedByUid: _currentAuthorUid,
      addedByName: _currentAuthorName,
      addedByRole: _familyRole,
    );
    _savingsGoals.add(goal);
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) =>
        _syncService.upsertSavingsGoal(session: s, bookId: bookId, goal: goal));
    return goal;
  }

  Future<void> updateSavingsGoal(SavingsGoal updated) async {
    final idx = _savingsGoals.indexWhere((g) => g.id == updated.id);
    if (idx == -1) return;
    _savingsGoals[idx] = updated;
    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) => _syncService.upsertSavingsGoal(
        session: s, bookId: bookId, goal: updated));
  }

  Future<void> adjustSavings({
    required String goalId,
    required int amount,
    required bool isDeposit,
    DateTime? date,
    String note = '',
    bool alsoAddTransaction = true,
  }) async {
    final idx = _savingsGoals.indexWhere((g) => g.id == goalId);
    if (idx == -1 || amount <= 0) return;

    final current = _savingsGoals[idx];
    final effectiveAmount =
        isDeposit ? amount : amount.clamp(0, current.savedAmount);
    if (effectiveAmount <= 0) return;

    final entryDate = date ?? DateTime.now();
    final entry = SavingsEntry(
      id: _nextId('sav'),
      amount: effectiveAmount,
      isDeposit: isDeposit,
      date: entryDate,
      note: note.trim(),
    );

    final updatedGoal = current.copyWith(
      savedAmount: isDeposit
          ? current.savedAmount + effectiveAmount
          : current.savedAmount - effectiveAmount,
      entries: [entry, ...current.entries],
    );
    _savingsGoals[idx] = updatedGoal;

    FinanceTransaction? linkedTx;
    if (alsoAddTransaction) {
      final baseNote = isDeposit
          ? 'Setor tabungan: ${current.name}'
          : 'Tarik tabungan: ${current.name}';
      linkedTx = FinanceTransaction(
        id: _nextId('tx'),
        type: isDeposit ? TransactionType.expense : TransactionType.income,
        amount: effectiveAmount,
        categoryId: isDeposit ? 'tabungan_keluar' : 'tarik_tabungan',
        date: entryDate,
        note: note.trim().isNotEmpty ? '$baseNote (${note.trim()})' : baseNote,
        walletId: defaultWalletId,
        addedByUid: _currentAuthorUid,
        addedByName: _currentAuthorName,
        addedByRole: _familyRole,
        createdAt: DateTime.now(),
      );
      _transactions.add(linkedTx);
    }

    _sortAll();
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) async {
      await _syncService.upsertSavingsGoal(
        session: s,
        bookId: bookId,
        goal: updatedGoal,
      );
      if (linkedTx != null) {
        await _syncService.upsertTransaction(
          session: s,
          bookId: bookId,
          tx: linkedTx,
        );
      }
    });
  }

  Future<void> deleteSavingsGoal(String id) async {
    _savingsGoals.removeWhere((g) => g.id == id);
    notifyListeners();
    await _persist();
    await _syncRun((s, bookId) => _syncService.deleteSavingsGoal(
        session: s, bookId: bookId, goalId: id));
  }

  // ---------------------------------------------------------------------------
  // Summaries, Search & Analytics (incl. Suami–Istri Split)
  // ---------------------------------------------------------------------------

  int get totalBalance {
    int balance = wallets.fold(0, (sum, w) => sum + w.initialBalance);
    for (final tx in _transactions) {
      if (tx.type == TransactionType.income) {
        balance += tx.amount;
      } else if (tx.type == TransactionType.expense) {
        balance -= tx.amount;
      }
      // Transfers move funds between wallets and leave total net balance unchanged.
    }
    return balance;
  }

  int get totalRemainingOwe => _debts
      .where((d) => d.type == DebtType.owe && !d.isSettled)
      .fold(0, (sum, d) => sum + d.remainingAmount);

  int get totalRemainingOwedToMe => _debts
      .where((d) => d.type == DebtType.owedToMe && !d.isSettled)
      .fold(0, (sum, d) => sum + d.remainingAmount);

  int get totalSavings =>
      _savingsGoals.fold(0, (sum, g) => sum + g.savedAmount);

  List<FinanceTransaction> filteredTransactions({
    required PeriodFilter period,
    required DateTime anchorDate,
    TransactionType? typeFilter,
    String? roleFilter,
    String? walletIdFilter,
    String searchQuery = '',
  }) {
    final q = searchQuery.trim().toLowerCase();
    return _transactions.where((tx) {
      if (typeFilter != null && tx.type != typeFilter) return false;
      if (roleFilter != null &&
          roleFilter.isNotEmpty &&
          tx.addedByRole != roleFilter) {
        return false;
      }
      if (walletIdFilter != null && walletIdFilter.isNotEmpty) {
        final matchesWallet =
            tx.walletId == walletIdFilter || tx.toWalletId == walletIdFilter;
        if (!matchesWallet) return false;
      }
      if (q.isNotEmpty) {
        final catLabel = categoryForTransaction(tx).label.toLowerCase();
        final walletLabel = walletNameById(tx.walletId).toLowerCase();
        final hit = tx.note.toLowerCase().contains(q) ||
            tx.merchant.toLowerCase().contains(q) ||
            tx.addedByRole.toLowerCase().contains(q) ||
            tx.addedByName.toLowerCase().contains(q) ||
            catLabel.contains(q) ||
            walletLabel.contains(q);
        if (!hit) return false;
      }
      switch (period) {
        case PeriodFilter.daily:
          return IdFormatters.isSameDay(tx.date, anchorDate);
        case PeriodFilter.monthly:
          return IdFormatters.isSameMonth(tx.date, anchorDate);
        case PeriodFilter.all:
          return true;
      }
    }).toList();
  }

  int sumByType(List<FinanceTransaction> list, TransactionType type) {
    return list
        .where((tx) => tx.type == type)
        .fold(0, (sum, tx) => sum + tx.amount);
  }

  List<CategoryBreakdown> expenseBreakdown(List<FinanceTransaction> list) {
    final expenses = list.where((tx) => tx.type == TransactionType.expense);
    final totals = <String, int>{};
    final counts = <String, int>{};
    int grandTotal = 0;

    for (final tx in expenses) {
      totals[tx.categoryId] = (totals[tx.categoryId] ?? 0) + tx.amount;
      counts[tx.categoryId] = (counts[tx.categoryId] ?? 0) + 1;
      grandTotal += tx.amount;
    }

    if (grandTotal == 0) return const [];

    final result = totals.entries.map((entry) {
      final cat = categoryById(entry.key, TransactionType.expense);
      return CategoryBreakdown(
        category: cat,
        total: entry.value,
        percentage: (entry.value / grandTotal) * 100,
        count: counts[entry.key] ?? 0,
      );
    }).toList();

    result.sort((a, b) => b.total.compareTo(a.total));
    return result;
  }

  List<RoleSplitSummary> roleSplitSummary(List<FinanceTransaction> list) {
    final nonTransfer =
        list.where((tx) => tx.type != TransactionType.transfer).toList();
    if (nonTransfer.isEmpty) return const [];

    final incByRole = <String, int>{};
    final expByRole = <String, int>{};
    final countByRole = <String, int>{};
    int totalInc = 0;
    int totalExp = 0;

    for (final tx in nonTransfer) {
      final r = tx.addedByRole.isNotEmpty ? tx.addedByRole : FamilyRoles.pribadi;
      countByRole[r] = (countByRole[r] ?? 0) + 1;
      if (tx.type == TransactionType.income) {
        incByRole[r] = (incByRole[r] ?? 0) + tx.amount;
        totalInc += tx.amount;
      } else {
        expByRole[r] = (expByRole[r] ?? 0) + tx.amount;
        totalExp += tx.amount;
      }
    }

    final roles = countByRole.keys.toList()
      ..sort((a, b) {
        final order = {
          FamilyRoles.suami: 0,
          FamilyRoles.istri: 1,
          FamilyRoles.pribadi: 2,
        };
        return (order[a] ?? 9).compareTo(order[b] ?? 9);
      });

    return roles.map((role) {
      final inc = incByRole[role] ?? 0;
      final exp = expByRole[role] ?? 0;
      return RoleSplitSummary(
        role: role,
        income: inc,
        expense: exp,
        transactionCount: countByRole[role] ?? 0,
        expenseShare: totalExp > 0 ? (exp / totalExp) * 100 : 0,
        incomeShare: totalInc > 0 ? (inc / totalInc) * 100 : 0,
      );
    }).toList();
  }

  List<DailyCashflowPoint> last7DaysCashflow({DateTime? referenceDate}) {
    final ref = referenceDate ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final points = <DailyCashflowPoint>[];

    for (int offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      int income = 0;
      int expense = 0;
      for (final tx in _transactions) {
        if (IdFormatters.isSameDay(tx.date, day)) {
          if (tx.type == TransactionType.income) {
            income += tx.amount;
          } else if (tx.type == TransactionType.expense) {
            expense += tx.amount;
          }
        }
      }
      points
          .add(DailyCashflowPoint(date: day, income: income, expense: expense));
    }
    return points;
  }

  // ---------------------------------------------------------------------------
  // Optional Sample Data & Clear
  // ---------------------------------------------------------------------------

  Future<void> loadSampleData() async {
    final now = DateTime.now();
    _wallets
      ..clear()
      ..addAll([
        WalletAccount(
          id: 'wallet_cash',
          name: 'Tunai',
          kind: WalletKind.cash,
          initialBalance: 350000,
          colorHex: '#0F9D8A',
          iconId: 'cash',
          createdAt: now.subtract(const Duration(days: 30)),
        ),
        WalletAccount(
          id: 'wallet_bank',
          name: 'BCA Keluarga',
          kind: WalletKind.bank,
          initialBalance: 1200000,
          colorHex: '#2563EB',
          iconId: 'bank',
          createdAt: now.subtract(const Duration(days: 30)),
        ),
        WalletAccount(
          id: 'wallet_ewallet',
          name: 'GoPay / QRIS',
          kind: WalletKind.ewallet,
          initialBalance: 250000,
          colorHex: '#7C3AED',
          iconId: 'ewallet',
          createdAt: now.subtract(const Duration(days: 30)),
        ),
      ]);

    _customCategories
      ..clear()
      ..add(
        CustomCategory(
          id: 'cat_kopi',
          label: 'Ngopi & Jajan',
          type: TransactionType.expense,
          iconId: 'coffee',
          colorHex: '#EA580C',
          createdAt: now.subtract(const Duration(days: 10)),
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
      );

    _budgets
      ..clear()
      ..addAll([
        CategoryBudget(
          id: 'bdg_belanja',
          categoryId: 'belanja',
          monthlyLimit: 300000,
          createdAt: now.subtract(const Duration(days: 15)),
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        CategoryBudget(
          id: 'bdg_tagihan',
          categoryId: 'tagihan',
          monthlyLimit: 500000,
          createdAt: now.subtract(const Duration(days: 15)),
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
      ]);

    _recurring
      ..clear()
      ..addAll([
        RecurringTemplate(
          id: _nextId('rec'),
          title: 'Listrik PLN & WiFi Rumah',
          type: TransactionType.expense,
          amount: 450000,
          categoryId: 'tagihan',
          walletId: 'wallet_bank',
          dayOfMonth: 5,
          note: 'Tagihan bulanan rumah',
          createdAt: now.subtract(const Duration(days: 20)),
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        RecurringTemplate(
          id: _nextId('rec'),
          title: 'Uang Belanja Mingguan',
          type: TransactionType.expense,
          amount: 500000,
          categoryId: 'belanja',
          walletId: 'wallet_ewallet',
          dayOfMonth: 1,
          note: 'Kebutuhan dapur',
          createdAt: now.subtract(const Duration(days: 20)),
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
      ]);

    _transactions
      ..clear()
      ..addAll([
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.income,
          amount: 5500000,
          categoryId: 'gaji',
          date: now.subtract(const Duration(days: 3)),
          note: 'Gaji bulanan',
          walletId: 'wallet_bank',
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.transfer,
          amount: 500000,
          categoryId: 'transfer',
          date: now.subtract(const Duration(days: 2)),
          note: 'BCA Keluarga → GoPay / QRIS (Top up harian)',
          walletId: 'wallet_bank',
          toWalletId: 'wallet_ewallet',
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.expense,
          amount: 48000,
          categoryId: 'belanja',
          date: now,
          note: 'INDOMARET SUDIRMAN (Baca Nota)',
          merchant: 'INDOMARET SUDIRMAN',
          walletId: 'wallet_ewallet',
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.expense,
          amount: 30000,
          categoryId: 'transport',
          date: now,
          note: 'Bensin motor',
          walletId: 'wallet_cash',
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.expense,
          amount: 215000,
          categoryId: 'belanja',
          date: now.subtract(const Duration(days: 1)),
          note: 'Belanja dapur & sayur',
          walletId: 'wallet_cash',
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.expense,
          amount: 150000,
          categoryId: 'tagihan',
          date: now.subtract(const Duration(days: 2)),
          note: 'Paket data & listrik',
          walletId: 'wallet_bank',
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        FinanceTransaction(
          id: _nextId('tx'),
          type: TransactionType.income,
          amount: 650000,
          categoryId: 'usaha',
          date: now.subtract(const Duration(days: 1)),
          note: 'Pesanan kue & freelance',
          walletId: 'wallet_bank',
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
      ]);

    _debts
      ..clear()
      ..addAll([
        DebtRecord(
          id: _nextId('debt'),
          personName: 'Raka',
          type: DebtType.owe,
          totalAmount: 500000,
          paidAmount: 200000,
          createdAt: now.subtract(const Duration(days: 5)),
          dueDate: now.add(const Duration(days: 10)),
          note: 'Patungan tiket perjalanan',
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
          payments: [
            DebtPayment(
              id: _nextId('dpay'),
              amount: 200000,
              date: now.subtract(const Duration(days: 2)),
              note: 'Cicilan pertama',
            ),
          ],
        ),
        DebtRecord(
          id: _nextId('debt'),
          personName: 'Dina',
          type: DebtType.owedToMe,
          totalAmount: 300000,
          paidAmount: 0,
          createdAt: now.subtract(const Duration(days: 2)),
          dueDate: now.add(const Duration(days: 7)),
          note: 'Talangan makan bareng',
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
      ]);

    _savingsGoals
      ..clear()
      ..addAll([
        SavingsGoal(
          id: _nextId('goal'),
          name: 'Dana Darurat Keluarga',
          targetAmount: 10000000,
          savedAmount: 3500000,
          iconId: 'darurat',
          createdAt: now.subtract(const Duration(days: 14)),
          targetDate: now.add(const Duration(days: 180)),
          note: 'Target 3x pengeluaran bulanan',
          addedByName: 'Suami',
          addedByRole: FamilyRoles.suami,
        ),
        SavingsGoal(
          id: _nextId('goal'),
          name: 'Liburan Keluarga',
          targetAmount: 8000000,
          savedAmount: 2250000,
          iconId: 'liburan',
          createdAt: now.subtract(const Duration(days: 7)),
          targetDate: now.add(const Duration(days: 120)),
          note: 'Nabung rutin tiap gajian',
          addedByName: 'Istri',
          addedByRole: FamilyRoles.istri,
        ),
      ]);

    _sortAll();
    notifyListeners();
    await _persist();
  }

  // ---------------------------------------------------------------------------
  // 7. Smart Bank & E-Wallet Notification Auto-Reader
  // ---------------------------------------------------------------------------

  String _matchWalletId(
    String sourceId,
    String sourceName,
    WalletKind fallbackKind,
  ) {
    final all = wallets;
    final srcLo = sourceId.toLowerCase();
    final nameLo = sourceName.toLowerCase();
    for (final w in all) {
      final wLo = w.name.toLowerCase();
      if (srcLo.isNotEmpty && srcLo != 'generic' && wLo.contains(srcLo)) {
        return w.id;
      }
      if (nameLo.isNotEmpty && wLo.contains(nameLo.split(' ').first)) {
        return w.id;
      }
    }
    for (final w in all) {
      if (w.kind == fallbackKind) return w.id;
    }
    return defaultWalletId;
  }

  /// Parses raw notification text from Android NotificationListenerService,
  /// iOS Shortcuts deep link, or manual paste. Returns null if ignored (OTP,
  /// promo, no valid amount, or duplicate within 2-minute window).
  Future<CapturedBankNotif?> ingestRawBankNotif({
    required String text,
    String title = '',
    String packageName = '',
    DateTime? timestamp,
    bool ignoreDuplicate = false,
  }) async {
    final parsed = BankNotifParser.parse(
      text: text,
      title: title,
      packageName: packageName,
      timestamp: timestamp,
    );
    if (parsed == null) return null;

    if (!ignoreDuplicate &&
        _seenNotifFingerprints.contains(parsed.fingerprint)) {
      return null;
    }
    _seenNotifFingerprints.add(parsed.fingerprint);
    if (_seenNotifFingerprints.length > 150) {
      _seenNotifFingerprints.removeRange(
        0,
        _seenNotifFingerprints.length - 150,
      );
    }

    final walletId = _matchWalletId(
      parsed.sourceId,
      parsed.sourceName,
      parsed.suggestedWalletKind,
    );

    final captured = CapturedBankNotif(
      id: _nextId('bnotif'),
      type: parsed.type,
      amount: parsed.amount,
      sourceName: parsed.sourceName,
      walletId: walletId,
      categoryId: parsed.suggestedCategoryId,
      merchant: parsed.merchant,
      note: parsed.note,
      rawText: parsed.rawText,
      timestamp: parsed.timestamp,
      fingerprint: parsed.fingerprint,
    );

    if (_autoSaveBankNotifs) {
      await addTransaction(
        type: captured.type,
        amount: captured.amount,
        categoryId: captured.categoryId,
        date: captured.timestamp,
        note: captured.note,
        merchant: captured.merchant,
        walletId: captured.walletId,
      );
      await _persistNotifPrefs();
      return captured;
    }

    _pendingBankNotifs.insert(0, captured);
    if (_pendingBankNotifs.length > 50) {
      _pendingBankNotifs.removeRange(50, _pendingBankNotifs.length);
    }
    notifyListeners();
    await _persistNotifPrefs();
    return captured;
  }

  Future<FinanceTransaction?> approveBankNotif(String notifId) async {
    final idx = _pendingBankNotifs.indexWhere((n) => n.id == notifId);
    if (idx == -1) return null;
    final item = _pendingBankNotifs.removeAt(idx);
    notifyListeners();
    await _persistNotifPrefs();
    return addTransaction(
      type: item.type,
      amount: item.amount,
      categoryId: item.categoryId,
      date: item.timestamp,
      note: item.note,
      merchant: item.merchant,
      walletId: item.walletId,
    );
  }

  Future<int> approveAllBankNotifs() async {
    final snapshot = List<CapturedBankNotif>.from(_pendingBankNotifs);
    if (snapshot.isEmpty) return 0;
    _pendingBankNotifs.clear();
    notifyListeners();
    await _persistNotifPrefs();
    for (final item in snapshot) {
      await addTransaction(
        type: item.type,
        amount: item.amount,
        categoryId: item.categoryId,
        date: item.timestamp,
        note: item.note,
        merchant: item.merchant,
        walletId: item.walletId,
      );
    }
    return snapshot.length;
  }

  Future<void> dismissBankNotif(String notifId) async {
    _pendingBankNotifs.removeWhere((n) => n.id == notifId);
    notifyListeners();
    await _persistNotifPrefs();
  }

  Future<void> setAutoSaveBankNotifs(bool value) async {
    if (_autoSaveBankNotifs == value) return;
    _autoSaveBankNotifs = value;
    notifyListeners();
    await _persistNotifPrefs();
  }

  Future<void> toggleEnabledBank(String bankId) async {
    if (_enabledBankIds.contains(bankId)) {
      _enabledBankIds.remove(bankId);
    } else {
      _enabledBankIds.add(bankId);
    }
    notifyListeners();
    await _persistNotifPrefs();
    await IosNativeBridge.setAllowedBankPackages(
      BankNotifParser.packagesForBankIds(_enabledBankIds),
    );
  }

  /// Drains notifications buffered by Android NotificationListenerService or
  /// iOS Shortcuts deep links (`catatuang://notif?text=...`).
  Future<int> syncNativeBankNotifs() async {
    final raws = await IosNativeBridge.drainCapturedBankNotifs();
    if (raws.isEmpty) return 0;
    var count = 0;
    for (final raw in raws) {
      final res = await ingestRawBankNotif(
        text: raw.text,
        title: raw.title,
        packageName: raw.packageName,
        timestamp: raw.timestamp,
      );
      if (res != null) count += 1;
    }
    return count;
  }

  Future<void> clearAllData() async {
    _transactions.clear();
    _debts.clear();
    _savingsGoals.clear();
    _budgets.clear();
    _recurring.clear();
    _customCategories.clear();
    _pendingBankNotifs.clear();
    _wallets
      ..clear()
      ..addAll(WalletAccount.defaults());
    notifyListeners();
    await _persist();
    await _persistNotifPrefs();
  }
}
