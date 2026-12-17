import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/domain/accounting_engine.dart';
import '../../core/domain/models.dart';
import '../../core/sms/auto_book_engine.dart';
import '../../core/sms/bank_sms_parser.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';

Future<void> showSmsHubSheet(BuildContext context, TarazController controller, {String? initialPaste}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => SmsHubSheet(controller: controller, initialPaste: initialPaste),
  );
}

Future<void> showSmsReviewQueueSheet(BuildContext context, TarazController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => SmsReviewQueueSheet(controller: controller),
  );
}

class SmsHubSheet extends StatefulWidget {
  final TarazController controller;
  final String? initialPaste;
  const SmsHubSheet({super.key, required this.controller, this.initialPaste});

  @override
  State<SmsHubSheet> createState() => _SmsHubSheetState();
}

class _SmsHubSheetState extends State<SmsHubSheet> {
  late final TextEditingController _pasteCtrl;
  bool _busy = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _pasteCtrl = TextEditingController(text: widget.initialPaste ?? '');
  }

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() => _pasteCtrl.text = data.text!.trim());
    }
  }

  Future<void> _processPastedText() async {
    final raw = _pasteCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() => _busy = true);
    final items = BankSmsParser.splitBatchText(raw, channel: 'manual_paste');
    final res = await widget.controller.ingestRawMessages(items);
    if (!mounted) return;
    _pasteCtrl.clear();
    setState(() {
      _busy = false;
      _statusMsg = 'ثبت خودکار: ${PersianFormat.toFaDigits(res.autoBookedCount.toString())} · '
          'ارسال به صندوق بررسی: ${PersianFormat.toFaDigits(res.queuedForReviewCount.toString())} · '
          'تکراری/رمز: ${PersianFormat.toFaDigits((res.duplicateSkippedCount + res.otpSkippedCount).toString())}';
    });
    if (res.queuedForReviewCount > 0 && mounted) {
      await showSmsReviewQueueSheet(context, widget.controller);
    }
  }

  Future<void> _importTxtFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final Uint8List? bytes = picked.files.first.bytes;
    if (bytes == null) return;
    final content = utf8.decode(bytes, allowMalformed: true);
    final items = BankSmsParser.splitBatchText(content, channel: 'manual_paste');
    final res = await widget.controller.ingestRawMessages(items);
    if (!mounted) return;
    setState(() {
      _statusMsg = 'فایل بررسی شد — خودکار: ${PersianFormat.toFaDigits(res.autoBookedCount.toString())} · '
          'در صف بررسی: ${PersianFormat.toFaDigits(res.queuedForReviewCount.toString())}';
    });
  }

  Future<void> _scanHistory(int days) async {
    setState(() => _busy = true);
    final granted = widget.controller.smsPermission.granted
        ? true
        : await widget.controller.nativeBridge.requestSmsPermissions();
    await widget.controller.refreshNativeCapabilities();
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _busy = false;
        _statusMsg = 'مجوز پیامک داده نشد. در اندروید ۱۳+ از تنظیمات برنامه «Allow restricted settings» را فعال کنید.';
      });
      return;
    }
    final res = await widget.controller.scanHistoricalSms(daysBack: days);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusMsg = 'اسکن ${PersianFormat.toFaDigits(days.toString())} روز اخیر: '
          '${PersianFormat.toFaDigits(res.autoBookedCount.toString())} خودکار، '
          '${PersianFormat.toFaDigits(res.queuedForReviewCount.toString())} در صف بررسی.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final flavor = ctrl.flavorInfo;
        final smsPerm = ctrl.smsPermission;
        final queueLen = ctrl.state.smsQueue.length;

        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('اتوماسیون پیامک و اعلان بانکی',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (queueLen > 0)
                  Card(
                    color: TarazColors.primarySoft,
                    child: ListTile(
                      leading: const Icon(Icons.mark_email_unread_outlined, color: TarazColors.primary),
                      title: Text(
                        '${PersianFormat.toFaDigits(queueLen.toString())} پیامک منتظر بررسی',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: TarazColors.primary),
                      ),
                      trailing: FilledButton(
                        onPressed: () => showSmsReviewQueueSheet(context, ctrl),
                        child: const Text('بررسی'),
                      ),
                    ),
                  ),
                if (ctrl.nativeBridge.isAndroid) ...[
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (flavor.directSmsSupported) ...[
                            Row(
                              children: [
                                Icon(
                                  smsPerm.granted ? Icons.check_circle : Icons.sms_outlined,
                                  color: smsPerm.granted ? TarazColors.income : TarazColors.warning,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    smsPerm.granted
                                        ? 'دریافت مستقیم پیامک در پس‌زمینه فعال است'
                                        : 'دریافت مستقیم پیامک غیرفعال است',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _busy ? null : () => _scanHistory(30),
                                  child: Text(smsPerm.granted ? 'اسکن ۳۰ روز' : 'فعال‌سازی'),
                                ),
                              ],
                            ),
                            if (smsPerm.granted)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: _busy ? null : () => _scanHistory(90),
                                  child: const Text('اسکن ۹۰ روز اخیر'),
                                ),
                              ),
                            const Divider(),
                          ],
                          Row(
                            children: [
                              Icon(
                                ctrl.notificationAccessEnabled
                                    ? Icons.check_circle
                                    : Icons.notifications_none,
                                color: ctrl.notificationAccessEnabled
                                    ? TarazColors.income
                                    : TarazColors.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ctrl.notificationAccessEnabled
                                      ? 'شنونده اعلان (بلوبانک/ویپاد/پیامک) فعال است'
                                      : 'شنونده اعلان‌های بانکی غیرفعال است',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                              ),
                              TextButton(
                                onPressed: () => ctrl.nativeBridge.openNotificationAccessSettings(),
                                child: const Text('تنظیمات'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                DropdownButtonFormField<SmsAutomationMode>(
                  value: ctrl.state.settings.smsMode,
                  decoration: const InputDecoration(labelText: 'حالت ثبت پیامک‌های دریافتی'),
                  items: SmsAutomationMode.values
                      .map((m) => DropdownMenuItem(value: m, child: Text(m.faLabel, style: const TextStyle(fontSize: 12.5))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) ctrl.setSmsAutomationMode(v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pasteCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'چسباندن دستی یک یا چند پیامک بانکی',
                    hintText: 'متن پیامک را اینجا Paste کنید (بین چند پیامک یک خط خالی بگذارید)...',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pasteFromClipboard,
                        icon: const Icon(Icons.content_paste_rounded, size: 18),
                        label: const Text('چسباندن از کلیپ‌بورد'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _processPastedText,
                        icon: const Icon(Icons.auto_awesome, size: 18),
                        label: const Text('پردازش پیامک'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _importTxtFile,
                        icon: const Icon(Icons.upload_file_outlined, size: 18),
                        label: const Text('ورود فایل متنی (.txt)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showRulesDialog(context, ctrl),
                        icon: const Icon(Icons.rule_folder_outlined, size: 18),
                        label: Text('قواعد دسته (${PersianFormat.toFaDigits(ctrl.state.smsRules.length.toString())})'),
                      ),
                    ),
                  ],
                ),
                if (_statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TarazColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(_statusMsg!, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showRulesDialog(BuildContext context, TarazController ctrl) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _SmsRulesSheet(controller: ctrl),
    );
  }
}

class _SmsRulesSheet extends StatefulWidget {
  final TarazController controller;
  const _SmsRulesSheet({required this.controller});

  @override
  State<_SmsRulesSheet> createState() => _SmsRulesSheetState();
}

class _SmsRulesSheetState extends State<_SmsRulesSheet> {
  final _termCtrl = TextEditingController();
  CategoryType _dir = CategoryType.expense;
  String? _catId;
  String? _accId;

  @override
  void initState() {
    super.initState();
    final cats = widget.controller.state.categories.where((c) => !c.archived && c.type == _dir).toList();
    _catId = cats.isNotEmpty ? cats.first.id : null;
  }

  @override
  void dispose() {
    _termCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final cats = ctrl.state.categories.where((c) => !c.archived && c.type == _dir).toList();
        final accs = ctrl.state.accounts.where((a) => !a.archived).toList();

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
                const Text('قواعد پیشنهاد و ثبت خودکار دسته پیامک',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text(
                  'اگر متن پیامک شامل عبارت زیر باشد، این دسته خودکار انتخاب می‌شود.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                SegmentedButton<CategoryType>(
                  segments: const [
                    ButtonSegment(value: CategoryType.expense, label: Text('هزینه')),
                    ButtonSegment(value: CategoryType.income, label: Text('درآمد')),
                  ],
                  selected: {_dir},
                  onSelectionChanged: (s) {
                    setState(() {
                      _dir = s.first;
                      final list = ctrl.state.categories.where((c) => !c.archived && c.type == _dir).toList();
                      _catId = list.isNotEmpty ? list.first.id : null;
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _termCtrl,
                  decoration: const InputDecoration(
                    labelText: 'عبارت در متن پیامک (حداقل ۲ حرف)',
                    hintText: 'مثلاً: اسنپ، افق کوروش، دیجی کالا',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: cats.any((c) => c.id == _catId) ? _catId : null,
                  decoration: const InputDecoration(labelText: 'دسته پیشنهادی'),
                  items: cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                  onChanged: (v) => setState(() => _catId = v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  value: _accId,
                  decoration: const InputDecoration(labelText: 'محدوده حساب'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('همه حساب‌ها')),
                    ...accs.map((a) => DropdownMenuItem<String?>(value: a.id, child: Text(a.displayName))),
                  ],
                  onChanged: (v) => setState(() => _accId = v),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () async {
                    final term = _termCtrl.text.trim();
                    if (term.length < 2 || _catId == null) return;
                    await ctrl.saveSmsRule(SmsCategoryRule(
                      id: ctrl.generateId(),
                      direction: _dir,
                      term: term,
                      accountId: _accId,
                      categoryId: _catId!,
                    ));
                    _termCtrl.clear();
                  },
                  child: const Text('افزودن قاعده'),
                ),
                const SizedBox(height: 14),
                ...ctrl.state.smsRules.map((r) {
                  final catName = ctrl.state.categories.where((c) => c.id == r.categoryId).firstOrNull?.name ?? 'سایر';
                  return Card(
                    child: ListTile(
                      title: Text(r.term, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${r.direction.faLabel} ← $catName'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: TarazColors.expense),
                        onPressed: () => ctrl.deleteSmsRule(r.id),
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
}

class SmsReviewQueueSheet extends StatefulWidget {
  final TarazController controller;
  const SmsReviewQueueSheet({super.key, required this.controller});

  @override
  State<SmsReviewQueueSheet> createState() => _SmsReviewQueueSheetState();
}

class _SmsReviewQueueSheetState extends State<SmsReviewQueueSheet> {
  int _idx = 0;
  bool _isTransfer = false;
  late CategoryType _direction;
  String? _accId;
  String? _otherAccId;
  String? _catId;
  final _amtCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  late JalaliDate _date;
  String? _loadedItemId;

  void _bindItem(SmsInboxItem item) {
    if (_loadedItemId == item.id) return;
    _loadedItemId = item.id;
    final p = item.parsed;
    _direction = p.direction ?? CategoryType.expense;
    _accId = AutoBookEngine.resolveAccountId(p, widget.controller.state) ??
        widget.controller.state.accounts.where((a) => !a.archived).firstOrNull?.id;
    _otherAccId = _accId != null
        ? AutoBookEngine.resolveOtherOwnAccount(p, _accId!, widget.controller.state)
        : null;
    _isTransfer = _otherAccId != null;
    final sug = AutoBookEngine.suggestCategory(
      rawText: item.rawText,
      direction: _direction,
      accountId: _accId,
      state: widget.controller.state,
    );
    final validCats = widget.controller.state.categories
        .where((c) => !c.archived && c.type == _direction)
        .toList();
    _catId = sug.categoryId ?? (validCats.isNotEmpty ? validCats.first.id : null);
    _amtCtrl.text = p.amountToman > 0 ? PersianFormat.formatNumber(p.amountToman) : '';
    _descCtrl.text = p.party.isNotEmpty ? p.party : (p.bankName.isNotEmpty ? p.bankName : '');
    _feeCtrl.clear();
    _date = p.date;
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _descCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final queue = widget.controller.state.smsQueue;
        if (queue.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_outline, size: 56, color: TarazColors.income),
                const SizedBox(height: 12),
                const Text('همه پیامک‌ها بررسی شدند!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بستن')),
              ],
            ),
          );
        }

        if (_idx >= queue.length) _idx = queue.length - 1;
        final item = queue[_idx];
        _bindItem(item);

        final activeAccs = widget.controller.state.accounts.where((a) => !a.archived).toList();
        final cats = widget.controller.state.categories
            .where((c) => !c.archived && c.type == _direction)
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'بررسی پیامک (${PersianFormat.toFaDigits((_idx + 1).toString())} از ${PersianFormat.toFaDigits(queue.length.toString())})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(item.parsed.bankName.isEmpty ? item.sender : item.parsed.bankName,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TarazColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.parsed.amountToman > 0
                            ? '${_direction == CategoryType.income ? '+' : '−'}${PersianFormat.formatMoney(item.parsed.amountToman)}'
                            : 'مبلغ تشخیص داده نشد',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _direction == CategoryType.income ? TarazColors.income : TarazColors.expense,
                        ),
                      ),
                      Text(
                        '${item.parsed.date.formatNumeric()}${item.parsed.time.isNotEmpty ? ' · ساعت ${PersianFormat.toFaDigits(item.parsed.time)}' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Text(item.rawText, style: const TextStyle(fontSize: 12, height: 1.6)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'expense', label: Text('هزینه')),
                    ButtonSegment(value: 'income', label: Text('درآمد')),
                    ButtonSegment(value: 'transfer', label: Text('انتقال')),
                  ],
                  selected: {_isTransfer ? 'transfer' : _direction.wire},
                  onSelectionChanged: (s) {
                    setState(() {
                      final v = s.first;
                      if (v == 'transfer') {
                        _isTransfer = true;
                      } else {
                        _isTransfer = false;
                        _direction = v == 'income' ? CategoryType.income : CategoryType.expense;
                        final list = widget.controller.state.categories
                            .where((c) => !c.archived && c.type == _direction)
                            .toList();
                        _catId = list.isNotEmpty ? list.first.id : null;
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                if (activeAccs.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: activeAccs.any((a) => a.id == _accId) ? _accId : null,
                    decoration: InputDecoration(
                      labelText: _isTransfer
                          ? (_direction == CategoryType.expense ? 'از حساب' : 'به حساب')
                          : 'حساب بانکی (برای یادگیری خودکار)',
                    ),
                    items: activeAccs
                        .map((a) => DropdownMenuItem(value: a.id, child: Text(a.displayName)))
                        .toList(),
                    onChanged: (v) => setState(() => _accId = v),
                  ),
                if (_isTransfer && activeAccs.length > 1) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: activeAccs.any((a) => a.id == _otherAccId && a.id != _accId) ? _otherAccId : null,
                    decoration: InputDecoration(
                      labelText: _direction == CategoryType.expense ? 'به حساب مقصد' : 'از حساب مبدأ',
                    ),
                    items: activeAccs
                        .where((a) => a.id != _accId)
                        .map((a) => DropdownMenuItem(value: a.id, child: Text(a.displayName)))
                        .toList(),
                    onChanged: (v) => setState(() => _otherAccId = v),
                  ),
                ],
                if (!_isTransfer) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: cats.any((c) => c.id == _catId) ? _catId : null,
                    decoration: const InputDecoration(labelText: 'دسته‌بندی'),
                    items: cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (v) => setState(() => _catId = v),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'مبلغ (تومان)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _descCtrl,
                  decoration: const InputDecoration(labelText: 'توضیحات'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final amt = PersianFormat.parseIntOrZero(_amtCtrl.text);
                    if (_accId == null || amt <= 0) return;
                    if (_isTransfer && (_otherAccId == null || _otherAccId == _accId)) return;
                    if (!_isTransfer && _catId == null) return;
                    await widget.controller.confirmSmsQueueItem(
                      item: item,
                      isTransfer: _isTransfer,
                      direction: _direction,
                      accountId: _accId!,
                      otherAccountId: _otherAccId,
                      categoryId: _catId ?? 'exp_other',
                      amount: amt,
                      date: _date,
                      description: _descCtrl.text,
                      transferFee: PersianFormat.parseIntOrZero(_feeCtrl.text),
                    );
                    _loadedItemId = null;
                  },
                  child: const Text('ثبت و پیامک بعدی'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await widget.controller.discardSmsQueueItem(item);
                          _loadedItemId = null;
                        },
                        child: const Text('نادیده و حذف از صف'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: queue.length <= 1
                            ? null
                            : () => setState(() {
                                  _idx = (_idx + 1) % queue.length;
                                  _loadedItemId = null;
                                }),
                        child: const Text('بعداً'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
