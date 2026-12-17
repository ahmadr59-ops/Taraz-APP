import 'package:flutter/material.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';

Future<void> showQuickAddSheet(
  BuildContext context,
  TarazController controller, {
  TransactionRecord? editing,
  CategoryType? initialDirection,
  int? initialAmount,
  String? initialAccountId,
  String? initialDescription,
  JalaliDate? initialDate,
  String? recurringId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => QuickAddSheet(
      controller: controller,
      editing: editing,
      initialDirection: initialDirection,
      initialAmount: initialAmount,
      initialAccountId: initialAccountId,
      initialDescription: initialDescription,
      initialDate: initialDate,
      recurringId: recurringId,
    ),
  );
}

class QuickAddSheet extends StatefulWidget {
  final TarazController controller;
  final TransactionRecord? editing;
  final CategoryType? initialDirection;
  final int? initialAmount;
  final String? initialAccountId;
  final String? initialDescription;
  final JalaliDate? initialDate;
  final String? recurringId;

  const QuickAddSheet({
    super.key,
    required this.controller,
    this.editing,
    this.initialDirection,
    this.initialAmount,
    this.initialAccountId,
    this.initialDescription,
    this.initialDate,
    this.recurringId,
  });

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  late String _mode; // expense | income | transfer
  late TextEditingController _amtCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _feeCtrl;
  String? _selectedCatId;
  String? _selectedAccountId;
  String? _fromAccountId;
  String? _toAccountId;
  late JalaliDate _date;
  ExpenseUse _expenseUse = ExpenseUse.current;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    final activeAccs = widget.controller.state.accounts.where((a) => !a.archived).toList();
    final defAcc = widget.initialAccountId ??
        widget.controller.state.settings.defaultAccountId ??
        (activeAccs.isNotEmpty ? activeAccs.first.id : null);

    if (e != null) {
      _mode = e.isTransfer ? 'transfer' : (e.isIncome ? 'income' : 'expense');
      _amtCtrl = TextEditingController(text: PersianFormat.formatNumber(e.amount));
      _descCtrl = TextEditingController(text: e.description);
      _feeCtrl = TextEditingController();
      _selectedCatId = e.categoryId;
      _selectedAccountId = e.accountId ?? defAcc;
      _date = e.date;
      _expenseUse = e.expenseUse;
      if (e.isTransfer) {
        final pair = widget.controller.state.transactions
            .where((t) => t.transferId == e.transferId && t.id != e.id)
            .firstOrNull;
        _fromAccountId = e.isExpense ? e.accountId : pair?.accountId;
        _toAccountId = e.isIncome ? e.accountId : pair?.accountId;
      } else {
        _fromAccountId = activeAccs.isNotEmpty ? activeAccs.first.id : null;
        _toAccountId = activeAccs.length > 1 ? activeAccs[1].id : null;
      }
    } else {
      _mode = widget.initialDirection == CategoryType.income ? 'income' : 'expense';
      _amtCtrl = TextEditingController(
        text: widget.initialAmount != null && widget.initialAmount! > 0
            ? PersianFormat.formatNumber(widget.initialAmount!)
            : '',
      );
      _descCtrl = TextEditingController(text: widget.initialDescription ?? '');
      _feeCtrl = TextEditingController();
      _selectedAccountId = defAcc;
      _fromAccountId = defAcc;
      _toAccountId = activeAccs.where((a) => a.id != defAcc).firstOrNull?.id;
      _date = widget.initialDate ?? JalaliDate.today();
      final cats = _catsForMode();
      _selectedCatId = cats.isNotEmpty ? cats.first.id : null;
    }
  }

  List<Category> _catsForMode() {
    final tp = _mode == 'income' ? CategoryType.income : CategoryType.expense;
    return widget.controller.state.categories
        .where((c) => !c.archived && c.type == tp)
        .toList();
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _descCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  void _scaleLast(int factor) {
    final next = AmountExpressionEvaluator.scaleLastTerm(_amtCtrl.text, factor);
    if (next != null) {
      setState(() {
        _amtCtrl.text = next;
        _error = null;
      });
    }
  }

  void _appendOp(String op) {
    final next = AmountExpressionEvaluator.appendOperator(_amtCtrl.text, op);
    if (next != null) {
      setState(() {
        _amtCtrl.text = next;
        _error = null;
      });
    }
  }

  void _commitExpr() {
    final val = AmountExpressionEvaluator.evaluate(_amtCtrl.text, allowTrailingOperator: true);
    if (val != null) {
      setState(() {
        _amtCtrl.text = PersianFormat.formatNumber(val);
        _error = null;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDialog<JalaliDate>(
      context: context,
      builder: (ctx) => _JalaliDatePickerDialog(initial: _date),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _save() async {
    final amount = AmountExpressionEvaluator.evaluate(_amtCtrl.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'مبلغ معتبر وارد کنید');
      return;
    }

    if (_mode == 'transfer') {
      if (_fromAccountId == null || _toAccountId == null || _fromAccountId == _toAccountId) {
        setState(() => _error = 'دو حساب متفاوت مبدأ و مقصد را انتخاب کنید');
        return;
      }
      final fee = PersianFormat.parseIntOrZero(_feeCtrl.text);
      await widget.controller.saveTransfer(
        existingTransferId: widget.editing?.transferId,
        fromAccountId: _fromAccountId!,
        toAccountId: _toAccountId!,
        amount: amount,
        date: _date,
        note: _descCtrl.text,
        feeAmount: fee > 0 ? fee : 0,
      );
      if (mounted) Navigator.pop(context);
      return;
    }

    if (_selectedCatId == null) {
      setState(() => _error = 'دسته‌بندی را انتخاب کنید');
      return;
    }

    await widget.controller.addOrUpdateTransaction(
      id: widget.editing?.id,
      direction: _mode == 'income' ? CategoryType.income : CategoryType.expense,
      categoryId: _selectedCatId!,
      amount: amount,
      description: _descCtrl.text,
      date: _date,
      accountId: _selectedAccountId,
      expenseUse: _expenseUse,
      recurringId: widget.recurringId,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final activeAccs = widget.controller.state.accounts.where((a) => !a.archived).toList();
    final cats = _catsForMode();
    final evalVal = AmountExpressionEvaluator.evaluate(_amtCtrl.text, allowTrailingOperator: true);
    final wordsText = evalVal != null
        ? '${AmountExpressionEvaluator.hasOperator(_amtCtrl.text) ? '= ${PersianFormat.formatNumber(evalVal)} · ' : ''}${PersianFormat.amountToWordsFa(evalVal)} تومان'
        : 'تومان';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('هزینه'), icon: Icon(Icons.arrow_downward)),
                ButtonSegment(value: 'income', label: Text('درآمد'), icon: Icon(Icons.arrow_upward)),
                ButtonSegment(value: 'transfer', label: Text('انتقال'), icon: Icon(Icons.swap_horiz)),
              ],
              selected: {_mode},
              onSelectionChanged: widget.editing != null
                  ? null
                  : (s) {
                      setState(() {
                        _mode = s.first;
                        final list = _catsForMode();
                        _selectedCatId = list.isNotEmpty ? list.first.id : null;
                      });
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amtCtrl,
              autofocus: widget.editing == null && widget.initialAmount == null,
              keyboardType: TextInputType.text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(
                hintText: '۰',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
              onChanged: (v) {
                final formatted = AmountExpressionEvaluator.formatExpr(v);
                if (formatted != v) {
                  _amtCtrl.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(offset: formatted.length),
                  );
                }
                setState(() => _error = null);
              },
            ),
            Text(
              wordsText,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.outline),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ActionChip(label: const Text('هزار (۰۰۰)'), onPressed: () => _scaleLast(1000)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: ActionChip(label: const Text('میلیون'), onPressed: () => _scaleLast(1000000)),
                ),
                const SizedBox(width: 6),
                ActionChip(label: const Text('+'), onPressed: () => _appendOp('+')),
                const SizedBox(width: 6),
                ActionChip(label: const Text('−'), onPressed: () => _appendOp('-')),
                const SizedBox(width: 6),
                ActionChip(label: const Text('='), onPressed: _commitExpr),
              ],
            ),
            const SizedBox(height: 12),
            if (_mode != 'transfer') ...[
              const Text('دسته‌بندی', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: cats.map((c) {
                  final sel = c.id == _selectedCatId;
                  return ChoiceChip(
                    avatar: Icon(TarazIcons.forKey(c.iconKey), size: 16),
                    label: Text(c.name, style: const TextStyle(fontSize: 12.5)),
                    selected: sel,
                    onSelected: (_) => setState(() => _selectedCatId = c.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              if (activeAccs.isNotEmpty)
                DropdownButtonFormField<String?>(
                  value: activeAccs.any((a) => a.id == _selectedAccountId) ? _selectedAccountId : null,
                  decoration: const InputDecoration(labelText: 'حساب'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('بدون حساب')),
                    ...activeAccs.map(
                      (a) => DropdownMenuItem<String?>(value: a.id, child: Text(a.displayName)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _selectedAccountId = v),
                ),
              if (_mode == 'expense') ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<ExpenseUse>(
                  value: _expenseUse,
                  decoration: const InputDecoration(labelText: 'نوع مصرف'),
                  items: ExpenseUse.values
                      .map((u) => DropdownMenuItem(value: u, child: Text(u.faLabel)))
                      .toList(),
                  onChanged: (v) => setState(() => _expenseUse = v ?? ExpenseUse.current),
                ),
              ],
            ] else ...[
              DropdownButtonFormField<String>(
                value: activeAccs.any((a) => a.id == _fromAccountId) ? _fromAccountId : null,
                decoration: const InputDecoration(labelText: 'از حساب'),
                items: activeAccs
                    .map((a) => DropdownMenuItem(value: a.id, child: Text(a.displayName)))
                    .toList(),
                onChanged: (v) => setState(() => _fromAccountId = v),
              ),
              const SizedBox(height: 8),
              Center(
                child: IconButton.outlined(
                  onPressed: () {
                    setState(() {
                      final tmp = _fromAccountId;
                      _fromAccountId = _toAccountId;
                      _toAccountId = tmp;
                    });
                  },
                  icon: const Icon(Icons.swap_vert_rounded),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: activeAccs.any((a) => a.id == _toAccountId) ? _toAccountId : null,
                decoration: const InputDecoration(labelText: 'به حساب'),
                items: activeAccs
                    .map((a) => DropdownMenuItem(value: a.id, child: Text(a.displayName)))
                    .toList(),
                onChanged: (v) => setState(() => _toAccountId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _feeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'کارمزد انتقال (اختیاری - تومان)'),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'توضیحات (می‌توانید از #برچسب استفاده کنید)',
                hintText: 'مثلاً خرید #سفر_شمال',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text('تاریخ: ${_date.formatNumeric()}'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => setState(() => _date = JalaliDate.today()),
                  child: const Text('امروز'),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: TarazColors.expense, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _save,
                child: Text(widget.editing != null ? 'ذخیره تغییرات' : 'ثبت'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JalaliDatePickerDialog extends StatefulWidget {
  final JalaliDate initial;
  const _JalaliDatePickerDialog({required this.initial});

  @override
  State<_JalaliDatePickerDialog> createState() => _JalaliDatePickerDialogState();
}

class _JalaliDatePickerDialogState extends State<_JalaliDatePickerDialog> {
  late int _y;
  late int _m;
  late int _d;

  @override
  void initState() {
    super.initState();
    _y = widget.initial.year;
    _m = widget.initial.month;
    _d = widget.initial.day;
  }

  @override
  Widget build(BuildContext context) {
    final maxD = JalaliDate.maxDayOfMonth(_y, _m);
    if (_d > maxD) _d = maxD;
    final curYear = JalaliDate.today().year;

    return AlertDialog(
      title: const Text('انتخاب تاریخ شمسی'),
      content: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<int>(
              value: _d,
              decoration: const InputDecoration(labelText: 'روز'),
              items: List.generate(maxD, (i) => i + 1)
                  .map((d) => DropdownMenuItem(value: d, child: Text(PersianFormat.toFaDigits(d.toString()))))
                  .toList(),
              onChanged: (v) => setState(() => _d = v ?? _d),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<int>(
              value: _m,
              decoration: const InputDecoration(labelText: 'ماه'),
              items: List.generate(12, (i) => i + 1)
                  .map((m) => DropdownMenuItem(value: m, child: Text(JalaliDate.monthNames[m - 1])))
                  .toList(),
              onChanged: (v) => setState(() => _m = v ?? _m),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<int>(
              value: _y,
              decoration: const InputDecoration(labelText: 'سال'),
              items: List.generate(12, (i) => curYear - 5 + i)
                  .map((y) => DropdownMenuItem(value: y, child: Text(PersianFormat.toFaDigits(y.toString()))))
                  .toList(),
              onChanged: (v) => setState(() => _y = v ?? _y),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
        FilledButton(
          onPressed: () => Navigator.pop(context, JalaliDate(_y, _m, _d)),
          child: const Text('تایید'),
        ),
      ],
    );
  }
}
