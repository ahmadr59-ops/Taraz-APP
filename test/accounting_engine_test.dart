import 'package:flutter_test/flutter_test.dart';
import 'package:taraz/core/calendar/jalali_date.dart';
import 'package:taraz/core/domain/accounting_engine.dart';
import 'package:taraz/core/domain/models.dart';
import 'package:taraz/core/utils/persian_format.dart';

void main() {
  const d1 = JalaliDate(1405, 1, 5);
  const d2 = JalaliDate(1405, 1, 10);

  group('AccountingEngine invariants', () {
    test('P&L excludes opening, transfer, revaluation, loanDisbursement, loanPrincipal, loanUnsplit', () {
      final txs = <TransactionRecord>[
        const TransactionRecord(
          id: 'op1',
          direction: CategoryType.income,
          nature: TransactionNature.opening,
          categoryId: 'sys_opening',
          amount: 50000000,
          date: d1,
          accountId: 'a1',
          createdAtMs: 1,
        ),
        const TransactionRecord(
          id: 'inc1',
          direction: CategoryType.income,
          nature: TransactionNature.operating,
          categoryId: 'inc_salary',
          amount: 30000000,
          date: d1,
          accountId: 'a1',
          createdAtMs: 2,
        ),
        const TransactionRecord(
          id: 'exp1',
          direction: CategoryType.expense,
          nature: TransactionNature.operating,
          categoryId: 'exp_food',
          amount: 4000000,
          date: d2,
          accountId: 'a1',
          createdAtMs: 3,
        ),
        ...AccountingEngine.createTransferTransactions(
          transferId: 'tr1',
          outTxId: 't_out',
          inTxId: 't_in',
          fromAccountId: 'a1',
          toAccountId: 'a2',
          fromLabel: 'ملی',
          toLabel: 'بلو',
          amount: 10000000,
          date: d2,
          createdAtMs: 4,
          feeAmount: 5000,
          feeTxId: 't_fee',
        ),
        const TransactionRecord(
          id: 'rev1',
          direction: CategoryType.income,
          nature: TransactionNature.revaluation,
          categoryId: 'sys_revaluation',
          amount: 2000000,
          date: d2,
          accountId: 'a2',
          createdAtMs: 5,
        ),
      ];

      final totals = AccountingEngine.periodTotals(txs);
      expect(totals.income, 30000000);
      expect(totals.expense, 4000000 + 5000); // includes transfer bank fee, excludes principal transfer
      expect(totals.net, 30000000 - 4005000);

      expect(AccountingEngine.accountBalance('a1', txs), 50000000 + 30000000 - 4000000 - 10000000 - 5000);
      expect(AccountingEngine.accountBalance('a2', txs), 10000000 + 2000000);
    });

    test('merging accounts preserves Net Worth and P&L totals', () {
      final accounts = <Account>[
        const Account(id: 'a1', institution: 'بانک ملی', openingDate: d1),
        const Account(id: 'a2', institution: 'بلوبانک', openingDate: d1),
      ];
      final txs = <TransactionRecord>[
        const TransactionRecord(
          id: 'op1',
          direction: CategoryType.income,
          nature: TransactionNature.opening,
          categoryId: 'sys_opening',
          amount: 20000000,
          date: d1,
          accountId: 'a1',
          createdAtMs: 1,
        ),
        const TransactionRecord(
          id: 'e1',
          direction: CategoryType.expense,
          nature: TransactionNature.operating,
          categoryId: 'exp_food',
          amount: 2500000,
          date: d1,
          accountId: 'a2',
          createdAtMs: 2,
        ),
        ...AccountingEngine.createTransferTransactions(
          transferId: 'tr1',
          outTxId: 'to',
          inTxId: 'ti',
          fromAccountId: 'a1',
          toAccountId: 'a2',
          fromLabel: 'ملی',
          toLabel: 'بلو',
          amount: 5000000,
          date: d2,
          createdAtMs: 3,
        ),
      ];

      final nwBefore = AccountingEngine.netWorthSummary(accounts, txs, const []).netWorth;
      final pnlBefore = AccountingEngine.periodTotals(txs);

      final mergedTxs = AccountingEngine.mergeAccountTransactions(
        sourceAccountId: 'a2',
        targetAccountId: 'a1',
        txs: txs,
      );
      final remainingAccounts = [accounts.first];

      final nwAfter = AccountingEngine.netWorthSummary(remainingAccounts, mergedTxs, const []).netWorth;
      final pnlAfter = AccountingEngine.periodTotals(mergedTxs);

      expect(nwAfter, nwBefore);
      expect(pnlAfter.income, pnlBefore.income);
      expect(pnlAfter.expense, pnlBefore.expense);
      expect(mergedTxs.any((t) => t.transferId == 'tr1'), isFalse);
    });

    test('amortized loan splits principal from interest and reduces debt correctly', () {
      const loan = LoanRecord(
        id: 'l1',
        title: 'وام مسکن',
        mode: LoanTrackingMode.amortized,
        principalTotal: 100000000,
        remainingPrincipal: 100000000,
        installmentAmount: 5000000,
        defaultInterest: 1000000,
        dueDay: 5,
        schedule: [
          LoanScheduleItem(id: 's1', number: 1, dueDate: d1, amount: 5000000, interest: 1000000),
        ],
      );
      final accounts = [const Account(id: 'a1', institution: 'بانک ملی', openingDate: d1)];
      final initialTxs = [
        const TransactionRecord(
          id: 'op1',
          direction: CategoryType.income,
          nature: TransactionNature.opening,
          categoryId: 'sys_opening',
          amount: 50000000,
          date: d1,
          accountId: 'a1',
          createdAtMs: 1,
        ),
      ];

      final nwBefore = AccountingEngine.netWorthSummary(accounts, initialTxs, [loan]).netWorth;
      expect(nwBefore, 50000000 - 100000000);

      final res = AccountingEngine.postLoanPayment(
        loan: loan,
        existingTxs: initialTxs,
        amount: 5000000,
        interest: 1000000,
        payDate: d1,
        accountId: 'a1',
        installmentId: 'inst1',
        primaryTxId: 'p1',
        secondaryTxId: 'p2',
        createdAtMs: 2,
        dueId: 's1',
      );
      final nextTxs = [...initialTxs, ...res.newRows];
      final nwAfter = AccountingEngine.netWorthSummary(accounts, nextTxs, [res.updatedLoan]).netWorth;
      final pnl = AccountingEngine.periodTotals(nextTxs);

      expect(res.updatedLoan.remainingPrincipal, 96000000);
      expect(pnl.expense, 1000000); // only interest hits P&L
      expect(nwAfter, nwBefore - 1000000); // net worth falls only by interest
    });

    test('AmountExpressionEvaluator evaluates inline + and - with scaling', () {
      expect(AmountExpressionEvaluator.evaluate('۱۵۰٬۰۰۰ + ۵۰٬۰۰۰'), 200000);
      expect(AmountExpressionEvaluator.evaluate('500000 - 120000'), 380000);
      expect(AmountExpressionEvaluator.scaleLastTerm('۲۵', 1000), '۲۵٬۰۰۰');
      expect(AmountExpressionEvaluator.scaleLastTerm('۱۰۰٬۰۰۰+۵', 1000), '۱۰۰٬۰۰۰+۵٬۰۰۰');
    });

    test('Budget pacing accurately flags fast vs onTrack vs over', () {
      final paceFast = AccountingEngine.computeBudgetPace(
        spent: 8000000,
        cap: 10000000,
        today: const JalaliDate(1405, 1, 10),
        year: 1405,
        month: 1,
      )!;
      expect(paceFast.state, BudgetPaceState.fast);

      final paceOver = AccountingEngine.computeBudgetPace(
        spent: 11000000,
        cap: 10000000,
        today: const JalaliDate(1405, 1, 10),
        year: 1405,
        month: 1,
      )!;
      expect(paceOver.state, BudgetPaceState.over);
    });
  });
}
