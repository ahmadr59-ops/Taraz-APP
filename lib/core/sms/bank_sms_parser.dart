import '../calendar/jalali_date.dart';
import '../domain/models.dart';
import '../utils/persian_format.dart';

class RawCapturedMessage {
  final String sender;
  final String rawText;
  final int receivedAtMs;
  final String channel; // sms_direct | notification | share_sheet | manual_paste
  final String? nativeId;

  const RawCapturedMessage({
    required this.sender,
    required this.rawText,
    required this.receivedAtMs,
    this.channel = 'manual_paste',
    this.nativeId,
  });
}

class _SmsProfile {
  final String id;
  final String bank;
  final List<String> aliases;
  final RegExp senderRe;
  final RegExp textRe;

  const _SmsProfile({
    required this.id,
    required this.bank,
    this.aliases = const <String>[],
    required this.senderRe,
    required this.textRe,
  });
}

class BankSmsParser {
  static const String _numPattern = r'(\d{1,3}(?:[,،٬]\d{3})+|\d{4,})';

  static final List<_SmsProfile> _profiles = <_SmsProfile>[
    _SmsProfile(
      id: 'blu',
      bank: 'بلوبانک',
      aliases: const ['بلو', 'سامان'],
      senderRe: RegExp(r'^blu\b|blubank', caseSensitive: false),
      textRe: RegExp(r'بلوبانک|(?:^|\n|\s)بلو(?:\s|:|\n|$)'),
    ),
    _SmsProfile(
      id: 'wepod',
      bank: 'ویپاد',
      aliases: const ['پاسارگاد'],
      senderRe: RegExp(r'wepod', caseSensitive: false),
      textRe: RegExp(r'ویپاد|wepod', caseSensitive: false),
    ),
    _SmsProfile(
      id: 'mehr',
      bank: 'بانک مهر ایران',
      aliases: const ['قرض‌الحسنه مهر', 'مهر'],
      senderRe: RegExp(r'mehr|qmb', caseSensitive: false),
      textRe: RegExp(r'مهر\s*ایران|قرض\s*الحسنه\s*مهر'),
    ),
    _SmsProfile(
      id: 'pasargad',
      bank: 'بانک پاسارگاد',
      senderRe: RegExp(r'pasargad|bpi', caseSensitive: false),
      textRe: RegExp(r'بانک\s*پاسارگاد|پاسارگاد'),
    ),
    _SmsProfile(
      id: 'saderat',
      bank: 'بانک صادرات',
      senderRe: RegExp(r'saderat|bsi', caseSensitive: false),
      textRe: RegExp(r'بانک\s*صادرات|صادرات\s*ایران'),
    ),
    _SmsProfile(
      id: 'sepah',
      bank: 'بانک سپه',
      senderRe: RegExp(r'sepah', caseSensitive: false),
      textRe: RegExp(r'بانک\s*سپه'),
    ),
    _SmsProfile(
      id: 'keshavarzi',
      bank: 'بانک کشاورزی',
      senderRe: RegExp(r'keshavarzi|agribank|bki', caseSensitive: false),
      textRe: RegExp(r'بانک\s*کشاورزی'),
    ),
    _SmsProfile(
      id: 'saman',
      bank: 'بانک سامان',
      senderRe: RegExp(r'saman|sb24', caseSensitive: false),
      textRe: RegExp(r'بانک\s*سامان'),
    ),
    _SmsProfile(
      id: 'parsian',
      bank: 'بانک پارسیان',
      senderRe: RegExp(r'parsian|pec', caseSensitive: false),
      textRe: RegExp(r'بانک\s*پارسیان'),
    ),
    _SmsProfile(
      id: 'maskan',
      bank: 'بانک مسکن',
      senderRe: RegExp(r'maskan', caseSensitive: false),
      textRe: RegExp(r'بانک\s*مسکن'),
    ),
    _SmsProfile(
      id: 'shahr',
      bank: 'بانک شهر',
      senderRe: RegExp(r'shahr', caseSensitive: false),
      textRe: RegExp(r'بانک\s*شهر'),
    ),
    _SmsProfile(
      id: 'resalat',
      bank: 'بانک رسالت',
      senderRe: RegExp(r'resalat', caseSensitive: false),
      textRe: RegExp(r'رسالت'),
    ),
    _SmsProfile(
      id: 'refah',
      bank: 'بانک رفاه',
      senderRe: RegExp(r'refah', caseSensitive: false),
      textRe: RegExp(r'بانک\s*رفاه'),
    ),
    _SmsProfile(
      id: 'tejarat',
      bank: 'بانک تجارت',
      senderRe: RegExp(r'tejarat', caseSensitive: false),
      textRe: RegExp(r'بانک\s*تجارت'),
    ),
    _SmsProfile(
      id: 'mellat',
      bank: 'بانک ملت',
      senderRe: RegExp(r'mellat', caseSensitive: false),
      textRe: RegExp(r'بانک\s*ملت'),
    ),
    _SmsProfile(
      id: 'melli',
      bank: 'بانک ملی',
      senderRe: RegExp(r'melli|bmi', caseSensitive: false),
      textRe: RegExp(r'بانک\s*ملی'),
    ),
    _SmsProfile(
      id: 'enbank',
      bank: 'بانک اقتصاد نوین',
      senderRe: RegExp(r'enbank|novin', caseSensitive: false),
      textRe: RegExp(r'اقتصاد\s*نوین'),
    ),
    _SmsProfile(
      id: 'ayandeh',
      bank: 'بانک آینده',
      senderRe: RegExp(r'ayandeh', caseSensitive: false),
      textRe: RegExp(r'بانک\s*آینده'),
    ),
  ];

  static String normalizeSms(String raw) {
    return PersianFormat.toEnDigits(raw)
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('\u200c', ' ')
        .replaceAll('\r', '')
        .trim();
  }

  static int _parseNum(String? s) {
    if (s == null) return 0;
    return int.tryParse(s.replaceAll(RegExp(r'[,،٬\s]'), '')) ?? 0;
  }

  static int _rialToToman(int rial) => rial > 0 ? (rial / 10).round() : 0;

  static String fnv1aHash(String input) {
    var h = 0x811c9dc5;
    for (var i = 0; i < input.length; i++) {
      h ^= input.codeUnitAt(i);
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  static bool looksLikeFinancialSms(String raw) {
    final t = normalizeSms(raw);
    if (isOtpMessage(t)) return false;
    final hasAmount = RegExp(r'\d[\d,٬]{2,}').hasMatch(t);
    final hasKeyword = RegExp(
      r'(برداشت|واریز|مبلغ|خرید|انتقال|کسر|پرداخت|بدهکار|بستانکار|(?:^|\n|:)\s*[+\-]\s*\d)',
      multiLine: true,
    ).hasMatch(t);
    return hasAmount && hasKeyword;
  }

  static bool isOtpMessage(String normalized) {
    if (!RegExp(r'رمز\s*پویا|رمز\s*دوم|پویا|کد\s*(?:تایید|تأیید|فعال|ورود)|OTP', caseSensitive: false)
        .hasMatch(normalized)) {
      return false;
    }
    // If it explicitly says "رمز پویا" or "کد تایید" without a real balance line, treat as OTP
    final hasBalance = RegExp(r'(?:مانده|موجودی)\s*:?\s*\d').hasMatch(normalized);
    return !hasBalance;
  }

  static String _cleanParty(String? raw) {
    if (raw == null) return '';
    var c = raw
        .split(RegExp(
          r'\s+(?:در\s+تاریخ|تاریخ|مورخ|ساعت|مبلغ|مانده|موجودی|کارت|حساب|سپرده|شماره|پیگیری|رهگیری|بابت)(?=\s|:|$)',
        ))
        .first;
    c = c
        .replaceAll(RegExp(r'^[\s:\-_*#«»"()\[\]]+|[\s:\-_*#«»"()\[\].،,;؛]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (c.length < 2 || c.length > 60) return '';
    if (!RegExp(r'[آ-یa-zA-Z]').hasMatch(c)) return '';
    if (RegExp(r'^ir\d{10,}', caseSensitive: false).hasMatch(c.replaceAll(' ', ''))) return '';
    if (RegExp(r'\d{4}\s*\*+\s*\d{4}').hasMatch(c)) return '';
    if (RegExp(r'^\d[\d.\-/\s]+$').hasMatch(c)) return '';
    if (RegExp(
      r'^(?:حساب|سپرده|کارت|شبا|پایا|ساتنا|پل|سحاب|شتاب|اینترنتی|خرید|برداشت|واریز|انتقال|موفق|نامشخص|ندارد|بانک|خودپرداز|پایانه)$',
      caseSensitive: false,
    ).hasMatch(c)) {
      return '';
    }
    return c;
  }

  static String extractParty(String normalized) {
    final patterns = <RegExp>[
      RegExp(r'(?:نام\s*پذیرنده|پذیرنده|فروشگاه|درگاه|پایانه\s*فروش)\s*[:\-]\s*([^\n\r|،,;؛]+)'),
      RegExp(
        r'(?:^|\n)\s*خرید(?:\s+اینترنتی|\s+کارت|\s+با\s+کارت)?\s+از\s+(?!(?:حساب|سپرده|کارت|طریق)(?=\s|:|$)|(?:درگاه|پایانه)\s*$)([^\n\r|،,;؛]+)',
      ),
      RegExp(r'(?:واریز\s*کننده|فرستنده|گیرنده|ذینفع|به\s*نام|توسط|از\s*طرف)\s*[:\-]\s*([^\n\r|،,;؛]+)'),
      RegExp(r'(?:^|\n)\s*(?:بابت|شرح)\s*[:\-]\s*([^\n\r|،,;؛]+)'),
    ];
    for (final re in patterns) {
      final m = re.firstMatch(normalized);
      if (m != null) {
        final clean = _cleanParty(m.group(1));
        if (clean.isNotEmpty) return clean;
      }
    }
    return '';
  }

  static ParsedSmsSummary parse(
    String raw, {
    String sender = '',
    JalaliDate? referenceDate,
  }) {
    final t = normalizeSms(raw);
    final ref = referenceDate ?? JalaliDate.today();

    _SmsProfile? profile;
    for (final p in _profiles) {
      if (sender.isNotEmpty && p.senderRe.hasMatch(sender)) {
        profile = p;
        break;
      }
    }
    profile ??= _profiles.where((p) => p.textRe.hasMatch(t)).firstOrNull;
    final bank = profile?.bank ?? '';

    var amount = 0;
    CategoryType? direction;
    var amountUnit = '';

    // 1) Explicit +/- sign near amount
    final signRe = RegExp(
      '(?:^|\\n|کارت|حساب|سپرده|:)\\s*([+-])\\s*$_numPattern(\\s*(?:تومان|ریال))?|$_numPattern\\s*([+-])(?=\\s|\$)',
      multiLine: true,
    );
    final signMatch = signRe.firstMatch(t);
    if (signMatch != null) {
      amount = _parseNum(signMatch.group(2) ?? signMatch.group(4));
      final sign = signMatch.group(1) ?? signMatch.group(5);
      direction = sign == '+' ? CategoryType.income : CategoryType.expense;
      amountUnit = (signMatch.group(3) ?? '').trim();
    }

    // 2) Labeled amount
    if (amount == 0) {
      final labelRe = RegExp(
        '(?:مبلغ(?:\\s*تراکنش)?|برداشت(?:\\s*(?:پول|وجه))?|واریز(?:\\s*(?:پول|وجه))?|خرید|انتقال(?:\\s*(?:پول|وجه))?|کسر)\\s*:?\\s*$_numPattern(\\s*(?:تومان|ریال))?',
      );
      final lm = labelRe.firstMatch(t);
      if (lm != null) {
        amount = _parseNum(lm.group(1));
        amountUnit = (lm.group(2) ?? '').trim();
      }
    }

    // 2b) Conversational neobank line ("1,250,000 ریال از حساب شما کسر شد")
    if (amount == 0) {
      final convRe = RegExp('$_numPattern\\s*(تومان|ریال)');
      for (final line in t.split('\n')) {
        if (RegExp(r'مانده|موجودی|کارمزد').hasMatch(line)) continue;
        final cm = convRe.firstMatch(line);
        if (cm != null) {
          amount = _parseNum(cm.group(1));
          amountUnit = cm.group(2) ?? '';
          break;
        }
      }
    }

    // 3) Direction keywords
    if (direction == null) {
      final incIdx = t.indexOf(RegExp(r'واریز|بستانکار|دریافت'));
      final expIdx = t.indexOf(RegExp(r'خرید|برداشت|کسر|پرداخت|بدهکار'));
      if (incIdx >= 0 && (expIdx < 0 || incIdx < expIdx)) {
        direction = CategoryType.income;
      } else if (expIdx >= 0) {
        direction = CategoryType.expense;
      } else if (t.contains('مقصد') && RegExp(r'مبدأ|مبدا').hasMatch(t)) {
        direction = CategoryType.expense;
      }
    }

    // 4) Balance
    int? bal;
    var balUnit = '';
    final balRe = RegExp(
      '(?:مانده|موجودی)(?:\\s*(?:حساب|سپرده|قابل\\s*برداشت))?\\s*:?\\s*(-)?\\s*$_numPattern(\\s*(?:تومان|ریال))?',
    );
    final balMatch = balRe.firstMatch(t);
    if (balMatch != null) {
      final rawBal = _parseNum(balMatch.group(2));
      bal = (balMatch.group(1) != null) ? -rawBal : rawBal;
      balUnit = (balMatch.group(3) ?? '').trim();
    }

    // 5) Rial -> Toman normalization
    final defaultToman = t.contains('تومان') && !t.contains('ریال');
    final amtIsToman = amountUnit.isNotEmpty
        ? amountUnit == 'تومان'
        : (defaultToman || (t.contains('تومان') && amountUnit != 'ریال'));
    final balIsToman = balUnit.isNotEmpty
        ? balUnit == 'تومان'
        : (defaultToman || (t.contains('تومان') && balUnit != 'ریال'));

    if (!amtIsToman) amount = _rialToToman(amount);
    if (bal != null && !balIsToman) {
      final sign = bal < 0 ? -1 : 1;
      bal = sign * _rialToToman(bal.abs());
    }

    // 6) Jalali Date & Time
    JalaliDate? parsedDate;
    var guessed = false;
    final fullDate = RegExp(r'(1[34]\d{2})[/\-](\d{1,2})[/\-](\d{1,2})').firstMatch(t);
    if (fullDate != null) {
      final y = int.parse(fullDate.group(1)!);
      final m = int.parse(fullDate.group(2)!);
      final d = int.parse(fullDate.group(3)!);
      if (JalaliDate.isValid(y, m, d)) parsedDate = JalaliDate(y, m, d);
    }
    if (parsedDate == null) {
      final yyDate = RegExp(r'(?:^|[^\d/])(\d{2})/(\d{2})/(\d{2})(?![\d/])').firstMatch(t);
      if (yyDate != null) {
        final y = 1400 + int.parse(yyDate.group(1)!);
        final m = int.parse(yyDate.group(2)!);
        final d = int.parse(yyDate.group(3)!);
        if (JalaliDate.isValid(y, m, d)) parsedDate = JalaliDate(y, m, d);
      }
    }
    if (parsedDate == null) {
      final mdDate = RegExp(r'(?:^|[\s:])(\d{2})/(\d{2})(?=[\s_\-]|$)', multiLine: true).firstMatch(t);
      if (mdDate != null) {
        final m = int.parse(mdDate.group(1)!);
        final d = int.parse(mdDate.group(2)!);
        final y = (m > ref.month || (m == ref.month && d > ref.day)) ? ref.year - 1 : ref.year;
        if (JalaliDate.isValid(y, m, d)) parsedDate = JalaliDate(y, m, d);
      }
    }
    if (parsedDate == null) {
      final trackDate = RegExp(r'(?:رهگیری|پیگیری)\s*(?:بانک\s*مرکزی)?\s*:\s*(14\d{2})(\d{2})(\d{2})\d{6,}').firstMatch(t);
      if (trackDate != null) {
        final y = int.parse(trackDate.group(1)!);
        final m = int.parse(trackDate.group(2)!);
        final d = int.parse(trackDate.group(3)!);
        if (JalaliDate.isValid(y, m, d)) parsedDate = JalaliDate(y, m, d);
      }
    }
    if (parsedDate == null) {
      parsedDate = ref;
      guessed = true;
    }

    var time = '';
    final timeMatch = RegExp(r'(\d{1,2}):(\d{2})(?::\d{2})?').firstMatch(t);
    if (timeMatch != null) {
      time = '${timeMatch.group(1)!.padLeft(2, '0')}:${timeMatch.group(2)}';
    }

    // 7) Account Identity Keys & Counterparty Numbers
    final ownKeys = <String>{};
    final others = <String>{};

    final cardMatch = RegExp(r'(\d{4})\s*\*{2,}\s*(\d{4})').firstMatch(t);
    if (cardMatch != null) {
      final pair = <String>[cardMatch.group(1)!, cardMatch.group(2)!]..sort();
      ownKeys.add('c:${pair[0]}-${pair[1]}');
      ownKeys.add('last4:${cardMatch.group(2)!}');
      ownKeys.add('last4:${cardMatch.group(1)!}');
    }

    final ownAccMatch = RegExp(r'(?:^|\n)\s*(?:شماره\s*)?(?:حساب|سپرده)\s*:?\s*(\d[\d.\-]{7,})', multiLine: true)
            .firstMatch(t) ??
        RegExp(r'(?:برداشت|واریز|کسر)\s+(?:از|به)\s*(?:حساب|سپرده)?\s*:?\s*(\d[\d.\-]{7,})').firstMatch(t) ??
        RegExp(r'^\s*(\d{1,3}\.\d{4,}\.\d{1,3})\s*$', multiLine: true).firstMatch(t);
    if (ownAccMatch != null) {
      ownKeys.add('a:${ownAccMatch.group(1)!.replaceAll(RegExp(r'\D'), '')}');
    }

    for (final nm in RegExp(r'\d[\d.\-]{7,}\d').allMatches(t)) {
      final rawNum = nm.group(0)!;
      if (RegExp(r'^1[34]\d{2}[/\-]').hasMatch(rawNum)) continue;
      final digits = rawNum.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 8 && !ownKeys.any((k) => k.endsWith(digits))) {
        others.add(digits);
      }
    }

    final isOtp = isOtpMessage(t);
    if (isOtp) {
      amount = 0;
      direction = null;
    }
    final party = isOtp ? '' : extractParty(t);
    final hash = fnv1aHash('${sender.trim().toLowerCase()}|$t');

    return ParsedSmsSummary(
      profileId: profile?.id ?? '',
      bankName: bank,
      direction: direction,
      amountToman: amount,
      balanceToman: bal,
      party: party,
      date: parsedDate,
      time: time,
      dateGuessed: guessed,
      ownKeys: ownKeys.toList(),
      counterpartyNumbers: others.toList(),
      isOtpOrIgnore: isOtp,
      hash: hash,
    );
  }

  static List<RawCapturedMessage> splitBatchText(String text, {String channel = 'manual_paste'}) {
    final normalized = text.replaceAll('\r', '').trim();
    if (normalized.isEmpty) return const <RawCapturedMessage>[];
    final now = DateTime.now().millisecondsSinceEpoch;

    final sepChunks = normalized
        .split(RegExp(r'^\s*[-—–_=ـ]{3,}\s*$', multiLine: true))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    if (sepChunks.length > 1 && sepChunks.every(looksLikeFinancialSms)) {
      return sepChunks
          .map((b) => RawCapturedMessage(sender: '', rawText: b, receivedAtMs: now, channel: channel))
          .toList();
    }

    final blankBlocks = normalized
        .split(RegExp(r'\n\s*\n+'))
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();
    if (blankBlocks.length > 1 && blankBlocks.every(looksLikeFinancialSms)) {
      return blankBlocks
          .map((b) => RawCapturedMessage(sender: '', rawText: b, receivedAtMs: now, channel: channel))
          .toList();
    }

    return <RawCapturedMessage>[
      RawCapturedMessage(sender: '', rawText: normalized, receivedAtMs: now, channel: channel),
    ];
  }
}
