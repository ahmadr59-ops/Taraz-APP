import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../domain/accounting_engine.dart';
import '../domain/models.dart';

class BackupCryptoService {
  static const int defaultIterations = 150000;

  static List<int> _randomBytes(int length) {
    final rng = Random.secure();
    return List<int>.generate(length, (_) => rng.nextInt(256));
  }

  static Future<SecretKey> _deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
  }

  static Future<Map<String, dynamic>> encryptJson(
    Map<String, dynamic> payload,
    String passphrase, {
    int iterations = defaultIterations,
  }) async {
    if (passphrase.isEmpty) {
      throw ArgumentError('رمز عبور رمزنگاری نمی‌تواند خالی باشد');
    }
    final salt = _randomBytes(16);
    final iv = _randomBytes(12);
    final key = await _deriveKey(passphrase, salt, iterations);
    final aes = AesGcm.with256bits();
    final plainBytes = utf8.encode(jsonEncode(payload));
    final box = await aes.encrypt(plainBytes, secretKey: key, nonce: iv);
    return <String, dynamic>{
      'tarazEnc': 1,
      'iter': iterations,
      'salt': base64Encode(salt),
      'iv': base64Encode(iv),
      'mac': base64Encode(box.mac.bytes),
      'cipher': base64Encode(box.cipherText),
    };
  }

  static Future<Map<String, dynamic>> decryptJson(
    Map<String, dynamic> envelope,
    String passphrase,
  ) async {
    if (envelope['tarazEnc'] != 1) {
      throw const FormatException('فرمت فایل رمزنگاری‌شده معتبر نیست');
    }
    final iterations = (envelope['iter'] as num?)?.toInt() ?? defaultIterations;
    final salt = base64Decode(envelope['salt'] as String);
    final iv = base64Decode(envelope['iv'] as String);
    final mac = base64Decode(envelope['mac'] as String);
    final cipher = base64Decode(envelope['cipher'] as String);

    final key = await _deriveKey(passphrase, salt, iterations);
    final aes = AesGcm.with256bits();
    final box = SecretBox(cipher, nonce: iv, mac: Mac(mac));
    final plainBytes = await aes.decrypt(box, secretKey: key);
    final decoded = jsonDecode(utf8.decode(plainBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('ساختار پشتیبان نامعتبر است');
    }
    return decoded;
  }

  static bool isEncryptedEnvelope(Map<String, dynamic> map) => map['tarazEnc'] == 1;

  static TarazState validateAndParseState(Map<String, dynamic> raw) {
    if (raw['transactions'] is! List || raw['categories'] is! List || raw['accounts'] is! List) {
      throw const FormatException('فایل انتخاب‌شده ساختار معتبر پشتیبان «تراز» را ندارد');
    }
    final state = TarazState.fromJson(raw);
    final accountIds = state.accounts.map((a) => a.id).toSet();
    for (final tx in state.transactions) {
      if (tx.accountId != null && tx.accountId!.isNotEmpty && !accountIds.contains(tx.accountId)) {
        throw const FormatException('برخی تراکنش‌ها به حساب ناموجود اشاره می‌کنند');
      }
      if (tx.amount < 0) {
        throw const FormatException('مبلغ منفی در فایل پشتیبان مجاز نیست');
      }
    }
    return state;
  }

  static String exportTransactionsCsv(TarazState state) {
    const bom = '\uFEFF';
    final buf = StringBuffer(bom);
    buf.writeln('نوع,دسته‌بندی,مبلغ,واحد,توضیحات,تاریخ شمسی,حساب,ماهیت,در سود و زیان,نوع هزینه');

    final accMap = <String, Account>{for (final a in state.accounts) a.id: a};
    final catMap = <String, Category>{for (final c in state.categories) c.id: c};

    for (final tx in state.transactions) {
      final dir = tx.isIncome ? 'درآمد' : 'هزینه';
      final catName = catMap[tx.categoryId]?.name ??
          DefaultCatalog.systemCategoryLabels[tx.categoryId] ??
          'سایر';
      final acc = tx.accountId != null ? accMap[tx.accountId!] : null;
      final accName = acc?.displayName ?? '';
      final currency = acc?.currency ?? 'IRT';
      final desc = tx.description.replaceAll('"', '""');
      final dateStr = tx.date.formatNumeric(persianDigits: false);
      final inPnl = AccountingEngine.isPnL(tx) ? 'بله' : 'خیر';
      final use = (AccountingEngine.isPnL(tx) && tx.isExpense) ? tx.expenseUse.faLabel : '';

      buf.writeln(
        '"$dir","$catName",${tx.amount},"$currency","$desc","$dateStr","$accName","${tx.nature.wire}","$inPnl","$use"',
      );
    }
    return buf.toString();
  }
}
