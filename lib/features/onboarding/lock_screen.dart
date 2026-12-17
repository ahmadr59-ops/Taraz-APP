import 'package:flutter/material.dart';

import '../../core/state/taraz_controller.dart';
import '../../core/theme/taraz_theme.dart';
import '../../core/utils/persian_format.dart';

class LockScreen extends StatefulWidget {
  final TarazController controller;
  const LockScreen({super.key, required this.controller});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final TextEditingController _pinCtrl = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkBio();
  }

  Future<void> _checkBio() async {
    final avail = await widget.controller.lockService.isBiometricAvailable();
    if (!mounted) return;
    setState(() => _bioAvailable = avail && widget.controller.state.settings.biometricEnabled);
    if (_bioAvailable) {
      await _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final ok = await widget.controller.unlockWithBiometric();
    if (!ok && mounted) {
      setState(() => _error = 'تایید بیومتریک انجام نشد؛ کد عبور را وارد کنید.');
    }
  }

  Future<void> _submitPin() async {
    final rem = widget.controller.lockService.cooldownRemainingSeconds;
    if (rem > 0) {
      setState(() => _error = 'تلاش‌های ناموفق زیاد؛ ${PersianFormat.toFaDigits(rem.toString())} ثانیه صبر کنید');
      return;
    }
    final pin = _pinCtrl.text.trim();
    if (pin.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.controller.unlockWithPin(pin);
    if (!mounted) return;
    if (!ok) {
      final wait = widget.controller.lockService.cooldownRemainingSeconds;
      _pinCtrl.clear();
      setState(() {
        _busy = false;
        _error = wait > 0
            ? 'کد اشتباه است؛ ${PersianFormat.toFaDigits(wait.toString())} ثانیه صبر کنید'
            : 'کد عبور اشتباه است';
      });
    }
  }

  Future<void> _confirmReset() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بازنشانی اطلاعات دستگاه'),
        content: const Text(
          'تنها راه بازیابی در صورت فراموشی کد عبور، پاک کردن داده‌های این دستگاه است (در صورت داشتن فایل پشتیبان یا بکاپ ابری می‌توانید بعداً بازیابی کنید). ادامه می‌دهید؟',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TarazColors.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('پاک کردن داده‌ها'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await widget.controller.resetAllLocalData();
    }
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0D1B36), Color(0xFF152A52)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2E83DE), Color(0xFF0D4DB5)],
                        ),
                      ),
                      child: const Icon(Icons.lock_outline_rounded, color: Colors.white, size: 34),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'تراز قفل است',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _error ?? 'کد عبور خود را وارد کنید',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _error != null ? const Color(0xFFFF8A80) : Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 22, letterSpacing: 6),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.10),
                        hintText: '••••',
                        hintStyle: const TextStyle(color: Colors.white38),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: Color(0xFF68A6F2), width: 1.8),
                        ),
                      ),
                      onSubmitted: (_) => _submitPin(),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: _busy ? null : _submitPin,
                        child: Text(_busy ? 'در حال بررسی...' : 'ورود به تراز'),
                      ),
                    ),
                    if (_bioAvailable) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                          ),
                          onPressed: _tryBiometric,
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: const Text('ورود با اثر انگشت / چهره'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _confirmReset,
                      child: const Text(
                        'کد عبور را فراموش کرده‌ام',
                        style: TextStyle(color: Colors.white54, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
