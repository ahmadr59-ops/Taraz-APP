import 'package:flutter_test/flutter_test.dart';
import 'package:taraz/core/calendar/jalali_date.dart';
import 'package:taraz/core/domain/accounting_engine.dart';
import 'package:taraz/core/domain/models.dart';
import 'package:taraz/core/sms/auto_book_engine.dart';
import 'package:taraz/core/sms/bank_sms_parser.dart';

void main() {
  group('BankSmsParser', () {
    test('parses Mellat Rial withdrawal and converts to Toman accurately', () {
      const sms = '''
بانک ملت
برداشت3,512,470 ریال
حساب:0123456789
مانده:142,000,000 ریال
1405/04/12 14:25
''';
      final p = BankSmsParser.parse(sms, sender: 'BankMellat');
      expect(p.bankName, 'بانک ملت');
      expect(p.direction, CategoryType.expense);
      expect(p.amountToman, 351247);
      expect(p.balanceToman, 14200000);
      expect(p.date, const JalaliDate(1405, 4, 12));
      expect(p.time, '14:25');
      expect(p.ownKeys, contains('a:0123456789'));
      expect(p.isOtpOrIgnore, isFalse);
    });

    test('parses BluBank conversational notification and merchant name', () {
      const sms = '''
بلوبانک
1,250,000 ریال از حساب شما کسر شد
خرید از سوپرمارکت افق کوروش
مانده: 84,500,000 ریال
05/03/20
''';
      final p = BankSmsParser.parse(sms, sender: 'blu');
      expect(p.bankName, 'بلوبانک');
      expect(p.direction, CategoryType.expense);
      expect(p.amountToman, 125000);
      expect(p.balanceToman, 8450000);
      expect(p.party, 'سوپرمارکت افق کوروش');
      expect(p.date, const JalaliDate(1405, 3, 20));
    });

    test('parses explicit Toman SMS without dividing by 10', () {
      const sms = '''
ویپاد
واریز وجه: ۲٬۵۰۰٬۰۰۰ تومان
بابت: تسویه پروژه
مانده: ۱۲٬۵۰۰٬۰۰۰ تومان
''';
      final p = BankSmsParser.parse(sms, sender: 'Wepod');
      expect(p.bankName, 'ویپاد');
      expect(p.direction, CategoryType.income);
      expect(p.amountToman, 2500000);
      expect(p.balanceToman, 12500000);
      expect(p.party, 'تسویه پروژه');
    });

    test('rejects OTP dynamic password messages', () {
      const otp = 'بانک سامان: رمز پویا: 482910 مبلغ 1,500,000 ریال کارت 6219****1234';
      expect(BankSmsParser.looksLikeFinancialSms(otp), isFalse);
      final p = BankSmsParser.parse(otp);
      expect(p.isOtpOrIgnore, isTrue);
    });
  });

  group('AutoBookEngine', () {
    test('smartAuto books known account + matching rule directly without queue', () {
      var seq = 0;
      String nextId() => 'id_${++seq}';

      const state = TarazState(
        accounts: [
          Account(
            id: 'acc_blu',
            institution: 'بلوبانک',
            cardLast4: '4321',
            openingDate: JalaliDate(1405, 1, 1),
          ),
        ],
        categories: DefaultCatalog.categories,
        smsRules: [
          SmsCategoryRule(
            id: 'r1',
            direction: CategoryType.expense,
            term: 'کافه لمیز',
            categoryId: 'exp_cafe',
          ),
        ],
      );

      const raw = RawCapturedMessage(
        sender: 'blu',
        rawText: 'بلوبانک\nبرداشت: 1,800,000 ریال\nپذیرنده: کافه لمیز\nکارت: 6219****4321\nمانده: 10,000,000 ریال\n1405/04/15',
        receivedAtMs: 1780000000000,
        channel: 'sms_direct',
      );

      final res = AutoBookEngine.processIncoming(
        messages: const [raw],
        state: state,
        idGenerator: nextId,
      );

      expect(res.autoBookedCount, 1);
      expect(res.queuedForReviewCount, 0);
      expect(res.nextState.transactions.length, 1);
      final tx = res.nextState.transactions.first;
      expect(tx.accountId, 'acc_blu');
      expect(tx.categoryId, 'exp_cafe');
      expect(tx.amount, 180000);
      expect(tx.source, 'auto_sms');
      expect(AccountingEngine.accountBalance('acc_blu', res.nextState.transactions), -180000);
      expect(res.nextState.accounts.first.lastBankBalance, 1000000);
    });

    test('reviewFirst mode sends messages to review queue instead of auto-booking', () {
      var seq = 0;
      const state = TarazState(
        accounts: [
          Account(id: 'acc_blu', institution: 'بلوبانک', openingDate: JalaliDate(1405, 1, 1)),
        ],
        categories: DefaultCatalog.categories,
        settings: TarazSettings(smsMode: SmsAutomationMode.reviewFirst),
      );
      const raw = RawCapturedMessage(
        sender: 'blu',
        rawText: 'بلوبانک\nخرید: 500,000 ریال\n1405/04/15',
        receivedAtMs: 1780000000000,
      );

      final res = AutoBookEngine.processIncoming(
        messages: const [raw],
        state: state,
        idGenerator: () => 'q_${++seq}',
      );
      expect(res.autoBookedCount, 0);
      expect(res.queuedForReviewCount, 1);
      expect(res.nextState.smsQueue.length, 1);
    });
  });
}
