import 'package:flutter/material.dart';

import '../../core/domain/models.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';
import '../sms/sms_hub_sheet.dart';
import 'accounts_sheet.dart';
import 'backup_cloud_sheet.dart';
import 'budgets_loans_recurring_sheets.dart';

class MoreScreen extends StatelessWidget {
  final TarazController controller;
  const MoreScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    final accCount = s.accounts.where((a) => !a.archived).length;
    final dueRec = controller.dueRecurringRules().length;

    return Scaffold(
      appBar: AppBar(title: const Text('بیشتر و تنظیمات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 4, bottom: 8),
            child: Text('مدیریت مالی', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.grey)),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _HubTile(
                icon: Icons.account_balance_wallet_outlined,
                title: 'حساب‌ها و دارایی‌ها',
                subtitle: '${PersianFormat.toFaDigits(accCount.toString())} حساب فعال',
                onTap: () => showAccountsSheet(context, controller),
              ),
              _HubTile(
                icon: Icons.pie_chart_outline_rounded,
                title: 'بودجه ماهانه',
                subtitle: 'سقف و آهنگ مصرف',
                onTap: () => showBudgetManagerSheet(context, controller),
              ),
              _HubTile(
                icon: Icons.event_note_outlined,
                title: 'وام و اقساط',
                subtitle: '${PersianFormat.toFaDigits(s.loans.length.toString())} مورد ثبت‌شده',
                onTap: () => showLoansSheet(context, controller),
              ),
              _HubTile(
                icon: Icons.repeat_rounded,
                title: 'تراکنش‌های تکراری',
                subtitle: dueRec > 0
                    ? '${PersianFormat.toFaDigits(dueRec.toString())} سررسید آماده'
                    : '${PersianFormat.toFaDigits(s.recurring.length.toString())} مورد فعال',
                onTap: () => showRecurringSheet(context, controller),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.only(right: 4, bottom: 8),
            child: Text('پیامک بانکی، پشتیبان و فضای ابری',
                style: TextStyle(fontWeight: FontWeight.w800, color: Colors.grey)),
          ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: TarazColors.primarySoft,
                    child: Icon(Icons.sms_outlined, color: TarazColors.primary),
                  ),
                  title: const Text('اتوماسیون پیامک و اعلان بانکی',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    s.smsQueue.isNotEmpty
                        ? '${PersianFormat.toFaDigits(s.smsQueue.length.toString())} پیامک منتظر بررسی'
                        : 'دریافت مستقیم، شنونده اعلان، اسکن آرشیو و قواعد دسته',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showSmsHubSheet(context, controller),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: TarazColors.incomeSoft,
                    child: Icon(Icons.cloud_done_outlined, color: TarazColors.income),
                  ),
                  title: const Text('پشتیبان رمزنگاری‌شده و همگام‌سازی ابری رایگان',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('خروجی فایل رمزنگاری‌شده و بکاپ E2EE روی Supabase',
                      style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showBackupAndCloudSheet(context, controller),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.only(right: 4, bottom: 8),
            child: Text('شخصی‌سازی و امنیت', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.grey)),
          ),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('ظاهر برنامه', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'auto', label: Text('خودکار')),
                          ButtonSegment(value: 'light', label: Text('روشن')),
                          ButtonSegment(value: 'dark', label: Text('تیره')),
                        ],
                        selected: {s.settings.themeMode},
                        onSelectionChanged: (v) => controller.setThemeMode(v.first),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: const Text('قفل امنیتی و اثر انگشت', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    s.settings.pinEnabled ? 'فعال است' : 'غیرفعال — محافظت با کد عبور و بیومتریک',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openSecuritySheet(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('مدیریت دسته‌بندی‌ها', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('افزودن، ویرایش یا بایگانی دسته‌های درآمد و هزینه',
                      style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openCategoryManager(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('حریم خصوصی و درباره «تراز»', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('نسخه ۱.۰.۰ (${controller.flavorInfo.flavor})',
                      style: const TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openPrivacyDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined, color: TarazColors.expense),
                  title: const Text('پاک کردن تمام داده‌های دستگاه',
                      style: TextStyle(fontWeight: FontWeight.w700, color: TarazColors.expense)),
                  onTap: () => _confirmReset(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSecuritySheet(BuildContext context) async {
    final pin1 = TextEditingController();
    final pin2 = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => AnimatedBuilder(
        animation: controller,
        builder: (ctx, _) {
          final sec = controller.state.settings;
          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تنظیمات امنیت و حریم خصوصی',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (controller.nativeBridge.isAndroid)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('جلوگیری از اسکرین‌شات و پیش‌نمایش در Recents'),
                      subtitle: const Text('مخفی ماندن ارقام مالی هنگام جابه‌جایی بین برنامه‌ها',
                          style: TextStyle(fontSize: 12)),
                      value: sec.screenPrivacySecure,
                      onChanged: (v) => controller.updateSecuritySettings(screenPrivacySecure: v),
                    ),
                  if (!sec.pinEnabled) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: pin1,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      decoration: const InputDecoration(labelText: 'کد عبور جدید (۴ تا ۸ رقم)', counterText: ''),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: pin2,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      decoration: const InputDecoration(labelText: 'تکرار کد عبور', counterText: ''),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () async {
                        final p1 = PersianFormat.toEnDigits(pin1.text.trim());
                        final p2 = PersianFormat.toEnDigits(pin2.text.trim());
                        if (!RegExp(r'^\d{4,8}$').hasMatch(p1) || p1 != p2) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(content: Text('کد ۴ تا ۸ رقمی معتبر و یکسان وارد کنید.')),
                          );
                          return;
                        }
                        await controller.enablePin(p1, enableBiometric: true);
                        pin1.clear();
                        pin2.clear();
                      },
                      child: const Text('فعال‌سازی قفل برنامه'),
                    ),
                  ] else ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      value: sec.autoLockMinutes,
                      decoration: const InputDecoration(labelText: 'زمان قفل خودکار پس از خروج'),
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('فوری')),
                        DropdownMenuItem(value: 1, child: Text('پس از ۱ دقیقه')),
                        DropdownMenuItem(value: 2, child: Text('پس از ۲ دقیقه')),
                        DropdownMenuItem(value: 5, child: Text('پس از ۵ دقیقه')),
                        DropdownMenuItem(value: -1, child: Text('فقط هنگام بازشدن برنامه')),
                      ],
                      onChanged: (v) {
                        if (v != null) controller.updateSecuritySettings(autoLockMinutes: v);
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('ورود با اثر انگشت / تشخیص چهره'),
                      value: sec.biometricEnabled,
                      onChanged: (v) => controller.updateSecuritySettings(biometricEnabled: v),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => controller.disablePin(),
                      child: const Text('غیرفعال کردن قفل', style: TextStyle(color: TarazColors.expense)),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
    pin1.dispose();
    pin2.dispose();
  }

  Future<void> _openCategoryManager(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _CategoryManagerSheet(controller: controller),
    );
  }

  Future<void> _openPrivacyDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حریم خصوصی تراز'),
        content: const SingleChildScrollView(
          child: Text(
            '• تراز یک ابزار مستقل مدیریت مالی شخصی و آفلاین‌محور است.\n'
            '• در نسخه اندروید، تمام داده‌های مالی در دیتابیس رمزنگاری‌شده (SQLCipher AES-256) روی دستگاه شما ذخیره می‌شوند.\n'
            '• پردازش پیامک‌ها و اعلان‌های بانکی به‌صورت ۱۰۰٪ محلی روی گوشی انجام می‌شود و هیچ متن پیامکی به سرور ارسال نمی‌شود.\n'
            '• همگام‌سازی ابری اختیاری بوده و داده‌ها پیش از ارسال روی گوشی شما رمزنگاری سرتاسری (AES-256-GCM) می‌شوند.',
            style: TextStyle(height: 1.7, fontSize: 13),
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('متوجه شدم')),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('⚠️ حذف کامل داده‌ها'),
        content: const Text('تمامی تراکنش‌ها، حساب‌ها و تنظیمات این دستگاه به‌صورت دائمی پاک می‌شوند. ادامه می‌دهید؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TarazColors.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف کامل'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await controller.resetAllLocalData();
    }
  }
}

class _HubTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: TarazColors.primarySoft,
                child: Icon(icon, color: TarazColors.primary, size: 20),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryManagerSheet extends StatefulWidget {
  final TarazController controller;
  const _CategoryManagerSheet({required this.controller});

  @override
  State<_CategoryManagerSheet> createState() => _CategoryManagerSheetState();
}

class _CategoryManagerSheetState extends State<_CategoryManagerSheet> {
  CategoryType _type = CategoryType.expense;
  final _nameCtrl = TextEditingController();
  String _iconKey = 'more';

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final cats = widget.controller.state.categories
            .where((c) => !c.archived && c.type == _type)
            .toList();

        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('مدیریت دسته‌بندی‌ها',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                SegmentedButton<CategoryType>(
                  segments: const [
                    ButtonSegment(value: CategoryType.expense, label: Text('هزینه‌ها')),
                    ButtonSegment(value: CategoryType.income, label: Text('درآمدها')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(labelText: 'نام دسته جدید'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        final n = _nameCtrl.text.trim();
                        if (n.isEmpty) return;
                        await widget.controller.saveCategory(
                          type: _type,
                          name: n,
                          iconKey: _iconKey,
                          colorHex: _type == CategoryType.income ? '#146C38' : '#1456A8',
                        );
                        _nameCtrl.clear();
                      },
                      child: const Text('افزودن'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: TarazIcons.map.keys.take(10).map((k) {
                    return ChoiceChip(
                      label: Icon(TarazIcons.forKey(k), size: 16),
                      selected: _iconKey == k,
                      onSelected: (_) => setState(() => _iconKey = k),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                ...cats.map((c) => ListTile(
                      leading: Icon(TarazIcons.forKey(c.iconKey)),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: cats.length > 1
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline, color: TarazColors.expense),
                              onPressed: () => widget.controller.archiveOrDeleteCategory(c.id),
                            )
                          : null,
                    )),
              ],
            ),
          ),
        );
      },
    );
  }
}
