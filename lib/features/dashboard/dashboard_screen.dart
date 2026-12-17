import 'package:flutter/material.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/accounting_engine.dart';
import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';
import '../more/accounts_sheet.dart';
import '../more/backup_cloud_sheet.dart';
import '../more/budgets_loans_recurring_sheets.dart';
import '../sms/sms_hub_sheet.dart';
import '../transactions/quick_add_sheet.dart';
import '../transactions/transactions_screen.dart';

class DashboardScreen extends StatelessWidget {
  final TarazController controller;
  const DashboardScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final today = JalaliDate.today();
    final selY = controller.selectedYear;
    final selM = controller.selectedMonth;
    final hide = state.settings.hideBalances;

    final netWorth = AccountingEngine.netWorthSummary(state.accounts, state.transactions, state.loans);
    final monthTxs = state.transactions.where((t) {
      if (t.date.year != selY || t.date.month != selM) return false;
      return AccountingEngine.isRecordedUpTo(t, today);
    }).toList();
    final monthTotals = AccountingEngine.periodTotals(monthTxs);

    final weekStartOrd = today.ordinalDay - 6;
    final weekTxs = state.transactions.where((t) {
      if (!AccountingEngine.isPnL(t)) return false;
      final o = t.date.ordinalDay;
      return o >= weekStartOrd && o <= today.ordinalDay;
    }).toList();
    final weekTotals = AccountingEngine.periodTotals(weekTxs);

    final recentTxs = state.transactions
        .where((t) =>
            !t.isOpening &&
            t.nature != TransactionNature.revaluation &&
            !(t.isTransfer && t.isIncome && AccountingEngine.findTransferPair(t, state.transactions) != null))
        .toList()
      ..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.createdAtMs.compareTo(a.createdAtMs);
      });

    final budgets = controller.budgetsForPeriod(selY, selM);
    var totalBudgetCap = 0;
    var totalBudgetSpent = 0;
    for (final entry in budgets.entries) {
      if (entry.value <= 0) continue;
      totalBudgetCap += entry.value;
      totalBudgetSpent += monthTxs
          .where((t) => AccountingEngine.isPnL(t) && t.isExpense && t.categoryId == entry.key)
          .fold<int>(0, (s, t) => s + t.amount);
    }
    final budgetPace = AccountingEngine.computeBudgetPace(
      spent: totalBudgetSpent,
      cap: totalBudgetCap,
      today: today,
      year: selY,
      month: selM,
    );

    final todoWidgets = _buildActionInbox(context, today);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('تراز', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(today.formatFull(), style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'ورود پیامک بانکی',
            onPressed: () => showSmsHubSheet(context, controller),
            icon: Badge(
              isLabelVisible: state.smsQueue.isNotEmpty,
              label: Text(PersianFormat.toFaDigits(state.smsQueue.length.toString())),
              child: const Icon(Icons.sms_outlined),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => controller.syncNativeSmsQueue(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
          children: [
            // Hero Card
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF2E83DE), Color(0xFF0D4DB5)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: TarazColors.primary.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('موجودی نقد و بانک',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                        ],
                      ),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => showAccountsSheet(context, controller),
                        child: const Text('حساب‌ها ‹', style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          hide ? '•••••• تومان' : PersianFormat.formatMoney(netWorth.cashAndBank),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: controller.toggleHideBalances,
                        icon: Icon(
                          hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hide
                        ? 'برای نمایش جزئیات دارایی آیکون چشم را لمس کنید'
                        : 'خالص دارایی ثبت‌شده: ${PersianFormat.formatMoney(netWorth.netWorth)}'
                            '${netWorth.investments > 0 ? ' · سرمایه‌گذاری ${PersianFormat.formatMoney(netWorth.investments, compactUnit: true)}' : ''}'
                            '${netWorth.knownLoanDebt > 0 ? ' · بدهی ${PersianFormat.formatMoney(netWorth.knownLoanDebt, compactUnit: true)}' : ''}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Action Inbox
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              todoWidgets.isEmpty ? '✅ کاری منتظر اقدام نیست' : '📋 کارهای من',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                            if (todoWidgets.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: TarazColors.primary,
                                child: Text(
                                  PersianFormat.toFaDigits(todoWidgets.length.toString()),
                                  style: const TextStyle(color: Colors.white, fontSize: 11),
                                ),
                              ),
                            ],
                          ],
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.sms_outlined, size: 16),
                          label: const Text('پیامک بانکی', style: TextStyle(fontSize: 12)),
                          onPressed: () => showSmsHubSheet(context, controller),
                        ),
                      ],
                    ),
                    if (todoWidgets.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...todoWidgets.take(4),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Month selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('عملکرد ماه', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                Row(
                  children: [
                    if (selY != today.year || selM != today.month)
                      TextButton(
                        onPressed: controller.goToCurrentMonth,
                        child: const Text('ماه جاری'),
                      ),
                    IconButton(
                      onPressed: () {
                        final prev = JalaliDate(selY, selM, 1).addMonths(-1);
                        controller.setSelectedPeriod(prev.year, prev.month);
                      },
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: TarazColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        JalaliDate(selY, selM, 1).formatMonthYear(),
                        style: const TextStyle(
                            color: TarazColors.primary, fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        final next = JalaliDate(selY, selM, 1).addMonths(1);
                        controller.setSelectedPeriod(next.year, next.month);
                      },
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Income & Expense cards
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'درآمد ماه',
                    amount: monthTotals.income,
                    bg: TarazColors.incomeSoft,
                    fg: TarazColors.income,
                    icon: Icons.arrow_upward_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'هزینه ماه',
                    amount: monthTotals.expense,
                    bg: TarazColors.expenseSoft,
                    fg: TarazColors.expense,
                    icon: Icons.arrow_downward_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Monthly Net & Budget Pulse
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          monthTotals.net >= 0 ? 'مازاد درآمد بر هزینه' : 'کسری درآمد نسبت به هزینه',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        Text(
                          '${monthTotals.net >= 0 ? '+' : '−'}${PersianFormat.formatMoney(monthTotals.net.abs())}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: monthTotals.net >= 0 ? TarazColors.income : TarazColors.expense,
                          ),
                        ),
                      ],
                    ),
                    if (budgetPace != null) ...[
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('نبض بودجه ماه',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          Text(
                            '${PersianFormat.formatNumber(totalBudgetSpent)} از ${PersianFormat.formatNumber(totalBudgetCap)} ت (${PersianFormat.toFaDigits(budgetPace.spentPercent.toString())}٪)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: budgetPace.state == BudgetPaceState.over
                                  ? TarazColors.expense
                                  : budgetPace.state == BudgetPaceState.fast
                                      ? TarazColors.warning
                                      : TarazColors.income,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (totalBudgetSpent / (totalBudgetCap > 0 ? totalBudgetCap : 1)).clamp(0.0, 1.0),
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(5),
                        color: budgetPace.state == BudgetPaceState.over
                            ? TarazColors.expense
                            : budgetPace.state == BudgetPaceState.fast
                                ? TarazColors.warning
                                : TarazColors.income,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        budgetPace.state.faLabel,
                        style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // 7-day summary
            Card(
              child: ExpansionTile(
                title: const Text('📅 خلاصه ۷ روز اخیر',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                subtitle: Text(
                  'هزینه: ${PersianFormat.formatMoney(weekTotals.expense, compactUnit: true)} · درآمد: ${PersianFormat.formatMoney(weekTotals.income, compactUnit: true)}',
                  style: const TextStyle(fontSize: 12),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('درآمد ۷ روزه'),
                            Text(PersianFormat.formatMoney(weekTotals.income),
                                style: const TextStyle(
                                    color: TarazColors.income, fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('هزینه ۷ روزه'),
                            Text(PersianFormat.formatMoney(weekTotals.expense),
                                style: const TextStyle(
                                    color: TarazColors.expense, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Recent transactions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('آخرین تراکنش‌ها', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                TextButton(
                  onPressed: () => controller.setTabIndex(1),
                  child: const Text('مشاهده همه ‹'),
                ),
              ],
            ),
            if (recentTxs.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('هنوز تراکنشی ثبت نشده است.', textAlign: TextAlign.center),
                ),
              )
            else
              Card(
                child: Column(
                  children: recentTxs
                      .take(5)
                      .map((tx) => TransactionListTile(controller: controller, tx: tx))
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildActionInbox(BuildContext context, JalaliDate today) {
    final rows = <Widget>[];
    final smsCount = controller.state.smsQueue.length;
    if (smsCount > 0) {
      rows.add(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: TarazColors.primarySoft, child: Icon(Icons.sms, size: 18)),
        title: Text('${PersianFormat.toFaDigits(smsCount.toString())} پیامک بانکی منتظر بررسی',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        trailing: FilledButton.tonal(
          onPressed: () => showSmsReviewQueueSheet(context, controller),
          child: const Text('بررسی'),
        ),
      ));
    }

    for (final m in controller.bankMismatches) {
      rows.add(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(
          backgroundColor: TarazColors.warningSoft,
          child: Icon(Icons.balance, color: TarazColors.warning, size: 18),
        ),
        title: Text(
          'مغایرت ${m.account.displayName}: بانک ${PersianFormat.formatMoney(m.diff.abs(), compactUnit: true)} ${m.diff < 0 ? 'کمتر' : 'بیشتر'}',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        trailing: FilledButton.tonal(
          onPressed: () => _openMismatchFix(context, m),
          child: const Text('تطبیق'),
        ),
      ));
    }

    for (final r in controller.dueRecurringRules(today)) {
      rows.add(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: TarazColors.primarySoft, child: Icon(Icons.repeat, size: 18)),
        title: Text('سررسید: ${r.title} (${PersianFormat.formatMoney(r.amount, compactUnit: true)})',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => controller.skipRecurringThisMonth(r.id),
              child: const Text('رد ماه', style: TextStyle(fontSize: 11.5)),
            ),
            FilledButton.tonal(
              onPressed: () => showQuickAddSheet(
                context,
                controller,
                initialDirection: r.direction,
                initialAmount: r.amount,
                initialAccountId: r.accountId,
                initialDescription: r.title,
                recurringId: r.id,
              ),
              child: const Text('ثبت'),
            ),
          ],
        ),
      ));
    }

    final dueLoansCount = controller.state.loans.where((l) {
      if (!l.active) return false;
      return AccountingEngine.loanDueViews(l, controller.state.transactions, today: today)
          .any((v) => v.isActionable);
    }).length;
    if (dueLoansCount > 0) {
      rows.add(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: TarazColors.warningSoft, child: Icon(Icons.event_note, size: 18)),
        title: Text('${PersianFormat.toFaDigits(dueLoansCount.toString())} وام دارای قسط سررسیدشده',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        trailing: FilledButton.tonal(
          onPressed: () => showLoansSheet(context, controller),
          child: const Text('بررسی'),
        ),
      ));
    }

    final lastBk = controller.state.settings.lastLocalBackupAtMs;
    final lastCloud = controller.state.settings.lastCloudSyncAtMs;
    final newestBk = lastBk > lastCloud ? lastBk : lastCloud;
    if (controller.state.transactions.length >= 5 &&
        (newestBk == 0 || DateTime.now().millisecondsSinceEpoch - newestBk > 7 * 86400000)) {
      rows.add(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: TarazColors.warningSoft, child: Icon(Icons.shield_outlined, size: 18)),
        title: const Text('بیش از ۷ روز از آخرین پشتیبان گذشته است',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        trailing: FilledButton.tonal(
          onPressed: () => showBackupAndCloudSheet(context, controller),
          child: const Text('پشتیبان'),
        ),
      ));
    }

    return rows;
  }

  Future<void> _openMismatchFix(BuildContext context, BankMismatchItem m) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تطبیق موجودی ${m.account.displayName}'),
        content: Text(
          'موجودی اعلامی پیامک بانک (${m.bankDate.formatNumeric()}): ${PersianFormat.formatMoney(m.bankBalance)}\n'
          'موجودی اپ تا همان روز: ${PersianFormat.formatMoney(m.appBalanceAsOfDate)}\n'
          'اختلاف: ${PersianFormat.formatMoney(m.diff)}',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await controller.dismissBankMismatch(m.account.id);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('نادیده گرفتن'),
          ),
          OutlinedButton(
            onPressed: () async {
              await controller.applyBalanceCorrection(
                m.account.id,
                m.appBalanceAsOfDate + m.diff,
                description: 'هم‌ترازی موجودی با پیامک بانک',
                date: m.bankDate,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('هم‌تراز کردن موجودی'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              showQuickAddSheet(
                context,
                controller,
                initialDirection: m.diff < 0 ? CategoryType.expense : CategoryType.income,
                initialAmount: m.diff.abs(),
                initialAccountId: m.account.id,
                initialDescription: m.diff < 0 ? 'هزینه ثبت‌نشده' : 'واریز ثبت‌نشده',
                initialDate: m.bankDate,
              );
            },
            child: Text('ثبت ${m.diff < 0 ? 'هزینه' : 'درآمد'} جامانده'),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final int amount;
  final Color bg;
  final Color fg;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.amount,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(title, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            PersianFormat.formatNumber(amount),
            style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          Text('تومان', style: TextStyle(color: fg.withValues(alpha: 0.8), fontSize: 11.5)),
        ],
      ),
    );
  }
}
