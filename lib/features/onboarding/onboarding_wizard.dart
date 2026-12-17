import 'package:flutter/material.dart';

import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';

class OnboardingWizard extends StatefulWidget {
  final TarazController controller;
  const OnboardingWizard({super.key, required this.controller});

  @override
  State<OnboardingWizard> createState() => _OnboardingWizardState();
}

class _OnboardingWizardState extends State<OnboardingWizard> {
  int _step = 0;
  String _selectedInstitution = 'بلوبانک';
  final _customBankCtrl = TextEditingController();
  final _accNameCtrl = TextEditingController(text: 'حساب اصلی');
  final _balanceCtrl = TextEditingController();
  final _cardLast4Ctrl = TextEditingController();
  bool _addCashWallet = true;
  bool _busy = false;
  String? _scanResult;

  @override
  void dispose() {
    _customBankCtrl.dispose();
    _accNameCtrl.dispose();
    _balanceCtrl.dispose();
    _cardLast4Ctrl.dispose();
    super.dispose();
  }

  Future<void> _finishStep1AndAdvance() async {
    final inst = _selectedInstitution == 'سایر' && _customBankCtrl.text.trim().isNotEmpty
        ? _customBankCtrl.text.trim()
        : _selectedInstitution;
    final bal = PersianFormat.parseIntOrZero(_balanceCtrl.text);
    setState(() => _busy = true);
    await widget.controller.completeOnboarding(
      institution: inst,
      accountName: _accNameCtrl.text.trim(),
      initialBalance: bal,
      cardLast4: PersianFormat.toEnDigits(_cardLast4Ctrl.text).replaceAll(RegExp(r'\D'), ''),
      addCashWallet: _addCashWallet,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _step = 1;
    });
  }

  Future<void> _requestDirectSms() async {
    final ok = await widget.controller.nativeBridge.requestSmsPermissions();
    await widget.controller.refreshNativeCapabilities();
    if (!mounted) return;
    if (ok) {
      final res = await widget.controller.scanHistoricalSms(daysBack: 30);
      if (!mounted) return;
      setState(() {
        _scanResult =
            'مجوز دریافت مستقیم پیامک فعال شد! ${PersianFormat.toFaDigits((res.autoBookedCount + res.queuedForReviewCount).toString())} پیامک بانکی ۳۰ روز اخیر پیدا شد.';
      });
    } else {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('راهنمای دسترسی در اندروید ۱۳ تا ۱۶'),
          content: const Text(
            'اگر اندروید اجازه فعال‌سازی مجوز پیامک را نداد (Restricted Settings):\n\n'
            '۱. روی «باز کردن تنظیمات برنامه» بزنید.\n'
            '۲. در بالای صفحه روی سه‌نقطه (⋮) بزنید و «Allow restricted settings» را انتخاب کنید.\n'
            '۳. برگردید و مجدداً مجوز پیامک را تایید کنید.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('بستن')),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.controller.nativeBridge.openAppSettings();
              },
              child: const Text('باز کردن تنظیمات برنامه'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _enableNotificationListener() async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('افشای شفاف دسترسی اعلان‌ها'),
        content: const Text(
          'اپلیکیشن تراز دسترسی «خواندن اعلان‌ها» را صرفاً برای تشخیص خودکار پیامک‌ها و اعلان‌های تراکنش بانکی (مانند بلوبانک و ویپاد) روی خود گوشی شما استفاده می‌کند.\n\n'
          '• هیچ متن پیامک یا اعلانی به سرور ارسال نمی‌شود.\n'
          '• کدهای رمز پویا و پیام‌های شخصی بلافاصله نادیده گرفته می‌شوند.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('متوجه شدم، ادامه')),
        ],
      ),
    );
    if (agreed == true) {
      await widget.controller.nativeBridge.openNotificationAccessSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final flavor = widget.controller.flavorInfo;
    final smsState = widget.controller.smsPermission;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: const LinearGradient(
                            colors: [TarazColors.primary, TarazColors.primaryDark],
                          ),
                        ),
                        child: const Icon(Icons.balance_rounded, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('به «تراز» خوش آمدید',
                                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                            Text('مدیریت مالی شخصی دقیق، آفلاین و خودکار',
                                style: TextStyle(fontSize: 12.5, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_step == 0) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('گام ۱: اولین حساب بانکی خود را بسازید',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              value: _selectedInstitution,
                              decoration: const InputDecoration(labelText: 'نام بانک یا موسسه'),
                              items: DefaultCatalog.iranianInstitutions
                                  .map((p) => DropdownMenuItem(value: p.name, child: Text(p.name)))
                                  .toList(),
                              onChanged: (v) => setState(() => _selectedInstitution = v ?? 'بلوبانک'),
                            ),
                            if (_selectedInstitution == 'سایر') ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: _customBankCtrl,
                                decoration: const InputDecoration(labelText: 'نام بانک دلخواه'),
                              ),
                            ],
                            const SizedBox(height: 10),
                            TextField(
                              controller: _accNameCtrl,
                              decoration: const InputDecoration(labelText: 'عنوان حساب (مثلاً جاری، حقوق)'),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _balanceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'موجودی فعلی (تومان — اختیاری)',
                                hintText: '۰',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _cardLast4Ctrl,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              decoration: const InputDecoration(
                                labelText: '۴ رقم آخر کارت (برای تشخیص خودکار پیامک)',
                                hintText: 'مثلاً 1234',
                                counterText: '',
                              ),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('افزودن خودکار «کیف پول نقدی»',
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                              value: _addCashWallet,
                              onChanged: (v) => setState(() => _addCashWallet = v),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _busy ? null : _finishStep1AndAdvance,
                                child: Text(_busy
                                    ? 'در حال ذخیره...'
                                    : (widget.controller.nativeBridge.isAndroid
                                        ? 'ذخیره و مرحله بعد: پیامک خودکار'
                                        : 'ذخیره و ورود به برنامه')),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('گام ۲: دریافت خودکار پیامک و اعلان بانک‌ها',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 8),
                            const Text(
                              'تمام پردازش‌ها ۱۰۰٪ روی گوشی خودتان انجام می‌شود و رمزهای پویا خودکار نادیده گرفته می‌شوند.',
                              style: TextStyle(fontSize: 12.5, height: 1.7),
                            ),
                            const SizedBox(height: 12),
                            if (flavor.directSmsSupported) ...[
                              ListTile(
                                tileColor: TarazColors.primarySoft,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                leading: Icon(
                                  smsState.granted ? Icons.check_circle : Icons.sms_outlined,
                                  color: smsState.granted ? TarazColors.income : TarazColors.primary,
                                ),
                                title: const Text('دریافت مستقیم پیامک بانکی (اندروید)',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                subtitle: Text(
                                  smsState.granted
                                      ? 'فعال است — پیامک‌ها حتی در حالت بسته بودن برنامه ثبت می‌شوند.'
                                      : 'با یک لمس مجوز پیامک را فعال و پیامک‌های ۳۰ روز اخیر را اسکن کنید.',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: FilledButton(
                                  onPressed: _requestDirectSms,
                                  child: Text(smsState.granted ? 'اسکن مجدد' : 'فعال‌سازی'),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (widget.controller.nativeBridge.isAndroid) ...[
                              ListTile(
                                tileColor: Colors.amber.withValues(alpha: 0.12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                leading: Icon(
                                  widget.controller.notificationAccessEnabled
                                      ? Icons.check_circle
                                      : Icons.notifications_active_outlined,
                                  color: widget.controller.notificationAccessEnabled
                                      ? TarazColors.income
                                      : TarazColors.warning,
                                ),
                                title: const Text('شنونده اعلان‌ها (بلوبانک، ویپاد و...)',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                subtitle: Text(
                                  widget.controller.notificationAccessEnabled
                                      ? 'فعال است'
                                      : 'برای شکار اعلان‌های غیرپیامکی نئوبانک‌ها',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: OutlinedButton(
                                  onPressed: _enableNotificationListener,
                                  child: const Text('تنظیم'),
                                ),
                              ),
                            ],
                            if (_scanResult != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: TarazColors.incomeSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(_scanResult!,
                                    style: const TextStyle(
                                        color: TarazColors.income, fontWeight: FontWeight.w700)),
                              ),
                            ],
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: () => widget.controller.setTabIndex(0),
                                child: const Text('ورود به صفحه اصلی تراز'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
