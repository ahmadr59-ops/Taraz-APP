import 'package:flutter_test/flutter_test.dart';
import 'package:taraz/core/calendar/jalali_date.dart';
import 'package:taraz/core/domain/models.dart';
import 'package:taraz/core/security/backup_crypto.dart';

void main() {
  test('BackupCryptoService PBKDF2-SHA256 + AES-GCM encrypt/decrypt roundtrip', () async {
    const state = TarazState(
      accounts: [
        Account(id: 'a1', institution: 'بانک ملی', openingDate: JalaliDate(1405, 1, 1)),
      ],
      categories: DefaultCatalog.categories,
      transactions: [
        TransactionRecord(
          id: 't1',
          direction: CategoryType.expense,
          nature: TransactionNature.operating,
          categoryId: 'exp_food',
          amount: 150000,
          description: 'خرید #تست',
          date: JalaliDate(1405, 1, 2),
          accountId: 'a1',
          createdAtMs: 1000,
        ),
      ],
    );

    final envelope = await BackupCryptoService.encryptJson(
      state.toJson(),
      'StrongPass123!',
      iterations: 10000, // fast iteration override for unit test speed
    );
    expect(BackupCryptoService.isEncryptedEnvelope(envelope), isTrue);

    final decrypted = await BackupCryptoService.decryptJson(envelope, 'StrongPass123!');
    final restored = BackupCryptoService.validateAndParseState(decrypted);
    expect(restored.accounts.length, 1);
    expect(restored.transactions.length, 1);
    expect(restored.transactions.first.amount, 150000);

    await expectLater(
      BackupCryptoService.decryptJson(envelope, 'WrongPass'),
      throwsA(anything),
    );
  });

  test('exportTransactionsCsv produces valid UTF-8 BOM CSV', () {
    const state = TarazState(
      accounts: [Account(id: 'a1', institution: 'بلوبانک', openingDate: JalaliDate(1405, 1, 1))],
      categories: DefaultCatalog.categories,
      transactions: [
        TransactionRecord(
          id: 't1',
          direction: CategoryType.expense,
          nature: TransactionNature.operating,
          categoryId: 'exp_food',
          amount: 250000,
          description: 'میوه',
          date: JalaliDate(1405, 2, 10),
          accountId: 'a1',
          createdAtMs: 100,
        ),
      ],
    );
    final csv = BackupCryptoService.exportTransactionsCsv(state);
    expect(csv.startsWith('\uFEFF'), isTrue);
    expect(csv, contains('250000'));
    expect(csv, contains('1405/02/10'));
  });
}
