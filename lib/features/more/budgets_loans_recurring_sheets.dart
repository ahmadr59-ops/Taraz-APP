import 'package:flutter/material.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/accounting_engine.dart';
import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';
import '../transactions/quick_add_sheet.dart';

Future<void> showBudgetManagerSheet(BuildContext context, TarazController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => _BudgetManagerSheet(controller: controller),
  );
}

Future<void> showLoansSheet(BuildContext context, TarazController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => _LoansSheet(controller: controller),
  );
}

Future<void> showRecurringSheet(BuildContext context, TarazController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => _RecurringSheet(controller: controller),
  );
}

class _BudgetManagerSheet extends StatefulWidget {
  final TarazController controller;
  const _BudgetManagerSheet({required this.controller});

  @override
  State<_BudgetManagerSheet> createState() => _BudgetManagerSheetState();
}

class _BudgetManagerSheetState extends State<_BudgetManagerSheet> {
  late Map<String, int> _draft;

  @override
  void initState() {
    super.initState();
    _draft = Map<String, int>.from(
      widget.controller.budgetsForPeriod(
        widget.controller.selectedYear,
        widget.controller.selectedMonth,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final y = widget.controller.selectedYear;
    final m = widget.controller.selectedMonth;
    final cats = widget.controller.state.categories
        .where((c) => !c.archived && c.type == CategoryType.expense)
        .toList();
    final availableToAdd = cats.where((c) => !_draft.containsKey(c.id)).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'بودجه ماهانه (${JalaliDate(y, m, 1).formatMonthYear()})',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                final prev = JalaliDate(y, m, 1).addMonths(-1);
                setState(() {
                  _draft = Map<String, int>.from(
                    widget.controller.budgetsForPeriod(prev.year, prev.month),
                  );
                });
              },
              icon: const Icon(Icons.copy_all_outlined, size: 18),
              label: const Text('کپی بودجه ماه قبل'),
            ),
            const SizedBox(height: 8),
            ..._draft.entries.map((entry) {
              final cat = cats.where((c) => c.id == entry.key).firstOrNull;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(cat?.name ?? entry.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        initialValue: entry.value > 0 ? PersianFormat.formatNumber(entry.value) : '',
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'سقف (تومان)', isDense: true),
                        onChanged: (v) {
                          _draft[entry.key] = PersianFormat.parseIntOrZero(v);
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _draft.remove(entry.key)),
                    ),
                  ],
                ),
              );
            }),
            if (availableToAdd.isNotEmpty) ...[
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: null,
                decoration: const InputDecoration(labelText: 'افزودن دسته به بودجه'),
                items: availableToAdd
                    .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _draft[v] = 0);
                },
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                await widget.controller.saveMonthlyBudget(y, m, _draft);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('ذخیره بودجه این ماه'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoansSheet extends StatelessWidget {
  final TarazController controller;
  const _LoansSheet({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final loans = controller.state.loans;
        final txs = controller.state.transactions;

        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('دفترچه یادآور اقساط و بدهی',
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                    FilledButton.icon(
                      onPressed: () => _openNewLoanDialog(context),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('مورد جدید'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'ابزار پیگیری دستی سررسید اقساط؛ هیچ خدمات مالی یا تسهیلاتی ارائه نمی‌شود.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                if (loans.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('هنوز قسط یا بدهی ثبت نشده است.', textAlign: TextAlign.center),
                  )
                else
                  ...loans.map((l) {
                    final views = AccountingEngine.loanDueViews(l, txs);
                    final paidTracked = views.where((v) => v.remaining == 0).length;
                    final total = l.paidBeforeCount + views.length;
                    final paid = l.paidBeforeCount + paidTracked;
                    final nextDue = views.where((v) => v.remaining > 0).firstOrNull;
                    final pct = total > 0 ? (paid / total).clamp(0.0, 1.0) : 0.0;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${l.title}${l.lender.isNotEmpty ? ' (${l.lender})' : ''}',
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                  ),
                                ),
                                Text(
                                  '${PersianFormat.toFaDigits(paid.toString())} از ${PersianFormat.toFaDigits(total.toString())} قسط',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(value: pct, minHeight: 7, borderRadius: BorderRadius.circular(6)),
                            const SizedBox(height: 8),
                            if (l.mode == LoanTrackingMode.amortized)
                              Text(
                                'مانده اصل بدهی: ${PersianFormat.formatMoney(l.remainingPrincipal)}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            if (nextDue != null)
                              Text(
                                'سررسید بعدی: ${nextDue.item.dueDate.formatNumeric()} · ${PersianFormat.formatMoney(nextDue.remaining)} (${nextDue.status.faLabel})',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: nextDue.status == LoanDueStatus.overdue
                                      ? TarazColors.expense
                                      : TarazColors.primary,
                                ),
                              )
                            else
                              const Text('همه اقساط ثبت‌شده تسویه شده‌اند ✅',
                                  style: TextStyle(color: TarazColors.income, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (nextDue != null)
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () => _openPayDialog(context, l, nextDue),
                                      child: const Text('ثبت پرداخت قسط'),
                                    ),
                                  ),
                                if (nextDue != null) const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () => controller.deleteLoan(l.id),
                                  child: const Text('حذف', style: TextStyle(color: TarazColors.expense)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openNewLoanDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final lenderCtrl = TextEditingController();
    final instCtrl = TextEditingController();
    final countCtrl = TextEditingController(text: '12');
    final paidBeforeCtrl = TextEditingController(text: '0');
    final principalCtrl = TextEditingController();
    final interestCtrl = TextEditingController(text: '0');
    var mode = LoanTrackingMode.simple;
    final firstDue = JalaliDate.today();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('افزودن برنامه اقساط'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان (مثلاً قسط مسکن)')),
                const SizedBox(height: 8),
                TextField(controller: lenderCtrl, decoration: const InputDecoration(labelText: 'نام بانک / طرف حساب (اختیاری)')),
                const SizedBox(height: 8),
                SegmentedButton<LoanTrackingMode>(
                  segments: const [
                    ButtonSegment(value: LoanTrackingMode.simple, label: Text('پیگیری ساده')),
                    ButtonSegment(value: LoanTrackingMode.amortized, label: Text('تفکیک اصل/سود')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => setS(() => mode = s.first),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: instCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'مبلغ هر قسط (تومان)'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: countCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'اقساط باقیمانده'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: paidBeforeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'پرداخت‌شده قبلی'),
                      ),
                    ),
                  ],
                ),
                if (mode == LoanTrackingMode.amortized) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: principalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'مانده اصل بدهی (تومان)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: interestCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'سهم سود هر قسط (تومان)'),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
            FilledButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final inst = PersianFormat.parseIntOrZero(instCtrl.text);
                final count = PersianFormat.parseIntOrZero(countCtrl.text).clamp(1, 600);
                final paidBefore = PersianFormat.parseIntOrZero(paidBeforeCtrl.text).clamp(0, 600);
                final principal = PersianFormat.parseIntOrZero(principalCtrl.text);
                final interest = PersianFormat.parseIntOrZero(interestCtrl.text);
                if (title.isEmpty || inst <= 0) return;
                await controller.saveNewLoan(
                  title: title,
                  lender: lenderCtrl.text,
                  mode: mode,
                  installmentAmount: inst,
                  count: count,
                  firstDueDate: firstDue,
                  principalTotal: principal > 0 ? principal : inst * count,
                  defaultInterest: interest,
                  paidBeforeCount: paidBefore,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('ذخیره'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    lenderCtrl.dispose();
    instCtrl.dispose();
    countCtrl.dispose();
    paidBeforeCtrl.dispose();
    principalCtrl.dispose();
    interestCtrl.dispose();
  }

  Future<void> _openPayDialog(BuildContext context, LoanRecord loan, LoanDueView due) async {
    final activeAccs = controller.state.accounts.where((a) => !a.archived).toList();
    if (activeAccs.isEmpty) return;
    var accId = activeAccs.first.id;
    final amtCtrl = TextEditingController(text: PersianFormat.formatNumber(due.remaining));
    final intCtrl = TextEditingController(
      text: loan.mode == LoanTrackingMode.amortized
          ? PersianFormat.formatNumber(loan.defaultInterest)
          : '0',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('پرداخت قسط ${loan.title}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: accId,
                decoration: const InputDecoration(labelText: 'پرداخت از حساب'),
                items: activeAccs
                    .map((a) => DropdownMenuItem(value: a.id, child: Text(a.displayName)))
                    .toList(),
                onChanged: (v) => setS(() => accId = v ?? accId),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ کل قسط (تومان)'),
              ),
              if (loan.mode == LoanTrackingMode.amortized) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: intCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'سهم سود (تومان — هزینه مالی)'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
            FilledButton(
              onPressed: () async {
                final amt = PersianFormat.parseIntOrZero(amtCtrl.text);
                final intr = loan.mode == LoanTrackingMode.amortized
                    ? PersianFormat.parseIntOrZero(intCtrl.text)
                    : 0;
                if (amt <= 0) return;
                try {
                  await controller.payLoanInstallment(
                    loan: loan,
                    amount: amt,
                    interest: intr,
                    payDate: JalaliDate.today(),
                    accountId: accId,
                    dueId: due.item.id,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
              child: const Text('ثبت پرداخت'),
            ),
          ],
        ),
      ),
    );
    amtCtrl.dispose();
    intCtrl.dispose();
  }
}

class _RecurringSheet extends StatelessWidget {
  final TarazController controller;
  const _RecurringSheet({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final list = controller.state.recurring;
        final dueIds = controller.dueRecurringRules().map((r) => r.id).toSet();

        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('تراکنش‌های تکرارشونده',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    FilledButton.icon(
                      onPressed: () => _openAddDialog(context),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('جدید'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('تراکنش تکرارشونده‌ای ثبت نشده است.', textAlign: TextAlign.center),
                  )
                else
                  ...list.map((r) {
                    final due = dueIds.contains(r.id);
                    return Card(
                      child: ListTile(
                        title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${PersianFormat.formatMoney(r.amount)} · ${r.frequency.faLabel} (روز ${PersianFormat.toFaDigits(r.dayOfPeriod.toString())})',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (due)
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  showQuickAddSheet(
                                    context,
                                    controller,
                                    initialDirection: r.direction,
                                    initialAmount: r.amount,
                                    initialAccountId: r.accountId,
                                    initialDescription: r.title,
                                    recurringId: r.id,
                                  );
                                },
                                child: const Text('ثبت'),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: TarazColors.expense),
                              onPressed: () => controller.deleteRecurringRule(r.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openAddDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final dayCtrl = TextEditingController(text: '1');
    var dir = CategoryType.expense;
    var freq = RecurringFrequency.monthly;
    final cats = controller.state.categories.where((c) => !c.archived && c.type == dir).toList();
    var catId = cats.first.id;
    final accs = controller.state.accounts.where((a) => !a.archived).toList();
    String? accId = accs.firstOrNull?.id;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final curCats = controller.state.categories.where((c) => !c.archived && c.type == dir).toList();
          if (!curCats.any((c) => c.id == catId) && curCats.isNotEmpty) {
            catId = curCats.first.id;
          }
          return AlertDialog(
            title: const Text('تراکنش تکرارشونده جدید'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<CategoryType>(
                    segments: const [
                      ButtonSegment(value: CategoryType.expense, label: Text('هزینه')),
                      ButtonSegment(value: CategoryType.income, label: Text('درآمد')),
                    ],
                    selected: {dir},
                    onSelectionChanged: (s) => setS(() => dir = s.first),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان (مثلاً اینترنت، اجاره)')),
                  const SizedBox(height: 8),
                  TextField(
                    controller: amtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'مبلغ (تومان)'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: catId,
                    decoration: const InputDecoration(labelText: 'دسته‌بندی'),
                    items: curCats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (v) => setS(() => catId = v ?? catId),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<RecurringFrequency>(
                    value: freq,
                    decoration: const InputDecoration(labelText: 'دوره تکرار'),
                    items: RecurringFrequency.values
                        .map((f) => DropdownMenuItem(value: f, child: Text(f.faLabel)))
                        .toList(),
                    onChanged: (v) => setS(() => freq = v ?? freq),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: dayCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'روز سررسید (۱ تا ۳۱)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
              FilledButton(
                onPressed: () async {
                  final title = titleCtrl.text.trim();
                  final amt = PersianFormat.parseIntOrZero(amtCtrl.text);
                  final day = PersianFormat.parseIntOrZero(dayCtrl.text).clamp(1, 31);
                  if (title.isEmpty || amt <= 0) return;
                  await controller.saveRecurringRule(RecurringRule(
                    id: controller.generateId(),
                    direction: dir,
                    categoryId: catId,
                    amount: amt,
                    title: title,
                    accountId: accId,
                    frequency: freq,
                    dayOfPeriod: day,
                  ));
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('ذخیره'),
              ),
            ],
          );
        },
      ),
    );
    titleCtrl.dispose();
    amtCtrl.dispose();
    dayCtrl.dispose();
  }
}
