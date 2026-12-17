import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/accounting_engine.dart';
import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';
import '../more/budgets_loans_recurring_sheets.dart';

class ReportsScreen extends StatefulWidget {
  final TarazController controller;
  const ReportsScreen({super.key, required this.controller});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  CategoryType _catType = CategoryType.expense;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final y = ctrl.selectedYear;
    final m = ctrl.selectedMonth;
    final today = JalaliDate.today();

    return Scaffold(
      appBar: AppBar(
        title: const Text('گزارش‌های مالی'),
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amberAccent,
          tabs: const [
            Tab(text: 'خلاصه ماه'),
            Tab(text: 'روند ۶ماهه'),
            Tab(text: 'بودجه و اقساط'),
            Tab(text: 'سالانه و خروجی'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filledTonal(
                  onPressed: () {
                    final prev = JalaliDate(y, m, 1).addMonths(-1);
                    ctrl.setSelectedPeriod(prev.year, prev.month);
                  },
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  JalaliDate(y, m, 1).formatMonthYear(),
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                IconButton.filledTonal(
                  onPressed: () {
                    final next = JalaliDate(y, m, 1).addMonths(1);
                    ctrl.setSelectedPeriod(next.year, next.month);
                  },
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildMonthSummaryTab(context, ctrl, y, m, today),
                _buildTrendTab(context, ctrl, y, m),
                _buildBudgetLoanTab(context, ctrl, y, m, today),
                _buildAnnualExportTab(context, ctrl, y),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSummaryTab(
    BuildContext context,
    TarazController ctrl,
    int y,
    int m,
    JalaliDate today,
  ) {
    final rows = ctrl.state.transactions.where((t) {
      if (t.date.year != y || t.date.month != m) return false;
      return AccountingEngine.isRecordedUpTo(t, today);
    }).toList();
    final tot = AccountingEngine.periodTotals(rows);

    final byCat = <String, int>{};
    for (final t in rows) {
      if (!AccountingEngine.isPnL(t) || t.direction != _catType) continue;
      byCat[t.categoryId] = (byCat[t.categoryId] ?? 0) + t.amount;
    }
    final sortedCats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final catSum = sortedCats.fold<int>(0, (s, e) => s + e.value);

    // Hashtags summary
    final tagTotals = <String, ({int exp, int inc, int count})>{};
    for (final t in rows) {
      if (!AccountingEngine.isPnL(t)) continue;
      for (final tag in t.hashtags) {
        final cur = tagTotals[tag] ?? (exp: 0, inc: 0, count: 0);
        tagTotals[tag] = (
          exp: cur.exp + (t.isExpense ? t.amount : 0),
          inc: cur.inc + (t.isIncome ? t.amount : 0),
          count: cur.count + 1,
        );
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _kpiRow('درآمد عملیاتی ماه', tot.income, TarazColors.income),
                const Divider(),
                _kpiRow('هزینه عملیاتی ماه', tot.expense, TarazColors.expense),
                const Divider(),
                _kpiRow(
                  tot.net >= 0 ? 'مازاد ماه' : 'کسری ماه',
                  tot.net.abs(),
                  tot.net >= 0 ? TarazColors.income : TarazColors.expense,
                  prefix: tot.net >= 0 ? '+' : '−',
                ),
                if (tot.durableExpense > 0) ...[
                  const Divider(),
                  _kpiRow('از این هزینه: خرید بادوام', tot.durableExpense, TarazColors.warning),
                ],
                if (tot.unsplitInstallments > 0) ...[
                  const Divider(),
                  _kpiRow('اقساط بدون تفکیک اصل/سود', tot.unsplitInstallments, Colors.brown),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_catType == CategoryType.expense ? 'تفکیک هزینه‌ها' : 'منابع درآمد',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    SegmentedButton<CategoryType>(
                      segments: const [
                        ButtonSegment(value: CategoryType.expense, label: Text('هزینه')),
                        ButtonSegment(value: CategoryType.income, label: Text('درآمد')),
                      ],
                      selected: {_catType},
                      onSelectionChanged: (s) => setState(() => _catType = s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (sortedCats.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('ثبتی در این ماه وجود ندارد.', textAlign: TextAlign.center),
                  )
                else
                  ...sortedCats.map((e) {
                    final cat = ctrl.state.categories.where((c) => c.id == e.key).firstOrNull;
                    final share = catSum > 0 ? (e.value / catSum) : 0.0;
                    final col = TarazTheme.parseHexColor(cat?.colorHex ?? '#1456A8');
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(cat?.name ?? e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                '${PersianFormat.formatMoney(e.value, compactUnit: true)} (${PersianFormat.toFaDigits((share * 100).round().toString())}٪)',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          LinearProgressIndicator(
                            value: share,
                            color: col,
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        if (tagTotals.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('رویدادها و برچسب‌ها (#تگ)',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ...tagTotals.entries.map((e) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('#${e.key}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${PersianFormat.toFaDigits(e.value.count.toString())} تراکنش'),
                        trailing: Text(
                          e.value.exp > 0
                              ? PersianFormat.formatMoney(e.value.exp, compactUnit: true)
                              : PersianFormat.formatMoney(e.value.inc, compactUnit: true),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      )),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTrendTab(BuildContext context, TarazController ctrl, int y, int m) {
    final anchor = JalaliDate(y, m, 1);
    final points = <({JalaliDate month, int income, int expense, int assets})>[];
    for (var k = 5; k >= 0; k--) {
      final p = anchor.addMonths(-k);
      final rows = ctrl.state.transactions
          .where((t) => t.date.year == p.year && t.date.month == p.month)
          .toList();
      final tot = AccountingEngine.periodTotals(rows);
      final assets = AccountingEngine.assetsTotalAtMonth(
        p.year,
        p.month,
        ctrl.state.accounts,
        ctrl.state.transactions,
      );
      points.add((month: p, income: tot.income, expense: tot.expense, assets: assets));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('روند ۶ماهه درآمد و هزینه (راست به چپ: قدیم ← جدید)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 190,
                  child: CustomPaint(
                    painter: _RtlBarChartPainter(points: points),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: points
                      .map((p) => Expanded(
                            child: Text(
                              p.month.shortMonthName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('روند ۶ماهه کل موجودی حساب‌ها',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                ...points.reversed.map((p) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(p.month.formatMonthYear(), style: const TextStyle(fontSize: 13)),
                          Text(PersianFormat.formatMoney(p.assets),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBudgetLoanTab(
    BuildContext context,
    TarazController ctrl,
    int y,
    int m,
    JalaliDate today,
  ) {
    final budgets = ctrl.budgetsForPeriod(y, m);
    final monthTxs = ctrl.state.transactions
        .where((t) => t.date.year == y && t.date.month == m && AccountingEngine.isRecordedUpTo(t, today))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('بودجه ماه انتخاب‌شده',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    TextButton(
                      onPressed: () => showBudgetManagerSheet(context, ctrl),
                      child: const Text('تنظیم / ویرایش'),
                    ),
                  ],
                ),
                if (budgets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('برای این ماه بودجه‌ای تعریف نشده است.'),
                  )
                else
                  ...budgets.entries.map((e) {
                    final cat = ctrl.state.categories.where((c) => c.id == e.key).firstOrNull;
                    final spent = monthTxs
                        .where((t) => AccountingEngine.isPnL(t) && t.isExpense && t.categoryId == e.key)
                        .fold<int>(0, (s, t) => s + t.amount);
                    final pace = AccountingEngine.computeBudgetPace(
                      spent: spent,
                      cap: e.value,
                      today: today,
                      year: y,
                      month: m,
                    );
                    final col = pace?.state == BudgetPaceState.over
                        ? TarazColors.expense
                        : pace?.state == BudgetPaceState.fast
                            ? TarazColors.warning
                            : TarazColors.income;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(cat?.name ?? e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${PersianFormat.formatNumber(spent)} / ${PersianFormat.formatNumber(e.value)} ت',
                                  style: TextStyle(color: col, fontWeight: FontWeight.w800, fontSize: 12.5)),
                            ],
                          ),
                          const SizedBox(height: 5),
                          LinearProgressIndicator(
                            value: (spent / (e.value > 0 ? e.value : 1)).clamp(0.0, 1.0),
                            color: col,
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          if (pace != null)
                            Text(pace.state.faLabel, style: TextStyle(fontSize: 11.5, color: col)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.event_note_outlined, color: TarazColors.primary),
            title: const Text('مدیریت وام‌ها و اقساط', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${PersianFormat.toFaDigits(ctrl.state.loans.length.toString())} مورد ثبت‌شده'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLoansSheet(context, ctrl),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnualExportTab(BuildContext context, TarazController ctrl, int y) {
    final yearRows = ctrl.state.transactions.where((t) => t.date.year == y).toList();
    final tot = AccountingEngine.periodTotals(yearRows);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('خلاصه سال ${PersianFormat.toFaDigits(y.toString())}',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                _kpiRow('جمع درآمد سال', tot.income, TarazColors.income),
                const Divider(),
                _kpiRow('جمع هزینه سال', tot.expense, TarazColors.expense),
                const Divider(),
                _kpiRow(
                  'مازاد / کسری سال',
                  tot.net.abs(),
                  tot.net >= 0 ? TarazColors.income : TarazColors.expense,
                  prefix: tot.net >= 0 ? '+' : '−',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            final csv = ctrl.exportCsv();
            final bytes = Uint8List.fromList(utf8.encode(csv));
            await Share.shareXFiles(
              [XFile.fromData(bytes, mimeType: 'text/csv', name: 'taraz_transactions.csv')],
              subject: 'خروجی اکسل / CSV تراز',
            );
          },
          icon: const Icon(Icons.table_view_outlined),
          label: const Text('خروجی CSV از همه تراکنش‌ها (سازگار با اکسل)'),
        ),
      ],
    );
  }

  Widget _kpiRow(String label, int amount, Color color, {String prefix = ''}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13.5)),
            Text(
              '$prefix${PersianFormat.formatMoney(amount)}',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: color),
            ),
          ],
        ),
      );
}

class _RtlBarChartPainter extends CustomPainter {
  final List<({JalaliDate month, int income, int expense, int assets})> points;
  const _RtlBarChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = points.fold<int>(1, (m, p) => max(m, max(p.income, p.expense)));
    final colW = size.width / max(1, points.length);
    final incPaint = Paint()..color = TarazColors.income;
    final expPaint = Paint()..color = TarazColors.expense;
    final axisPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.35)
      ..strokeWidth = 1;

    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), axisPaint);

    // RTL: points[0] (oldest) on right, points[5] (newest) on left
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final slotLeft = i * colW;
      final barW = min(14.0, colW * 0.28);
      final center = slotLeft + colW / 2;

      final incH = (p.income / maxVal) * (size.height - 12);
      final expH = (p.expense / maxVal) * (size.height - 12);

      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(center - barW - 2, size.height - incH, barW, incH),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        incPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(center + 2, size.height - expH, barW, expH),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        expPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RtlBarChartPainter oldDelegate) => oldDelegate.points != points;
}
