import 'package:flutter/material.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/accounting_engine.dart';
import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';

Future<void> showAccountsSheet(BuildContext context, TarazController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => AccountsSheet(controller: controller),
  );
}

class AccountsSheet extends StatelessWidget {
  final TarazController controller;
  const AccountsSheet({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final accs = controller.state.accounts;
        final txs = controller.state.transactions;
        final total = accs.fold<int>(0, (s, a) => s + AccountingEngine.accountBalance(a.id, txs));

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
                    const Text('حساب‌ها و دارایی‌ها',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    FilledButton.icon(
                      onPressed: () => _openAccountEditor(context, controller, null),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('حساب جدید'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: TarazColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('جمع موجودی همه حساب‌ها',
                          style: TextStyle(fontWeight: FontWeight.w700, color: TarazColors.primary)),
                      Text(PersianFormat.formatMoney(total),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800, color: TarazColors.primary)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (accs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('هنوز حسابی ثبت نشده است.', textAlign: TextAlign.center),
                  )
                else
                  ...accs.map((a) {
                    final bal = AccountingEngine.accountBalance(a.id, txs);
                    final color = TarazTheme.parseHexColor(a.colorHex);
                    final preset = DefaultCatalog.iranianInstitutions
                        .where((p) => p.name == a.institution)
                        .firstOrNull;
                    final badgeText = preset?.shortTag ??
                        (a.institution.isNotEmpty ? a.institution.substring(0, 1) : 'ح');

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    badgeText,
                                    style: const TextStyle(
                                        color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${a.displayName}${a.archived ? ' (بایگانی)' : ''}',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                      ),
                                      Text(
                                        '${a.kind.faLabel}${a.cardLast4.isNotEmpty ? ' · کارت ${PersianFormat.toFaDigits(a.cardLast4)}' : ''}',
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  PersianFormat.formatMoney(bal, compactUnit: true),
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: bal >= 0 ? TarazColors.income : TarazColors.expense,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              alignment: WrapAlignment.end,
                              children: [
                                ActionChip(
                                  label: Text(a.kind == AccountKind.investment ? 'ثبت ارزش روز' : 'اصلاح موجودی'),
                                  onPressed: () => _openBalanceCorrectionDialog(context, controller, a, bal),
                                ),
                                ActionChip(
                                  label: const Text('ویرایش'),
                                  onPressed: () => _openAccountEditor(context, controller, a),
                                ),
                                ActionChip(
                                  label: Text(a.archived ? 'فعال‌سازی' : 'بایگانی'),
                                  onPressed: () => controller.setAccountArchived(a.id, !a.archived),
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

  Future<void> _openBalanceCorrectionDialog(
    BuildContext context,
    TarazController controller,
    Account acc,
    int currentBal,
  ) async {
    final ctrl = TextEditingController(text: PersianFormat.formatNumber(currentBal));
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(acc.kind == AccountKind.investment ? 'به‌روزرسانی ارزش روز' : 'اصلاح موجودی فعلی'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('حساب: ${acc.displayName}\nموجودی فعلی در اپ: ${PersianFormat.formatMoney(currentBal)}'),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'موجودی واقعی جدید (تومان)'),
            ),
            const SizedBox(height: 8),
            const Text(
              'اختلاف با تاریخ امروز به‌عنوان تعدیل ثبت می‌شود و درآمد یا هزینه ماهانه را تغییر نمی‌دهد.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
            onPressed: () async {
              final target = PersianFormat.parseIntOrZero(ctrl.text);
              await controller.applyBalanceCorrection(
                acc.id,
                target,
                description: acc.kind == AccountKind.investment ? 'به‌روزرسانی ارزش دارایی' : 'اصلاح موجودی حساب',
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('ثبت'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _openAccountEditor(
    BuildContext context,
    TarazController controller,
    Account? editing,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _AccountEditorSheet(controller: controller, editing: editing),
    );
  }
}

class _AccountEditorSheet extends StatefulWidget {
  final TarazController controller;
  final Account? editing;
  const _AccountEditorSheet({required this.controller, this.editing});

  @override
  State<_AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends State<_AccountEditorSheet> {
  late String _institution;
  late AccountKind _kind;
  late String _colorHex;
  late TextEditingController _nameCtrl;
  late TextEditingController _last4Ctrl;
  late TextEditingController _accNoCtrl;
  late TextEditingController _initBalCtrl;
  late JalaliDate _openDate;

  static const List<String> _palette = <String>[
    '#1456A8',
    '#146C38',
    '#B42318',
    '#4A42B0',
    '#B5600A',
    '#00838F',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _institution = DefaultCatalog.iranianInstitutions.any((p) => p.name == e.institution)
          ? e.institution
          : 'سایر';
      _kind = e.kind;
      _colorHex = e.colorHex;
      _nameCtrl = TextEditingController(text: e.name.isEmpty && _institution == 'سایر' ? e.institution : e.name);
      _last4Ctrl = TextEditingController(text: e.cardLast4);
      _accNoCtrl = TextEditingController(text: e.accountNumberKey);
      final openTx = widget.controller.state.transactions
          .where((t) => t.id == e.openingTxId)
          .firstOrNull;
      final initAmt = openTx == null ? 0 : (openTx.isIncome ? openTx.amount : -openTx.amount);
      _initBalCtrl = TextEditingController(text: initAmt == 0 ? '' : PersianFormat.formatNumber(initAmt));
      _openDate = e.openingDate;
    } else {
      _institution = 'بلوبانک';
      _kind = AccountKind.bank;
      _colorHex = '#1456A8';
      _nameCtrl = TextEditingController();
      _last4Ctrl = TextEditingController();
      _accNoCtrl = TextEditingController();
      _initBalCtrl = TextEditingController();
      _openDate = JalaliDate.today();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _last4Ctrl.dispose();
    _accNoCtrl.dispose();
    _initBalCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final otherAccs = widget.controller.state.accounts
        .where((a) => !a.archived && a.id != widget.editing?.id)
        .toList();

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
              widget.editing == null ? 'حساب جدید' : 'ویرایش حساب',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _institution,
              decoration: const InputDecoration(labelText: 'بانک / موسسه'),
              items: DefaultCatalog.iranianInstitutions
                  .map((p) => DropdownMenuItem(value: p.name, child: Text(p.name)))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                final preset = DefaultCatalog.iranianInstitutions.where((p) => p.name == v).firstOrNull;
                setState(() {
                  _institution = v;
                  if (preset != null) {
                    _kind = preset.defaultKind;
                    _colorHex = preset.colorHex;
                  }
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<AccountKind>(
              value: _kind,
              decoration: const InputDecoration(labelText: 'نوع حساب'),
              items: AccountKind.values
                  .map((k) => DropdownMenuItem(value: k, child: Text(k.faLabel)))
                  .toList(),
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'عنوان دلخواه حساب (اختیاری)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _last4Ctrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: '۴ رقم آخر کارت',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _accNoCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'شماره حساب (اختیاری — برای تطبیق پیامک)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _initBalCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'موجودی اولیه (تومان)'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              children: _palette.map((hex) {
                final c = TarazTheme.parseHexColor(hex);
                final sel = hex == _colorHex;
                return GestureDetector(
                  onTap: () => setState(() => _colorHex = hex),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? Colors.black87 : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                final last4 = PersianFormat.toEnDigits(_last4Ctrl.text).replaceAll(RegExp(r'\D'), '');
                await widget.controller.upsertAccount(
                  id: widget.editing?.id,
                  institution: _institution,
                  name: _nameCtrl.text.trim(),
                  kind: _kind,
                  colorHex: _colorHex,
                  openingBalance: PersianFormat.parseIntOrZero(_initBalCtrl.text),
                  openingDate: _openDate,
                  cardLast4: last4,
                  accountNumberKey: PersianFormat.toEnDigits(_accNoCtrl.text),
                );
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('ذخیره حساب'),
            ),
            if (widget.editing != null && otherAccs.isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _confirmMerge(context, otherAccs),
                icon: const Icon(Icons.merge_type_rounded),
                label: const Text('ادغام در حساب دیگر'),
              ),
            ],
            if (widget.editing != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () async {
                  final deleted = await widget.controller.deleteEmptyAccount(widget.editing!.id);
                  if (!context.mounted) return;
                  if (deleted) {
                    Navigator.pop(context);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('حساب دارای تراکنش حذف نمی‌شود؛ از دکمه بایگانی استفاده کنید.')),
                    );
                  }
                },
                child: const Text('حذف حساب (فقط حساب بدون تراکنش)',
                    style: TextStyle(color: TarazColors.expense)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmMerge(BuildContext context, List<Account> targets) async {
    var targetId = targets.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('ادغام حساب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تمام تراکنش‌های این حساب به حساب مقصد منتقل و انتقال‌های بین این دو حساب حذف می‌شوند.'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: targetId,
                items: targets
                    .map((a) => DropdownMenuItem(value: a.id, child: Text(a.displayName)))
                    .toList(),
                onChanged: (v) => setS(() => targetId = v ?? targetId),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ادغام')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await widget.controller.mergeAccounts(widget.editing!.id, targetId);
      if (context.mounted) Navigator.pop(context);
    }
  }
}
