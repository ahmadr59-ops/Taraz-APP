import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

class AppLockService {
  static const int _pinIterations = 100000;
  final LocalAuthentication _localAuth = LocalAuthentication();

  int _failedAttempts = 0;
  int _cooldownUntilMs = 0;

  int get cooldownRemainingSeconds {
    final rem = _cooldownUntilMs - DateTime.now().millisecondsSinceEpoch;
    return rem > 0 ? (rem / 1000).ceil() : 0;
  }

  Future<({String hashHex, String saltB64})> createPinHash(String pin) async {
    final rng = Random.secure();
    final salt = List<int>.generate(16, (_) => rng.nextInt(256));
    final saltB64 = base64Encode(salt);
    final hashHex = await _derivePinHex(pin, salt);
    return (hashHex: hashHex, saltB64: saltB64);
  }

  Future<bool> verifyPin(String pin, String expectedHashHex, String saltB64) async {
    if (cooldownRemainingSeconds > 0) return false;
    final salt = base64Decode(saltB64);
    final hex = await _derivePinHex(pin, salt);
    if (hex == expectedHashHex) {
      _failedAttempts = 0;
      _cooldownUntilMs = 0;
      return true;
    }
    _failedAttempts++;
    if (_failedAttempts >= 4) {
      final waitSec = min(60, 5 * pow(2, _failedAttempts - 4).toInt());
      _cooldownUntilMs = DateTime.now().millisecondsSinceEpoch + waitSec * 1000;
    }
    return false;
  }

  Future<String> _derivePinHex(String pin, List<int> salt) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _pinIterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode('taraz_pin_v1:$pin')),
      nonce: salt,
    );
    final bytes = await key.extractBytes();
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<bool> isBiometricAvailable() async {
    if (kIsWeb) return false;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometric() async {
    if (kIsWeb) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'برای ورود به تراز هویت خود را تایید کنید',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
