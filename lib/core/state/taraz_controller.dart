import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../calendar/jalali_date.dart';
import '../domain/accounting_engine.dart';
import '../domain/models.dart';
import '../native/android_bridge.dart';
import '../security/app_lock_service.dart';
import '../security/backup_crypto.dart';
import '../sms/auto_book_engine.dart';
import '../sms/bank_sms_parser.dart';
import '../storage/storage_driver.dart';
import '../sync/supabase_sync_service.dart';
import '../utils/persian_format.dart';

class BankMismatchItem {
  final Account account;
  final int bankBalance;
  final int appBalanceAsOfDate;
  final int diff; // bank - app
  final JalaliDate bankDate;
  final String bankTime;

  const BankMismatchItem({
    required this.account,
    required this.bankBalance,
    required this.appBalanceAsOfDate,
    required this.diff,
    required this.bankDate,
    required this.bankTime,
  });
}

class TarazController extends ChangeNotifier {
  final TarazStorageDriver _storage;
  final AndroidNativeBridge nativeBridge;
  final AppLockService lockService;
  final SupabaseCloudSyncService cloudSync;

  TarazState _state = TarazState.initial();
  bool _initialized = false;
  bool _isLocked = false;
  int _selectedYear = JalaliDate.today().year;
  int _selectedMonth = JalaliDate.today().month;
  int _tabIndex = 0;

  AndroidFlavorInfo flavorInfo = const AndroidFlavorInfo(
    flavor: 'web',
    directSmsSupported: false,
    sdkInt: 0,
  );
  AndroidSmsPermissionState smsPermission = const AndroidSmsPermissionState(
    supported: false,
    granted: false,
    shouldShowRationale: false,
  );
  bool notificationAccessEnabled = false;
  String? pendingSharedText;

  TarazState? _undoSnapshot;
  String? _undoLabel;
  Timer? _undoTimer;
  int _pausedAtMs = 0;
  int _idCounter = 0;
  final Random _rng = Random.secure();

  TarazController({
    TarazStorageDriver? storage,
    AndroidNativeBridge? nativeBridge,
    AppLockService? lockService,
    SupabaseCloudSyncService? cloudSync,
  })  : _storage = storage ?? createPlatformStorageDriver(),
        nativeBridge = nativeBridge ?? AndroidNativeBridge(),
        lockService = lockService ?? AppLockService(),
        cloudSync = cloudSync ?? SupabaseCloudSyncService();

  TarazState get state => _state;
  bool get initialized => _initialized;
  bool get isLocked => _isLocked;
  int get selectedYear => _selectedYear;
  int get selectedMonth => _selectedMonth;
  int get tabIndex => _tabIndex;
  bool get canUndo => _undoSnapshot != null;
  String? get undoLabel => _undoLabel;

  ThemeMode get themeMode => switch (_state.settings.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  String generateId() {
    _idCounter = (_idCounter + 1) % 46656;
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final seq = _idCounter.toRadixString(36).padLeft(3, '0');
    final r = _rng.nextInt(1 << 30).toRadixString(36);
    return '$ts$seq$r';
  }

  Future<void> initialize() async {
    if (_initialized) return;
    await _storage.init();
    final loaded = await _storage.loadState();
    _state = loaded ?? TarazState.initial();
    if (_state.categories.isEmpty) {
      _state = _state.copyWith(categories: DefaultCatalog.categories);
    }
    _isLocked = _state.settings.pinEnabled && (_state.settings.pinHash?.isNotEmpty ?? false);

    final today = JalaliDate.today();
    _selectedYear = today.year;
    _selectedMonth = today.month;

    nativeBridge.setCallbacks(
      onNewBackgroundSms: () => syncNativeSmsQueue(),
      onSharedText: (txt) {
        pendingSharedText = txt;
        notifyListeners();
      },
    );

    await refreshNativeCapabilities();
    if (!_isLocked) {
      await syncNativeSmsQueue();
      pendingSharedText = await nativeBridge.consumeSharedText();
    }
    await nativeBridge.setSecureScreen(_state.settings.screenPrivacySecure);

    _initialized = true;
    notifyListeners();
  }

  Future<void> refreshNativeCapabilities() async {
    flavorInfo = await nativeBridge.getFlavorInfo();
    smsPermission = await nativeBridge.getSmsPermissionState();
    notificationAccessEnabled = await nativeBridge.isNotificationAccessEnabled();
    notifyListeners();
  }

  void setTabIndex(int idx) {
    _tabIndex = idx.clamp(0, 3);
    notifyListeners();
  }

  void setSelectedPeriod(int year, int month) {
    _selectedYear = year;
    _selectedMonth = month;
    notifyListeners();
  }

  void goToCurrentMonth() {
    final t = JalaliDate.today();
    _selectedYear = t.year;
    _selectedMonth = t.month;
    notifyListeners();
  }

  Future<void> _persist(TarazState next, {String? undoTitle}) async {
    if (undoTitle != null) {
      _undoSnapshot = _state;
      _undoLabel = undoTitle;
      _undoTimer?.cancel();
      _undoTimer = Timer(const Duration(seconds: 6), () {
        _undoSnapshot = null;
        _undoLabel = null;
        notifyListeners();
      });
    }
    _state = next;
    await _storage.saveState(next);
    notifyListeners();
  }

  Future<void> undoLastChange() async {
    final snap = _undoSnapshot;
    if (snap == null) return;
    _undoSnapshot = null;
    _undoLabel = null;
    _undoTimer?.cancel();
    _state = snap;
    await _storage.saveState(snap);
    notifyListeners();
  }

  // ---- Lifecycle & Lock ----
  void onAppPaused() {
    if (!_state.settings.pinEnabled || (_state.settings.pinHash?.isEmpty ?? true)) return;
    _pausedAtMs = DateTime.now().millisecondsSinceEpoch;
    if (_state.settings.autoLockMinutes == 0 && !_isLocked) {
      _isLocked = true;
      notifyListeners();
    }
  }

  Future<void> onAppResumed() async {
    await refreshNativeCapabilities();
    if (_state.settings.pinEnabled && (_state.settings.pinHash?.isNotEmpty ?? false)) {
      final minLimit = _state.settings.autoLockMinutes;
      if (minLimit >= 0 && _pausedAtMs > 0 && !_isLocked) {
        final elapsed = DateTime.now().millisecondsSinceEpoch - _pausedAtMs;
        if (elapsed >= minLimit * 60000) {
          _isLocked = true;
          notifyListeners();
          return;
        }
      }
    }
    _pausedAtMs = 0;
    if (!_isLocked) {
      await syncNativeSmsQueue();
      final shared = await nativeBridge.consumeSharedText();
      if (shared != null && shared.isNotEmpty) {
        pendingSharedText = shared;
        notifyListeners();
      }
    }
  }

  void clearPendingSharedText() {
    pendingSharedText = null;
    notifyListeners();
  }

  Future<bool> unlockWithPin(String pin) async {
    final hash = _state.settings.pinHash;
    final salt = _state.settings.pinSalt;
    if (hash == null || salt == null) return false;
    final ok = await lockService.verifyPin(PersianFormat.toEnDigits(pin.trim()), hash, salt);
    if (ok) {
      _isLocked = false;
      _pausedAtMs = 0;
      await syncNativeSmsQueue();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> unlockWithBiometric() async {
    final ok = await lockService.authenticateWithBiometric();
    if (ok) {
      _isLocked = false;
      _pausedAtMs = 0;
      await syncNativeSmsQueue();
      notifyListeners();
    }
    return ok;
  }

  Future<void> enablePin(String pin, {bool enableBiometric = false}) async {
    final res = await lockService.createPinHash(PersianFormat.toEnDigits(pin.trim()));
    final bioAvailable = enableBiometric && await lockService.isBiometricAvailable();
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(
          pinEnabled: true,
          pinHash: res.hashHex,
          pinSalt: res.saltB64,
          biometricEnabled: bioAvailable,
        ),
      ),
    );
  }

  Future<void> disablePin() async {
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(clearPin: true),
      ),
    );
  }

  Future<void> updateSecuritySettings({
    int? autoLockMinutes,
    bool? biometricEnabled,
    bool? screenPrivacySecure,
  }) async {
    final nextSec = screenPrivacySecure ?? _state.settings.screenPrivacySecure;
    if (screenPrivacySecure != null) {
      await nativeBridge.setSecureScreen(nextSec);
    }
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(
          autoLockMinutes: autoLockMinutes,
          biometricEnabled: biometricEnabled,
          screenPrivacySecure: nextSec,
        ),
      ),
    );
  }

  // ---- Onboarding & Theme ----
  Future<void> completeOnboarding({
    required String institution,
    required String accountName,
    required int initialBalance,
    String cardLast4 = '',
    bool addCashWallet = true,
  }) async {
    final today = JalaliDate.today();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final accounts = List<Account>.from(_state.accounts);
    final txs = List<TransactionRecord>.from(_state.transactions);

    final mainId = generateId();
    final preset = DefaultCatalog.iranianInstitutions
        .where((p) => p.name == institution)
        .firstOrNull;
    String? openTxId;
    if (initialBalance != 0) {
      openTxId = generateId();
      txs.add(TransactionRecord(
        id: openTxId,
        direction: initialBalance >= 0 ? CategoryType.income : CategoryType.expense,
        nature: TransactionNature.opening,
        categoryId: 'sys_opening',
        amount: initialBalance.abs(),
        description: 'موجودی اولیه',
        date: today,
        accountId: mainId,
        source: 'system',
        createdAtMs: nowMs,
      ));
    }
    accounts.add(Account(
      id: mainId,
      institution: institution,
      name: accountName.trim(),
      kind: preset?.defaultKind ?? AccountKind.bank,
      cardLast4: cardLast4.trim(),
      colorHex: preset?.colorHex ?? '#1456A8',
      openingDate: today,
      openingTxId: openTxId,
    ));

    if (addCashWallet && !accounts.any((a) => a.kind == AccountKind.cash)) {
      accounts.add(Account(
        id: generateId(),
        institution: 'کیف پول نقدی',
        kind: AccountKind.cash,
        colorHex: '#146C38',
        openingDate: today,
      ));
    }

    await _persist(
      _state.copyWith(
        accounts: accounts,
        transactions: txs,
        settings: _state.settings.copyWith(
          onboardingDone: true,
          defaultAccountId: mainId,
        ),
      ),
    );
  }

  Future<void> setThemeMode(String mode) async {
    await _persist(
      _state.copyWith(settings: _state.settings.copyWith(themeMode: mode)),
    );
  }

  Future<void> toggleHideBalances() async {
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(hideBalances: !_state.settings.hideBalances),
      ),
    );
  }

  // ---- Accounts ----
  Future<void> upsertAccount({
    String? id,
    required String institution,
    required String name,
    required AccountKind kind,
    required String colorHex,
    required int openingBalance,
    required JalaliDate openingDate,
    String cardLast4 = '',
    String accountNumberKey = '',
  }) async {
    final accounts = List<Account>.from(_state.accounts);
    final txs = List<TransactionRecord>.from(_state.transactions);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cleanDigits = accountNumberKey.replaceAll(RegExp(r'\D'), '');
    final learned = Map<String, String>.from(_state.learnedSmsKeys);

    if (id == null) {
      final accId = generateId();
      String? openTxId;
      if (openingBalance != 0) {
        openTxId = generateId();
        txs.add(TransactionRecord(
          id: openTxId,
          direction: openingBalance >= 0 ? CategoryType.income : CategoryType.expense,
          nature: TransactionNature.opening,
          categoryId: 'sys_opening',
          amount: openingBalance.abs(),
          description: 'موجودی اولیه',
          date: openingDate,
          accountId: accId,
          source: 'system',
          createdAtMs: nowMs,
        ));
      }
      accounts.add(Account(
        id: accId,
        institution: institution,
        name: name.trim(),
        kind: kind,
        cardLast4: cardLast4.trim(),
        accountNumberKey: cleanDigits,
        colorHex: colorHex,
        openingDate: openingDate,
        openingTxId: openTxId,
      ));
      if (cleanDigits.length >= 8) learned['a:$cleanDigits'] = accId;
    } else {
      final idx = accounts.indexWhere((a) => a.id == id);
      if (idx < 0) return;
      final existing = accounts[idx];
      var openTxId = existing.openingTxId;
      if (openingBalance == 0) {
        if (openTxId != null) {
          txs.removeWhere((t) => t.id == openTxId);
          openTxId = null;
        }
      } else if (openTxId != null) {
        final tidx = txs.indexWhere((t) => t.id == openTxId);
        if (tidx >= 0) {
          txs[tidx] = txs[tidx].copyWith(
            direction: openingBalance >= 0 ? CategoryType.income : CategoryType.expense,
            amount: openingBalance.abs(),
            date: openingDate,
          );
        } else {
          openTxId = generateId();
          txs.add(TransactionRecord(
            id: openTxId,
            direction: openingBalance >= 0 ? CategoryType.income : CategoryType.expense,
            nature: TransactionNature.opening,
            categoryId: 'sys_opening',
            amount: openingBalance.abs(),
            description: 'موجودی اولیه',
            date: openingDate,
            accountId: id,
            source: 'system',
            createdAtMs: nowMs,
          ));
        }
      } else {
        openTxId = generateId();
        txs.add(TransactionRecord(
          id: openTxId,
          direction: openingBalance >= 0 ? CategoryType.income : CategoryType.expense,
          nature: TransactionNature.opening,
          categoryId: 'sys_opening',
          amount: openingBalance.abs(),
          description: 'موجودی اولیه',
          date: openingDate,
          accountId: id,
          source: 'system',
          createdAtMs: nowMs,
        ));
      }
      accounts[idx] = existing.copyWith(
        institution: institution,
        name: name.trim(),
        kind: kind,
        cardLast4: cardLast4.trim(),
        accountNumberKey: cleanDigits,
        colorHex: colorHex,
        openingDate: openingDate,
        openingTxId: openTxId,
        clearOpeningTxId: openTxId == null,
      );
      if (cleanDigits.length >= 8) learned['a:$cleanDigits'] = id;
    }

    await _persist(_state.copyWith(accounts: accounts, transactions: txs, learnedSmsKeys: learned));
  }

  Future<void> setAccountArchived(String accountId, bool archived) async {
    final accounts = _state.accounts
        .map((a) => a.id == accountId ? a.copyWith(archived: archived) : a)
        .toList();
    await _persist(_state.copyWith(accounts: accounts));
  }

  Future<bool> deleteEmptyAccount(String accountId) async {
    final hasTx = _state.transactions.any((t) => t.accountId == accountId);
    if (hasTx) return false;
    final accounts = _state.accounts.where((a) => a.id != accountId).toList();
    await _persist(_state.copyWith(accounts: accounts));
    return true;
  }

  Future<void> mergeAccounts(String sourceId, String targetId) async {
    final mergedTxs = AccountingEngine.mergeAccountTransactions(
      sourceAccountId: sourceId,
      targetAccountId: targetId,
      txs: _state.transactions,
    );
    final accounts = _state.accounts.where((a) => a.id != sourceId).toList();
    final learned = Map<String, String>.from(_state.learnedSmsKeys);
    learned.updateAll((_, v) => v == sourceId ? targetId : v);
    await _persist(
      _state.copyWith(accounts: accounts, transactions: mergedTxs, learnedSmsKeys: learned),
      undoTitle: 'حساب‌ها ادغام شدند',
    );
  }

  Future<void> applyBalanceCorrection(
    String accountId,
    int targetBalance, {
    String description = 'هم‌ترازی موجودی حساب',
    JalaliDate? date,
  }) async {
    final current = AccountingEngine.accountBalance(accountId, _state.transactions);
    final diff = targetBalance - current;
    final accounts = _state.accounts
        .map((a) => a.id == accountId ? a.copyWith(bankMismatchDismissed: true) : a)
        .toList();
    if (diff == 0) {
      await _persist(_state.copyWith(accounts: accounts));
      return;
    }
    final txs = List<TransactionRecord>.from(_state.transactions)
      ..add(TransactionRecord(
        id: generateId(),
        direction: diff > 0 ? CategoryType.income : CategoryType.expense,
        nature: TransactionNature.revaluation,
        categoryId: 'sys_revaluation',
        amount: diff.abs(),
        description: description,
        date: date ?? JalaliDate.today(),
        accountId: accountId,
        isBalanceCorrection: true,
        source: 'manual',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
    await _persist(
      _state.copyWith(accounts: accounts, transactions: txs),
      undoTitle: 'موجودی هم‌تراز شد',
    );
  }

  List<BankMismatchItem> get bankMismatches {
    final items = <BankMismatchItem>[];
    for (final a in _state.accounts) {
      if (a.archived || a.bankMismatchDismissed) continue;
      final bankBal = a.lastBankBalance;
      final bankDate = a.lastBankBalanceDate;
      if (bankBal == null || bankDate == null) continue;
      final hasLaterCorrection = _state.transactions.any(
        (t) =>
            t.accountId == a.id &&
            t.isBalanceCorrection &&
            t.date.ordinalDay >= bankDate.ordinalDay,
      );
      if (hasLaterCorrection) continue;
      final appBal = AccountingEngine.accountBalanceAsOf(a.id, bankDate, _state.transactions);
      final diff = bankBal - appBal;
      if (diff.abs() >= 1000) {
        items.add(BankMismatchItem(
          account: a,
          bankBalance: bankBal,
          appBalanceAsOfDate: appBal,
          diff: diff,
          bankDate: bankDate,
          bankTime: a.lastBankBalanceTime ?? '',
        ));
      }
    }
    return items;
  }

  Future<void> dismissBankMismatch(String accountId) async {
    final accounts = _state.accounts
        .map((a) => a.id == accountId ? a.copyWith(bankMismatchDismissed: true) : a)
        .toList();
    await _persist(_state.copyWith(accounts: accounts));
  }

  // ---- Transactions & Transfers ----
  Future<void> addOrUpdateTransaction({
    String? id,
    required CategoryType direction,
    required String categoryId,
    required int amount,
    required String description,
    required JalaliDate date,
    String? accountId,
    ExpenseUse expenseUse = ExpenseUse.current,
    String? recurringId,
  }) async {
    final txs = List<TransactionRecord>.from(_state.transactions);
    if (id == null) {
      txs.add(TransactionRecord(
        id: generateId(),
        direction: direction,
        nature: TransactionNature.operating,
        categoryId: categoryId,
        amount: amount,
        description: description.trim(),
        date: date,
        accountId: (accountId?.isEmpty ?? true) ? null : accountId,
        expenseUse: expenseUse,
        recurringId: recurringId,
        source: 'manual',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
    } else {
      final idx = txs.indexWhere((t) => t.id == id);
      if (idx >= 0) {
        txs[idx] = txs[idx].copyWith(
          direction: direction,
          categoryId: categoryId,
          amount: amount,
          description: description.trim(),
          date: date,
          accountId: (accountId?.isEmpty ?? true) ? null : accountId,
          clearAccountId: accountId == null || accountId.isEmpty,
          expenseUse: expenseUse,
        );
      }
    }

    await _persist(
      _state.copyWith(
        transactions: txs,
        settings: accountId != null && accountId.isNotEmpty
            ? _state.settings.copyWith(defaultAccountId: accountId)
            : _state.settings,
      ),
      undoTitle: id == null ? 'تراکنش ثبت شد' : 'تراکنش ویرایش شد',
    );
  }

  Future<void> saveTransfer({
    String? existingTransferId,
    required String fromAccountId,
    required String toAccountId,
    required int amount,
    required JalaliDate date,
    String note = '',
    int feeAmount = 0,
  }) async {
    final fromAcc = _state.accounts.firstWhere((a) => a.id == fromAccountId);
    final toAcc = _state.accounts.firstWhere((a) => a.id == toAccountId);
    final txs = List<TransactionRecord>.from(_state.transactions);
    if (existingTransferId != null) {
      txs.removeWhere(
        (t) => t.transferId == existingTransferId || t.transferFeeFor == existingTransferId,
      );
    }
    final tid = existingTransferId ?? generateId();
    final newRows = AccountingEngine.createTransferTransactions(
      transferId: tid,
      outTxId: generateId(),
      inTxId: generateId(),
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      fromLabel: fromAcc.displayName,
      toLabel: toAcc.displayName,
      amount: amount,
      date: date,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      note: note,
      feeAmount: feeAmount,
      feeTxId: feeAmount > 0 ? generateId() : null,
    );
    txs.addAll(newRows);
    await _persist(
      _state.copyWith(transactions: txs),
      undoTitle: existingTransferId == null ? 'انتقال ثبت شد' : 'انتقال ویرایش شد',
    );
  }

  Future<void> deleteTransaction(TransactionRecord tx) async {
    final txs = List<TransactionRecord>.from(_state.transactions);
    if (tx.transferId != null) {
      txs.removeWhere((t) => t.transferId == tx.transferId || t.transferFeeFor == tx.transferId);
    } else if (tx.transferFeeFor != null) {
      txs.removeWhere((t) => t.id == tx.id);
    } else {
      txs.removeWhere((t) => t.id == tx.id);
    }
    await _persist(_state.copyWith(transactions: txs), undoTitle: 'تراکنش حذف شد');
  }

  // ---- Budgets ----
  Map<String, int> budgetsForPeriod(int year, int month) {
    final key = '${year}_${month - 1}';
    return _state.budgetMonths[key] ?? const <String, int>{};
  }

  Future<void> saveMonthlyBudget(int year, int month, Map<String, int> plan) async {
    final key = '${year}_${month - 1}';
    final map = Map<String, Map<String, int>>.from(_state.budgetMonths);
    final cleaned = <String, int>{};
    for (final entry in plan.entries) {
      if (entry.value > 0) cleaned[entry.key] = entry.value;
    }
    map[key] = cleaned;
    await _persist(_state.copyWith(budgetMonths: map));
  }

  // ---- Loans ----
  Future<void> saveNewLoan({
    required String title,
    required String lender,
    required LoanTrackingMode mode,
    required int installmentAmount,
    required int count,
    required JalaliDate firstDueDate,
    int principalTotal = 0,
    int defaultInterest = 0,
    int paidBeforeCount = 0,
    String? disbursementAccountId,
    int receivedAmount = 0,
  }) async {
    final loanId = generateId();
    final schedule = List<LoanScheduleItem>.generate(count, (i) {
      final due = firstDueDate.addMonths(i);
      return LoanScheduleItem(
        id: generateId(),
        number: paidBeforeCount + i + 1,
        dueDate: due,
        amount: installmentAmount,
        interest: mode == LoanTrackingMode.amortized ? defaultInterest : 0,
      );
    });

    final txs = List<TransactionRecord>.from(_state.transactions);
    String? disbTxId;
    if (disbursementAccountId != null && disbursementAccountId.isNotEmpty && receivedAmount > 0) {
      disbTxId = generateId();
      txs.add(TransactionRecord(
        id: disbTxId,
        direction: CategoryType.income,
        nature: TransactionNature.loanDisbursement,
        categoryId: 'sys_loan_disbursement',
        amount: receivedAmount,
        description: 'دریافت وام $title',
        date: JalaliDate.today(),
        accountId: disbursementAccountId,
        loanId: loanId,
        source: 'manual',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }

    final loan = LoanRecord(
      id: loanId,
      title: title.trim(),
      lender: lender.trim(),
      mode: mode,
      principalTotal: principalTotal,
      remainingPrincipal: principalTotal,
      installmentAmount: installmentAmount,
      defaultInterest: defaultInterest,
      dueDay: firstDueDate.day,
      paidBeforeCount: paidBeforeCount,
      schedule: schedule,
      disbursementTxId: disbTxId,
      active: true,
    );

    final loans = List<LoanRecord>.from(_state.loans)..add(loan);
    await _persist(_state.copyWith(loans: loans, transactions: txs));
  }

  Future<void> payLoanInstallment({
    required LoanRecord loan,
    required int amount,
    required int interest,
    required JalaliDate payDate,
    required String accountId,
    String? dueId,
    bool coverMultiple = false,
    String? linkExistingTxId,
  }) async {
    final res = AccountingEngine.postLoanPayment(
      loan: loan,
      existingTxs: _state.transactions,
      amount: amount,
      interest: interest,
      payDate: payDate,
      accountId: accountId,
      installmentId: generateId(),
      primaryTxId: generateId(),
      secondaryTxId: generateId(),
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      dueId: dueId,
      coverMultiple: coverMultiple,
      linkExistingTxId: linkExistingTxId,
    );

    final txs = _state.transactions.where((t) => !res.removeTxIds.contains(t.id)).toList()
      ..addAll(res.newRows);
    final loans = _state.loans.map((l) => l.id == loan.id ? res.updatedLoan : l).toList();
    await _persist(_state.copyWith(loans: loans, transactions: txs), undoTitle: 'پرداخت قسط ثبت شد');
  }

  Future<void> deleteLoan(String loanId) async {
    final loans = _state.loans.where((l) => l.id != loanId).toList();
    final txs = _state.transactions.where((t) => t.loanId != loanId).toList();
    await _persist(_state.copyWith(loans: loans, transactions: txs), undoTitle: 'وام حذف شد');
  }

  // ---- Recurring ----
  Future<void> saveRecurringRule(RecurringRule rule) async {
    final list = List<RecurringRule>.from(_state.recurring);
    final idx = list.indexWhere((r) => r.id == rule.id);
    if (idx >= 0) {
      list[idx] = rule;
    } else {
      list.add(rule);
    }
    await _persist(_state.copyWith(recurring: list));
  }

  Future<void> deleteRecurringRule(String id) async {
    await _persist(_state.copyWith(
      recurring: _state.recurring.where((r) => r.id != id).toList(),
    ));
  }

  bool isRecurringSatisfied(RecurringRule rule, JalaliDate ref) {
    return _state.transactions.any((t) {
      if (t.recurringId == rule.id && t.date.year == ref.year && t.date.month == ref.month) {
        return true;
      }
      if (!AccountingEngine.isPnL(t)) return false;
      return switch (rule.frequency) {
        RecurringFrequency.monthly => t.date.year == ref.year &&
            t.date.month == ref.month &&
            t.categoryId == rule.categoryId &&
            t.amount == rule.amount,
        RecurringFrequency.yearly => t.date.year == ref.year &&
            t.categoryId == rule.categoryId &&
            t.amount == rule.amount,
        RecurringFrequency.weekly =>
          (ref.ordinalDay - t.date.ordinalDay).abs() <= 6 &&
              t.categoryId == rule.categoryId &&
              t.amount == rule.amount,
      };
    });
  }

  List<RecurringRule> dueRecurringRules([JalaliDate? refDate]) {
    final ref = refDate ?? JalaliDate.today();
    return _state.recurring.where((r) {
      if (!r.active) return false;
      final dismissKey = 'rec_${r.id}_${ref.year}_${ref.month}';
      if (_state.dismissedKeys.contains(dismissKey)) return false;
      if (r.frequency == RecurringFrequency.monthly && ref.day < r.dayOfPeriod) return false;
      return !isRecurringSatisfied(r, ref);
    }).toList();
  }

  Future<void> skipRecurringThisMonth(String ruleId) async {
    final ref = JalaliDate.today();
    final key = 'rec_${ruleId}_${ref.year}_${ref.month}';
    final next = Set<String>.from(_state.dismissedKeys)..add(key);
    await _persist(_state.copyWith(dismissedKeys: next), undoTitle: 'یادآور این ماه رد شد');
  }

  // ---- Categories ----
  Future<void> saveCategory({
    String? id,
    required CategoryType type,
    required String name,
    required String iconKey,
    required String colorHex,
  }) async {
    final list = List<Category>.from(_state.categories);
    if (id == null) {
      list.add(Category(
        id: 'cat_${generateId()}',
        name: name.trim(),
        type: type,
        iconKey: iconKey,
        colorHex: colorHex,
      ));
    } else {
      final idx = list.indexWhere((c) => c.id == id);
      if (idx >= 0) {
        list[idx] = list[idx].copyWith(name: name.trim(), iconKey: iconKey, colorHex: colorHex);
      }
    }
    await _persist(_state.copyWith(categories: list));
  }

  Future<void> archiveOrDeleteCategory(String categoryId) async {
    final inUse = _state.transactions.any((t) => t.categoryId == categoryId) ||
        _state.recurring.any((r) => r.categoryId == categoryId) ||
        _state.smsRules.any((r) => r.categoryId == categoryId);
    final list = inUse
        ? _state.categories
            .map((c) => c.id == categoryId ? c.copyWith(archived: true) : c)
            .toList()
        : _state.categories.where((c) => c.id != categoryId).toList();
    await _persist(_state.copyWith(categories: list));
  }

  // ---- SMS Ingestion, Auto-Booking & Review ----
  Future<AutoBookBatchResult> syncNativeSmsQueue() async {
    final rawList = await nativeBridge.drainBackgroundSms();
    if (rawList.isEmpty) {
      return AutoBookBatchResult(
        nextState: _state,
        autoBookedCount: 0,
        queuedForReviewCount: 0,
        duplicateSkippedCount: 0,
        otpSkippedCount: 0,
        autoBookedSummaries: const <String>[],
      );
    }
    final res = await ingestRawMessages(rawList);
    final ids = rawList.map((e) => e.nativeId).whereType<String>().toList();
    await nativeBridge.ackBackgroundSms(ids);
    return res;
  }

  Future<AutoBookBatchResult> scanHistoricalSms({int daysBack = 30}) async {
    final rawList = await nativeBridge.scanInboxSms(daysBack: daysBack);
    return ingestRawMessages(rawList);
  }

  Future<AutoBookBatchResult> ingestRawMessages(List<RawCapturedMessage> rawMessages) async {
    final res = AutoBookEngine.processIncoming(
      messages: rawMessages,
      state: _state,
      idGenerator: generateId,
    );
    if (res.autoBookedCount > 0 || res.queuedForReviewCount > 0 || res.otpSkippedCount > 0) {
      await _persist(res.nextState);
    }
    return res;
  }

  Future<void> setSmsAutomationMode(SmsAutomationMode mode) async {
    await _persist(_state.copyWith(settings: _state.settings.copyWith(smsMode: mode)));
  }

  Future<void> saveSmsRule(SmsCategoryRule rule) async {
    final list = List<SmsCategoryRule>.from(_state.smsRules);
    final idx = list.indexWhere((r) => r.id == rule.id);
    if (idx >= 0) {
      list[idx] = rule;
    } else {
      list.add(rule);
    }
    await _persist(_state.copyWith(smsRules: list));
  }

  Future<void> deleteSmsRule(String id) async {
    await _persist(_state.copyWith(
      smsRules: _state.smsRules.where((r) => r.id != id).toList(),
    ));
  }

  Future<void> confirmSmsQueueItem({
    required SmsInboxItem item,
    required bool isTransfer,
    required CategoryType direction,
    required String accountId,
    String? otherAccountId,
    required String categoryId,
    required int amount,
    required JalaliDate date,
    required String description,
    int transferFee = 0,
    ExpenseUse expenseUse = ExpenseUse.current,
  }) async {
    final txs = List<TransactionRecord>.from(_state.transactions);
    final learned = Map<String, String>.from(_state.learnedSmsKeys);
    final hints = Map<String, String>.from(_state.smsCategoryHints);
    final seen = Map<String, int>.from(_state.seenSmsHashes);
    var accounts = List<Account>.from(_state.accounts);

    for (final k in item.parsed.ownKeys) {
      if (k.startsWith('c:') || k.startsWith('a:')) {
        learned[k] = accountId;
      }
    }
    seen[item.hash] = DateTime.now().millisecondsSinceEpoch;

    if (isTransfer && otherAccountId != null && otherAccountId.isNotEmpty) {
      final isOut = direction == CategoryType.expense;
      final fromId = isOut ? accountId : otherAccountId;
      final toId = isOut ? otherAccountId : accountId;
      final fromAcc = accounts.firstWhere((a) => a.id == fromId);
      final toAcc = accounts.firstWhere((a) => a.id == toId);
      txs.addAll(AccountingEngine.createTransferTransactions(
        transferId: generateId(),
        outTxId: generateId(),
        inTxId: generateId(),
        fromAccountId: fromId,
        toAccountId: toId,
        fromLabel: fromAcc.displayName,
        toLabel: toAcc.displayName,
        amount: amount,
        date: date,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        note: description,
        feeAmount: transferFee,
        feeTxId: transferFee > 0 ? generateId() : null,
        smsHash: item.hash,
        smsRaw: item.rawText,
        smsSender: item.sender,
        source: 'sms_review',
      ));
    } else {
      hints['$accountId|${direction.wire}'] = categoryId;
      txs.add(TransactionRecord(
        id: generateId(),
        direction: direction,
        nature: TransactionNature.operating,
        categoryId: categoryId,
        amount: amount,
        description: description.trim(),
        date: date,
        accountId: accountId,
        expenseUse: expenseUse,
        source: 'sms_review',
        smsHash: item.hash,
        smsRaw: item.rawText,
        smsSender: item.sender,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }

    if (item.parsed.balanceToman != null) {
      accounts = accounts.map((a) {
        if (a.id != accountId) return a;
        return a.copyWith(
          lastBankBalance: item.parsed.balanceToman,
          lastBankBalanceDate: item.parsed.date,
          lastBankBalanceTime: item.parsed.time,
          bankMismatchDismissed: false,
        );
      }).toList();
    }

    final queue = _state.smsQueue.where((q) => q.id != item.id).toList();
    await _persist(
      _state.copyWith(
        accounts: accounts,
        transactions: txs,
        smsQueue: queue,
        learnedSmsKeys: learned,
        smsCategoryHints: hints,
        seenSmsHashes: seen,
      ),
      undoTitle: 'پیامک ثبت شد',
    );
  }

  Future<void> discardSmsQueueItem(SmsInboxItem item) async {
    final seen = Map<String, int>.from(_state.seenSmsHashes)
      ..[item.hash] = DateTime.now().millisecondsSinceEpoch;
    final queue = _state.smsQueue.where((q) => q.id != item.id).toList();
    await _persist(
      _state.copyWith(smsQueue: queue, seenSmsHashes: seen),
      undoTitle: 'پیامک از صف حذف شد',
    );
  }

  // ---- Backup, Cloud Sync & Reset ----
  Future<void> restoreState(TarazState restored) async {
    await _storage.saveRestoreSnapshot(_state);
    await _persist(restored);
  }

  Future<bool> undoLastRestore() async {
    final snap = await _storage.loadRestoreSnapshot();
    if (snap == null) return false;
    await _persist(snap);
    return true;
  }

  Future<void> markLocalBackupCompleted() async {
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(
          lastLocalBackupAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      ),
    );
  }

  Future<void> saveSupabaseConfig(String url, String anonKey) async {
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(
          supabaseUrl: url.trim(),
          supabaseAnonKey: anonKey.trim(),
        ),
      ),
    );
  }

  Future<void> markCloudSyncCompleted() async {
    await _persist(
      _state.copyWith(
        settings: _state.settings.copyWith(
          lastCloudSyncAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      ),
    );
  }

  Future<void> resetAllLocalData() async {
    await _storage.clearAll();
    _isLocked = false;
    _undoSnapshot = null;
    _state = TarazState.initial();
    await _storage.saveState(_state);
    notifyListeners();
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  String exportCsv() => BackupCryptoService.exportTransactionsCsv(_state);
}
