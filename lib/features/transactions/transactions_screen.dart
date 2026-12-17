import 'package:flutter/material.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/accounting_engine.dart';
import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';
import 'quick_add_sheet.dart';

class TransactionsScreen extends StatefulWidget {
  final TarazController controller;
  const TransactionsScreen({super.key, required this.controller});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _search = '';
  String _typeFilter = 'all'; // all | expense | income | transfer
  String? _accountFilter;
  String? _tagFilter;

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final allTags = <String>{};
    for (final t in state.transactions) {
      allTags.addAll(t.hashtags);
    }

    var txs = state.transactions
        .where((t) => !t.isOpening && t.nature != TransactionNature.revaluation)
        .toList();

    if (_typeFilter == 'income') {
      txs = txs.where((t) => t.isIncome && (_accountFilter != null || AccountingEngine.isPnL(t))).toList();
    } else if (_typeFilter == 'expense') {
      txs = txs.where((t) => t.isExpense && (_accountFilter != null || AccountingEngine.isPnL(t))).toList();
    } else if (_typeFilter == 'transfer') {
      txs = txs.where((t) => t.isTransfer).toList();
    }

    if (_accountFilter != null) {
      txs = txs.where((t) => t.accountId == _accountFilter).toList();
    } else {
      // Unify paired transfers into single row across all-account view
      txs = txs
          .where((t) =>
              !(t.isTransfer && t.isIncome && AccountingEngine.findTransferPair(t, state.transactions) != null))
          .toList();
    }

    if (_tagFilter != null) {
      txs = txs.where((t) => t.hashtags.contains(_tagFilter)).toList();
    }

    if (_search.trim().isNotEmpty) {
      final q = PersianFormat.normalizeText(_search);
      final catMap = {for (final c in state.categories) c.id: c.name};
      final accMap = {for (final a in state.accounts) a.id: a.displayName};
      txs = txs.where((t) {
        final hay = PersianFormat.normalizeText(
          '${t.description} ${catMap[t.categoryId] ?? ''} ${accMap[t.accountId] ?? ''} ${t.amount}',
        );
        return hay.contains(q);
      }).toList();
    }

    txs.sort((a, b) {
      final c = b.date.compareTo(a.date);
      return c != 0 ? c : b.createdAtMs.compareTo(a.createdAtMs);
    });

    // Group by day
    final grouped = <JalaliDate, List<TransactionRecord>>{};
    for (final t in txs) {
      grouped.putIfAbsent(t.date, () => <TransactionRecord>[]).add(t);
    }
    final days = grouped.keys.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('تراکنش‌ها')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'جستجو در توضیح، دسته، مبلغ یا حساب...',
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                for (final (k, lbl) in const [
                  ('all', 'همه'),
                  ('expense', 'هزینه'),
                  ('income', 'درآمد'),
                  ('transfer', 'انتقال'),
                ]) ...[
                  ChoiceChip(
                    label: Text(lbl),
                    selected: _typeFilter == k,
                    onSelected: (_) => setState(() => _typeFilter = k),
                  ),
                  const SizedBox(width: 6),
                ],
                if (state.accounts.isNotEmpty)
                  PopupMenuButton<String?>(
                    initialValue: _accountFilter,
                    onSelected: (v) => setState(() => _accountFilter = v),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem<String?>(value: null, child: Text('همه حساب‌ها')),
                      ...state.accounts.map(
                        (a) => PopupMenuItem<String?>(value: a.id, child: Text(a.displayName)),
                      ),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.account_balance_outlined, size: 16),
                      label: Text(_accountFilter == null
                          ? 'حساب: همه'
                          : state.accounts.where((a) => a.id == _accountFilter).firstOrNull?.displayName ?? 'حساب'),
                    ),
                  ),
                if (allTags.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  PopupMenuButton<String?>(
                    initialValue: _tagFilter,
                    onSelected: (v) => setState(() => _tagFilter = v),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem<String?>(value: null, child: Text('همه برچسب‌ها')),
                      ...allTags.map((tg) => PopupMenuItem<String?>(value: tg, child: Text('#$tg'))),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.tag_rounded, size: 16),
                      label: Text(_tagFilter == null ? 'برچسب' : '#$_tagFilter'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: days.isEmpty
                ? const Center(child: Text('تراکنشی با این فیلتر پیدا نشد.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 100),
                    itemCount: days.length,
                    itemBuilder: (context, idx) {
                      final day = days[idx];
                      final list = grouped[day]!;
                      final net = list.fold<int>(0, (s, t) {
                        if (_accountFilter == null && !AccountingEngine.isPnL(t)) return s;
                        return s + (t.isIncome ? t.amount : -t.amount);
                      });
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(day.formatFull(),
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.grey)),
                                if (net != 0)
                                  Text(
                                    '${net > 0 ? '+' : '−'}${PersianFormat.formatNumber(net.abs())} ت',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: net > 0 ? TarazColors.income : TarazColors.expense,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Card(
                            child: Column(
                              children: list
                                  .map((tx) => TransactionListTile(controller: widget.controller, tx: tx))
                                  .toList(),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class TransactionListTile extends StatelessWidget {
  final TarazController controller;
  final TransactionRecord tx;
  const TransactionListTile({super.key, required this.controller, required this.tx});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final cat = state.categories.where((c) => c.id == tx.categoryId).firstOrNull;
    final acc = tx.accountId == null
        ? null
        : state.accounts.where((a) => a.id == tx.accountId).firstOrNull;

    String title;
    IconData icon;
    Color iconBg;
    if (tx.isTransfer) {
      final pair = AccountingEngine.findTransferPair(tx, state.transactions);
      final other = pair == null
          ? null
          : state.accounts.where((a) => a.id == pair.accountId).firstOrNull;
      title = pair == null
          ? (tx.description.isEmpty ? 'انتقال' : tx.description)
          : tx.isExpense
              ? 'انتقال: ${acc?.displayName ?? '؟'} ← ${other?.displayName ?? '؟'}'
              : 'انتقال: ${other?.displayName ?? '؟'} ← ${acc?.displayName ?? '؟'}';
      icon = Icons.swap_horiz_rounded;
      iconBg = const Color(0xFF546E7A);
    } else if (tx.nature != TransactionNature.operating) {
      title = tx.description.isNotEmpty
          ? tx.description
          : (DefaultCatalog.systemCategoryLabels[tx.categoryId] ?? 'ثبت سیستمی');
      icon = Icons.account_balance_outlined;
      iconBg = const Color(0xFF8C6A3F);
    } else {
      title = cat?.name ?? 'سایر';
      icon = TarazIcons.forKey(cat?.iconKey ?? 'more');
      iconBg = TarazTheme.parseHexColor(cat?.colorHex ?? '#1456A8');
    }

    final amtColor = !AccountingEngine.isPnL(tx)
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : tx.isIncome
            ? TarazColors.income
            : TarazColors.expense;

    return ListTile(
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      subtitle: Text(
        '${tx.description.isNotEmpty && !tx.isTransfer ? '${tx.description} · ' : ''}${tx.date.formatNumeric()}${acc != null ? ' · ${acc.displayName}' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5),
      ),
      trailing: Text(
        '${tx.isTransfer ? '' : (tx.isIncome ? '+' : '−')}${PersianFormat.formatMoney(tx.amount, compactUnit: true)}',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: amtColor),
      ),
      onTap: () => _showDetailSheet(context),
    );
  }

  Future<void> _showDetailSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('جزئیات تراکنش', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            _detailRow('مبلغ', PersianFormat.formatMoney(tx.amount)),
            _detailRow('تاریخ', tx.date.formatFull()),
            _detailRow('ماهیت', tx.isPnL ? (tx.isIncome ? 'درآمد عملیاتی' : 'هزینه عملیاتی') : tx.nature.wire),
            if (tx.description.isNotEmpty) _detailRow('توضیح', tx.description),
            if (tx.smsRaw != null && tx.smsRaw!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TarazColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('متن پیامک منبع:\n${tx.smsRaw}', style: const TextStyle(fontSize: 12)),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                if (tx.isPnL || tx.isTransfer)
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showQuickAddSheet(context, controller, editing: tx);
                      },
                      child: const Text('ویرایش'),
                    ),
                  ),
                if (tx.isPnL || tx.isTransfer) const SizedBox(width: 8),
                if (tx.isPnL)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showQuickAddSheet(
                          context,
                          controller,
                          initialDirection: tx.direction,
                          initialAmount: tx.amount,
                          initialAccountId: tx.accountId,
                          initialDescription: tx.description,
                        );
                      },
                      child: const Text('تکرار با امروز'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                await controller.deleteTransaction(tx);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('حذف تراکنش', style: TextStyle(color: TarazColors.expense)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            Flexible(
              child: Text(v, textAlign: TextAlign.left, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ],
        ),
      );
}
