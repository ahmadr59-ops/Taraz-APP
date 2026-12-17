import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/calendar/jalali_date.dart';
import '../../core/security/backup_crypto.dart';
import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';

Future<void> showBackupAndCloudSheet(BuildContext context, TarazController controller) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => _BackupAndCloudSheet(controller: controller),
  );
}

class _BackupAndCloudSheet extends StatefulWidget {
  final TarazController controller;
  const _BackupAndCloudSheet({required this.controller});

  @override
  State<_BackupAndCloudSheet> createState() => _BackupAndCloudSheetState();
}

class _BackupAndCloudSheetState extends State<_BackupAndCloudSheet> {
  final _urlCtrl = TextEditingController();
  final _keyCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _e2eeCtrl = TextEditingController();
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _urlCtrl.text = widget.controller.state.settings.supabaseUrl ?? '';
    _keyCtrl.text = widget.controller.state.settings.supabaseAnonKey ?? '';
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _e2eeCtrl.dispose();
    super.dispose();
  }

  Future<String?> _askPassphrase({required String title, bool optional = false}) async {
    final ctrl = TextEditingController();
    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: InputDecoration(
            labelText: optional ? 'رمز رمزنگاری (اختیاری — توصیه‌شده)' : 'رمز رمزنگاری فایل',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('تایید')),
        ],
      ),
    );
    ctrl.dispose();
    return res;
  }

  Future<void> _exportLocalBackup() async {
    final pass = await _askPassphrase(title: 'رمزنگاری فایل پشتیبان (AES-256)', optional: true);
    if (pass == null) return;
    final raw = widget.controller.state.toJson();
    final outMap = pass.trim().isEmpty
        ? raw
        : await BackupCryptoService.encryptJson(raw, pass.trim());
    final jsonStr = const JsonEncoder.withIndent('  ').convert(outMap);
    final t = JalaliDate.today();
    final fname = 'taraz_backup_${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}.taraz.json';
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    await Share.shareXFiles(
      [XFile.fromData(bytes, mimeType: 'application/json', name: fname)],
      subject: 'پشتیبان تراز',
    );
    await widget.controller.markLocalBackupCompleted();
    if (mounted) setState(() => _status = 'فایل پشتیبان آماده اشتراک‌گذاری / ذخیره شد ✅');
  }

  Future<void> _importLocalBackup() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final bytes = picked.files.first.bytes;
    if (bytes == null) return;
    try {
      var map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (BackupCryptoService.isEncryptedEnvelope(map)) {
        final pass = await _askPassphrase(title: 'رمز فایل پشتیبان را وارد کنید');
        if (pass == null || pass.isEmpty) return;
        map = await BackupCryptoService.decryptJson(map, pass);
      }
      final nextState = BackupCryptoService.validateAndParseState(map);
      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تایید بازیابی پشتیبان'),
          content: Text(
            'بازیابی ${PersianFormat.toFaDigits(nextState.transactions.length.toString())} تراکنش و '
            '${PersianFormat.toFaDigits(nextState.accounts.length.toString())} حساب جایگزین اطلاعات فعلی می‌شود (یک نسخه بازگشت نگهداری خواهد شد). ادامه می‌دهید؟',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('بازیابی')),
          ],
        ),
      );
      if (confirm == true) {
        await widget.controller.restoreState(nextState);
        if (mounted) setState(() => _status = 'بازیابی انجام شد ✅ (نسخه قبلی قابل بازگشت است)');
      }
    } catch (e) {
      if (mounted) setState(() => _status = 'خطا در بازیابی: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final signedIn = ctrl.cloudSync.isSignedIn;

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
                const Text('پشتیبان محلی و فضای ابری رایگان',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _exportLocalBackup,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('ساخت و ذخیره فایل پشتیبان رمزنگاری‌شده'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _importLocalBackup,
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('بازیابی از فایل پشتیبان (.taraz.json)'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await ctrl.undoLastRestore();
                    if (mounted) {
                      setState(() => _status = ok ? 'به نسخه پیش از بازیابی برگشت ✅' : 'نسخه بازگشت موجود نیست');
                    }
                  },
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('بازگشت از آخرین بازیابی'),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                const Text('همگام‌سازی ابری رایگان (Supabase E2EE — بدون فیلترینگ)',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                  'داده‌ها پیش از ارسال با رمز شخصی شما (AES-256-GCM) روی گوشی رمزنگاری می‌شوند و سرور ابری هیچ دسترسی به ارقام ندارد.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _urlCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'Supabase Project URL',
                    hintText: 'https://xxxx.supabase.co',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _keyCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'Supabase Anon Key'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () async {
                    await ctrl.saveSupabaseConfig(_urlCtrl.text, _keyCtrl.text);
                    if (mounted) setState(() => _status = 'تنظیمات سرور ابری ذخیره شد ✅');
                  },
                  child: const Text('ذخیره آدرس و کلید Supabase'),
                ),
                const SizedBox(height: 10),
                if (!signedIn) ...[
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'ایمیل'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'رمز عبور حساب ابری'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _busy ? null : () => _cloudAuth(isSignUp: false),
                          child: const Text('ورود'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _cloudAuth(isSignUp: true),
                          child: const Text('ثبت‌نام'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TarazColors.incomeSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'وارد شده با: ${ctrl.cloudSync.session?.email ?? ''}',
                      style: const TextStyle(color: TarazColors.income, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _e2eeCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'رمز رمزنگاری سرتاسری (E2EE)'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _busy ? null : _cloudPush,
                          child: const Text('ارسال بکاپ رمزنگاری‌شده'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _cloudPull(previous: false),
                          child: const Text('بازیابی از ابر'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () {
                            ctrl.cloudSync.signOut();
                            setState(() => _status = 'از حساب ابری خارج شدید');
                          },
                          child: const Text('خروج از حساب'),
                        ),
                      ),
                      Expanded(
                        child: TextButton(
                          onPressed: _busy ? null : _deleteCloudAccount,
                          child: const Text('حذف کامل حساب و داده‌های ابری',
                              style: TextStyle(color: TarazColors.expense)),
                        ),
                      ),
                    ],
                  ),
                ],
                if (_status != null) ...[
                  const SizedBox(height: 10),
                  Text(_status!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _cloudAuth({required bool isSignUp}) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await widget.controller.saveSupabaseConfig(_urlCtrl.text, _keyCtrl.text);
      if (isSignUp) {
        await widget.controller.cloudSync.signUp(
          supabaseUrl: _urlCtrl.text,
          anonKey: _keyCtrl.text,
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
      } else {
        await widget.controller.cloudSync.signIn(
          supabaseUrl: _urlCtrl.text,
          anonKey: _keyCtrl.text,
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
      }
      if (mounted) setState(() => _status = 'اتصال به حساب ابری برقرار شد ✅');
    } catch (e) {
      if (mounted) setState(() => _status = 'خطا: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cloudPush() async {
    setState(() => _busy = true);
    try {
      await widget.controller.cloudSync.pushEncryptedBackup(
        supabaseUrl: _urlCtrl.text,
        anonKey: _keyCtrl.text,
        state: widget.controller.state,
        encryptionPassphrase: _e2eeCtrl.text,
      );
      await widget.controller.markCloudSyncCompleted();
      if (mounted) setState(() => _status = 'بکاپ رمزنگاری‌شده در ابر ذخیره شد ✅');
    } catch (e) {
      if (mounted) setState(() => _status = 'خطا: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cloudPull({required bool previous}) async {
    setState(() => _busy = true);
    try {
      final state = await widget.controller.cloudSync.pullEncryptedBackup(
        supabaseUrl: _urlCtrl.text,
        anonKey: _keyCtrl.text,
        encryptionPassphrase: _e2eeCtrl.text,
        previousVersion: previous,
      );
      await widget.controller.restoreState(state);
      if (mounted) setState(() => _status = 'داده‌ها از ابر بازیابی شد ✅');
    } catch (e) {
      if (mounted) setState(() => _status = 'خطا: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteCloudAccount() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف دائمی حساب ابری'),
        content: const Text('تمام بکاپ‌های ابری و حساب کاربری شما در Supabase به‌طور کامل و غیرقابل بازگشت حذف می‌شوند. داده‌های روی گوشی دست‌نخورده می‌مانند. ادامه می‌دهید؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TarazColors.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف دائمی'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await widget.controller.cloudSync.deleteCloudAccountAndData(
        supabaseUrl: _urlCtrl.text,
        anonKey: _keyCtrl.text,
      );
      if (mounted) setState(() => _status = 'حساب ابری و داده‌های سرور حذف شدند ✅');
    } catch (e) {
      if (mounted) setState(() => _status = 'خطا: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
