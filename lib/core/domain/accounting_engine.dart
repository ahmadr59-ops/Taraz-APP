import '../calendar/jalali_date.dart';
import 'models.dart';

class PeriodTotals {
  final int income;
  final int expense;
  final int net;
  final int currentExpense;
  final int durableExpense;
  final int unsplitInstallments;

  const PeriodTotals({
    required this.income,
    required this.expense,
    required this.net,
    required this.currentExpense,
    required this.durableExpense,
    required this.unsplitInstallments,
  });
}

class NetWorthSummary {
  final int cashAndBank;
  final int investments;
  final int knownLoanDebt;
  final int netWorth;
  final bool hasUnknownSimpleLoanDebt;

  const NetWorthSummary({
    required this.cashAndBank,
    required this.investments,
    required this.knownLoanDebt,
    required this.netWorth,
    required this.hasUnknownSimpleLoanDebt,
  });
}

class BudgetPaceReport {
  final bool isCurrentMonth;
  final int elapsedDays;
  final int totalDays;
  final int timePercent;
  final int spentPercent;
  final int expectedSpend;
  final BudgetPaceState state;

  const BudgetPaceReport({
    required this.isCurrentMonth,
    required this.elapsedDays,
    required this.totalDays,
    required this.timePercent,
    required this.spentPercent,
    required this.expectedSpend,
    required this.state,
  });
}

class LoanDueView {
  final LoanScheduleItem item;
  final int paid;
  final int remaining;
  final LoanDueStatus status;
  final bool isActionable;

  const LoanDueView({
    required this.item,
    required this.paid,
    required this.remaining,
    required this.status,
    required this.isActionable,
  });
}

class LoanPaymentGroup {
  final String installmentId;
  final int principal;
  final int interest;
  final int unsplit;
  final JalaliDate date;
  final String? accountId;
  final List<TransactionRecord> rows;

  const LoanPaymentGroup({
    required this.installmentId,
    required this.principal,
    required this.interest,
    required this.unsplit,
    required this.date,
    required this.accountId,
    required this.rows,
  });

  int get totalAmount => principal + interest + unsplit;
}

class AccountingEngine {
  static bool isPnL(TransactionRecord t) => t.nature == TransactionNature.operating;

  static bool isRecordedUpTo(TransactionRecord t, JalaliDate refDate) =>
      t.date.toCompactInt() <= refDate.toCompactInt();

  static int accountBalance(String accountId, List<TransactionRecord> txs) {
    var sum = 0;
    for (final t in txs) {
      if (t.accountId != accountId) continue;
      sum += t.isIncome ? t.amount : -t.amount;
    }
    return sum;
  }

  static int accountBalanceAsOf(
    String accountId,
    JalaliDate date,
    List<TransactionRecord> txs, {
    bool inclusive = true,
  }) {
    final limit = date.ordinalDay - (inclusive ? 0 : 1);
    var sum = 0;
    for (final t in txs) {
      if (t.accountId != accountId) continue;
      if (t.date.ordinalDay <= limit) {
        sum += t.isIncome ? t.amount : -t.amount;
      }
    }
    return sum;
  }

  static int assetsTotalAtMonth(
    int year,
    int month,
    List<Account> accounts,
    List<TransactionRecord> txs,
  ) {
    final endDay = JalaliDate.maxDayOfMonth(year, month);
    final limitDate = JalaliDate(year, month, endDay);
    var sum = 0;
    for (final a in accounts) {
      sum += accountBalanceAsOf(a.id, limitDate, txs, inclusive: true);
    }
    return sum;
  }

  static PeriodTotals periodTotals(List<TransactionRecord> txs) {
    var income = 0;
    var expense = 0;
    var currentExp = 0;
    var durableExp = 0;
    var unsplit = 0;
    for (final t in txs) {
      if (t.nature == TransactionNature.loanUnsplit) {
        unsplit += t.amount;
        continue;
      }
      if (!isPnL(t)) continue;
      if (t.isIncome) {
        income += t.amount;
      } else {
        expense += t.amount;
        if (t.expenseUse == ExpenseUse.durable) {
          durableExp += t.amount;
        } else {
          currentExp += t.amount;
        }
      }
    }
    return PeriodTotals(
      income: income,
      expense: expense,
      net: income - expense,
      currentExpense: currentExp,
      durableExpense: durableExp,
      unsplitInstallments: unsplit,
    );
  }

  static NetWorthSummary netWorthSummary(
    List<Account> accounts,
    List<TransactionRecord> txs,
    List<LoanRecord> loans,
  ) {
    var cash = 0;
    var invest = 0;
    for (final a in accounts) {
      final bal = accountBalance(a.id, txs);
      if (a.kind == AccountKind.investment) {
        invest += bal;
      } else {
        cash += bal;
      }
    }
    var knownDebt = 0;
    var unknownSimple = false;
    for (final l in loans) {
      if (l.mode == LoanTrackingMode.amortized && l.active) {
        knownDebt += l.remainingPrincipal;
      } else if (l.mode == LoanTrackingMode.simple && l.active) {
        final dueList = loanDueViews(l, txs);
        if (dueList.any((d) => d.remaining > 0)) {
          unknownSimple = true;
        }
      }
    }
    return NetWorthSummary(
      cashAndBank: cash,
      investments: invest,
      knownLoanDebt: knownDebt,
      netWorth: (cash + invest) - knownDebt,
      hasUnknownSimpleLoanDebt: unknownSimple,
    );
  }

  static TransactionRecord? findTransferPair(
    TransactionRecord leg,
    List<TransactionRecord> txs,
  ) {
    if (!leg.isTransfer || leg.transferId == null) return null;
    final candidates = txs.where((t) => t.transferId == leg.transferId && t.id != leg.id).toList();
    if (candidates.length != 1) return null;
    final other = candidates.first;
    if (other.direction == leg.direction || other.amount != leg.amount) return null;
    return other;
  }

  static List<TransactionRecord> createTransferTransactions({
    required String transferId,
    required String outTxId,
    required String inTxId,
    required String fromAccountId,
    required String toAccountId,
    required String fromLabel,
    required String toLabel,
    required int amount,
    required JalaliDate date,
    required int createdAtMs,
    String note = '',
    int feeAmount = 0,
    String? feeTxId,
    String? smsHash,
    String? smsRaw,
    String? smsSender,
    String source = 'manual',
  }) {
    if (fromAccountId == toAccountId) {
      throw ArgumentError('حساب مبدأ و مقصد نمی‌توانند یکسان باشند');
    }
    if (amount <= 0) {
      throw ArgumentError('مبلغ انتقال باید بیشتر از صفر باشد');
    }
    final cleanNote = note.trim();
    final suffix = cleanNote.isEmpty ? '' : ' · $cleanNote';

    final outLeg = TransactionRecord(
      id: outTxId,
      direction: CategoryType.expense,
      nature: TransactionNature.transfer,
      categoryId: 'sys_transfer',
      amount: amount,
      description: 'انتقال به $toLabel$suffix',
      date: date,
      accountId: fromAccountId,
      transferId: transferId,
      source: source,
      smsHash: smsHash,
      smsRaw: smsRaw,
      smsSender: smsSender,
      createdAtMs: createdAtMs,
    );
    final inLeg = TransactionRecord(
      id: inTxId,
      direction: CategoryType.income,
      nature: TransactionNature.transfer,
      categoryId: 'sys_transfer',
      amount: amount,
      description: 'دریافت از $fromLabel$suffix',
      date: date,
      accountId: toAccountId,
      transferId: transferId,
      source: source,
      createdAtMs: createdAtMs,
    );
    final rows = <TransactionRecord>[outLeg, inLeg];
    if (feeAmount > 0 && feeTxId != null) {
      rows.add(TransactionRecord(
        id: feeTxId,
        direction: CategoryType.expense,
        nature: TransactionNature.operating,
        categoryId: 'sys_bank_fee',
        amount: feeAmount,
        description: 'کارمزد انتقال',
        date: date,
        accountId: fromAccountId,
        transferFeeFor: transferId,
        source: source,
        createdAtMs: createdAtMs,
      ));
    }
    return rows;
  }

  /// Merges `sourceAccountId` into `targetAccountId` while keeping Net Worth and P&L invariant.
  static List<TransactionRecord> mergeAccountTransactions({
    required String sourceAccountId,
    required String targetAccountId,
    required List<TransactionRecord> txs,
  }) {
    if (sourceAccountId == targetAccountId) return txs;
    final dropIds = <String>{};
    final dropTransferIds = <String>{};

    for (final t in txs) {
      if (t.accountId == sourceAccountId && t.isTransfer) {
        final pair = findTransferPair(t, txs);
        if (pair != null && pair.accountId == targetAccountId) {
          dropIds.add(t.id);
          dropIds.add(pair.id);
          if (t.transferId != null) dropTransferIds.add(t.transferId!);
        }
      }
    }

    return txs.where((t) => !dropIds.contains(t.id)).map((t) {
      var updated = t;
      if (t.transferFeeFor != null && dropTransferIds.contains(t.transferFeeFor)) {
        updated = TransactionRecord(
          id: t.id,
          direction: t.direction,
          nature: t.nature,
          categoryId: t.categoryId,
          amount: t.amount,
          description: t.description,
          date: t.date,
          accountId: t.accountId,
          expenseUse: t.expenseUse,
          source: t.source,
          createdAtMs: t.createdAtMs,
        );
      }
      if (updated.accountId == sourceAccountId) {
        updated = updated.copyWith(accountId: targetAccountId);
      }
      return updated;
    }).toList();
  }

  static BudgetPaceReport? computeBudgetPace({
    required int spent,
    required int cap,
    required JalaliDate today,
    required int year,
    required int month,
  }) {
    if (cap <= 0) return null;
    final selIndex = year * 12 + (month - 1);
    final curIndex = today.monthIndex;
    final totalDays = JalaliDate.maxDayOfMonth(year, month);
    final spentPct = ((spent / cap) * 100).round();

    if (selIndex == curIndex) {
      final elapsed = today.day.clamp(1, totalDays);
      final timePct = ((elapsed / totalDays) * 100).round();
      final expected = ((cap * elapsed) / totalDays).round();
      final state = spent > cap
          ? BudgetPaceState.over
          : spentPct > timePct + 10
              ? BudgetPaceState.fast
              : spentPct < timePct - 10
                  ? BudgetPaceState.slow
                  : BudgetPaceState.onTrack;
      return BudgetPaceReport(
        isCurrentMonth: true,
        elapsedDays: elapsed,
        totalDays: totalDays,
        timePercent: timePct,
        spentPercent: spentPct,
        expectedSpend: expected,
        state: state,
      );
    }

    if (selIndex < curIndex) {
      return BudgetPaceReport(
        isCurrentMonth: false,
        elapsedDays: totalDays,
        totalDays: totalDays,
        timePercent: 100,
        spentPercent: spentPct,
        expectedSpend: cap,
        state: spent > cap ? BudgetPaceState.over : BudgetPaceState.done,
      );
    }

    return BudgetPaceReport(
      isCurrentMonth: false,
      elapsedDays: 0,
      totalDays: totalDays,
      timePercent: 0,
      spentPercent: spentPct,
      expectedSpend: 0,
      state: BudgetPaceState.future,
    );
  }

  static List<LoanPaymentGroup> loanPaymentGroups(
    String loanId,
    List<TransactionRecord> txs,
  ) {
    final map = <String, List<TransactionRecord>>{};
    for (final t in txs) {
      if (t.loanId == loanId && t.installmentId != null) {
        map.putIfAbsent(t.installmentId!, () => <TransactionRecord>[]).add(t);
      }
    }
    final groups = <LoanPaymentGroup>[];
    for (final entry in map.entries) {
      var principal = 0;
      var interest = 0;
      var unsplit = 0;
      for (final row in entry.value) {
        if (row.nature == TransactionNature.loanUnsplit) {
          unsplit += row.amount;
        } else if (row.nature == TransactionNature.loanPrincipal) {
          principal += row.amount;
        } else if (isPnL(row) && row.isExpense) {
          interest += row.amount;
        }
      }
      final first = entry.value.first;
      groups.add(LoanPaymentGroup(
        installmentId: entry.key,
        principal: principal,
        interest: interest,
        unsplit: unsplit,
        date: first.date,
        accountId: first.accountId,
        rows: entry.value,
      ));
    }
    groups.sort((a, b) => b.date.compareTo(a.date));
    return groups;
  }

  static List<LoanDueView> loanDueViews(
    LoanRecord loan,
    List<TransactionRecord> txs, {
    JalaliDate? today,
  }) {
    final nowOrd = (today ?? JalaliDate.today()).ordinalDay;
    final paidMap = <String, int>{};
    for (final g in loanPaymentGroups(loan.id, txs)) {
      for (final row in g.rows) {
        if (row.dueAllocations != null) {
          for (final alloc in row.dueAllocations!) {
            paidMap[alloc.dueId] = (paidMap[alloc.dueId] ?? 0) + alloc.amount;
          }
        }
      }
    }

    final views = loan.schedule.map((item) {
      final paid = paidMap[item.id] ?? 0;
      final remaining = (item.amount - paid).clamp(0, item.amount);
      final dueOrd = item.dueDate.ordinalDay;
      final status = remaining == 0
          ? LoanDueStatus.paid
          : paid > 0
              ? LoanDueStatus.partial
              : dueOrd < nowOrd
                  ? LoanDueStatus.overdue
                  : dueOrd == nowOrd
                      ? LoanDueStatus.dueToday
                      : LoanDueStatus.future;
      return LoanDueView(
        item: item,
        paid: paid,
        remaining: remaining,
        status: status,
        isActionable: remaining > 0 && dueOrd <= nowOrd,
      );
    }).toList();
    views.sort((a, b) => a.item.dueDate.compareTo(b.item.dueDate));
    return views;
  }

  static ({LoanRecord updatedLoan, List<TransactionRecord> newRows, List<String> removeTxIds})
      postLoanPayment({
    required LoanRecord loan,
    required List<TransactionRecord> existingTxs,
    required int amount,
    required int interest,
    required JalaliDate payDate,
    required String accountId,
    required String installmentId,
    required String primaryTxId,
    required String? secondaryTxId,
    required int createdAtMs,
    String? dueId,
    bool coverMultiple = false,
    String? linkExistingTxId,
    String? smsHash,
    String? smsRaw,
    String? smsSender,
    String source = 'manual',
  }) {
    if (amount <= 0 || interest < 0 || interest > amount) {
      throw ArgumentError('مبلغ قسط یا سهم سود معتبر نیست');
    }

    final isSimple = loan.mode == LoanTrackingMode.simple;
    final principal = isSimple ? 0 : (amount - interest);
    if (!isSimple && principal > loan.remainingPrincipal) {
      throw ArgumentError('اصل پرداختی نمی‌تواند بیشتر از مانده اصل بدهی باشد');
    }

    // Build allocations against schedule if available
    final allocations = <LoanAllocation>[];
    if (loan.schedule.isNotEmpty) {
      final views = loanDueViews(loan, existingTxs);
      final startIndex = dueId != null
          ? views.indexWhere((v) => v.item.id == dueId)
          : views.indexWhere((v) => v.remaining > 0);
      if (startIndex >= 0) {
        var left = amount;
        for (var i = startIndex; i < views.length && left > 0; i++) {
          final v = views[i];
          if (v.remaining <= 0) continue;
          final take = left < v.remaining ? left : v.remaining;
          allocations.add(LoanAllocation(dueId: v.item.id, amount: take));
          left -= take;
          if (!coverMultiple) break;
        }
        if (left > 0) {
          throw ArgumentError('مبلغ از باقیمانده اقساط انتخاب‌شده بیشتر است');
        }
      }
    }

    final removeIds = <String>[];
    if (linkExistingTxId != null && linkExistingTxId.isNotEmpty) {
      final orig = existingTxs.where((t) => t.id == linkExistingTxId).firstOrNull;
      if (orig == null || orig.amount != amount || orig.accountId != accountId) {
        throw ArgumentError('تراکنش انتخابی با مبلغ یا حساب قسط مطابقت ندارد');
      }
      removeIds.add(orig.id);
    }

    final rows = <TransactionRecord>[];
    if (isSimple) {
      rows.add(TransactionRecord(
        id: primaryTxId,
        direction: CategoryType.expense,
        nature: TransactionNature.loanUnsplit,
        categoryId: 'sys_loan_unsplit',
        amount: amount,
        description: 'پرداخت قسط ${loan.title}',
        date: payDate,
        accountId: accountId,
        loanId: loan.id,
        installmentId: installmentId,
        dueAllocations: allocations.isEmpty ? null : allocations,
        source: source,
        smsHash: smsHash,
        smsRaw: smsRaw,
        smsSender: smsSender,
        createdAtMs: createdAtMs,
      ));
    } else {
      if (principal > 0) {
        rows.add(TransactionRecord(
          id: primaryTxId,
          direction: CategoryType.expense,
          nature: TransactionNature.loanPrincipal,
          categoryId: 'sys_loan_principal',
          amount: principal,
          description: 'اصل قسط ${loan.title}',
          date: payDate,
          accountId: accountId,
          loanId: loan.id,
          installmentId: installmentId,
          dueAllocations: allocations.isEmpty ? null : allocations,
          source: source,
          smsHash: smsHash,
          smsRaw: smsRaw,
          smsSender: smsSender,
          createdAtMs: createdAtMs,
        ));
      }
      if (interest > 0) {
        final usePrimary = principal == 0;
        rows.add(TransactionRecord(
          id: usePrimary ? primaryTxId : (secondaryTxId ?? '${primaryTxId}_int'),
          direction: CategoryType.expense,
          nature: TransactionNature.operating,
          categoryId: 'exp_loan',
          amount: interest,
          description: 'سود قسط ${loan.title}',
          date: payDate,
          accountId: accountId,
          loanId: loan.id,
          installmentId: installmentId,
          dueAllocations: usePrimary && allocations.isNotEmpty ? allocations : null,
          source: source,
          smsHash: usePrimary ? smsHash : null,
          createdAtMs: createdAtMs,
        ));
      }
    }

    final nextRemaining = (loan.remainingPrincipal - principal).clamp(0, loan.principalTotal);
    final simulatedTxs = <TransactionRecord>[
      ...existingTxs.where((t) => !removeIds.contains(t.id)),
      ...rows,
    ];
    final stillActive = isSimple
        ? loanDueViews(loan, simulatedTxs).any((v) => v.remaining > 0)
        : nextRemaining > 0;

    final updatedLoan = loan.copyWith(
      remainingPrincipal: nextRemaining,
      active: stillActive,
    );

    return (updatedLoan: updatedLoan, newRows: rows, removeTxIds: removeIds);
  }
}
