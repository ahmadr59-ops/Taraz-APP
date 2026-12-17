import '../calendar/jalali_date.dart';
import '../utils/persian_format.dart';

enum AccountKind {
  bank('بانکی', 'bank'),
  cash('نقدی / کیف‌پول', 'cash'),
  savings('پس‌انداز', 'savings'),
  investment('سرمایه‌گذاری', 'investment'),
  credit('اعتباری', 'credit');

  final String faLabel;
  final String wire;
  const AccountKind(this.faLabel, this.wire);

  static AccountKind fromWire(String? wire) =>
      AccountKind.values.firstWhere((e) => e.wire == wire, orElse: () => AccountKind.bank);
}

enum CategoryType {
  income('درآمد', 'income'),
  expense('هزینه', 'expense');

  final String faLabel;
  final String wire;
  const CategoryType(this.faLabel, this.wire);

  static CategoryType fromWire(String? wire) =>
      wire == 'income' ? CategoryType.income : CategoryType.expense;
}

enum TransactionNature {
  operating('operating'),
  transfer('transfer'),
  opening('opening'),
  loanDisbursement('loanDisbursement'),
  loanPrincipal('loanPrincipal'),
  loanUnsplit('loanUnsplit'),
  revaluation('revaluation');

  final String wire;
  const TransactionNature(this.wire);

  static TransactionNature fromWire(String? wire) =>
      TransactionNature.values.firstWhere((e) => e.wire == wire, orElse: () => TransactionNature.operating);
}

enum ExpenseUse {
  current('هزینه جاری', 'current'),
  durable('خرید بادوام', 'durable');

  final String faLabel;
  final String wire;
  const ExpenseUse(this.faLabel, this.wire);

  static ExpenseUse fromWire(String? wire) =>
      wire == 'durable' ? ExpenseUse.durable : ExpenseUse.current;
}

enum LoanTrackingMode {
  simple('simple'),
  amortized('amortized');

  final String wire;
  const LoanTrackingMode(this.wire);

  static LoanTrackingMode fromWire(String? wire) =>
      wire == 'amortized' ? LoanTrackingMode.amortized : LoanTrackingMode.simple;
}

enum LoanDueStatus {
  paid('پرداخت‌شده'),
  partial('پرداخت ناقص'),
  overdue('معوق'),
  dueToday('سررسید امروز'),
  future('آینده');

  final String faLabel;
  const LoanDueStatus(this.faLabel);
}

enum BudgetPaceState {
  onTrack('هم‌گام با آهنگ ماه'),
  fast('تندتر از آهنگ ماه'),
  slow('کندتر از آهنگ ماه'),
  over('عبور از سقف بودجه'),
  done('پایان دوره'),
  future('ماه آینده');

  final String faLabel;
  const BudgetPaceState(this.faLabel);
}

enum RecurringFrequency {
  weekly('هفتگی', 'weekly'),
  monthly('ماهانه', 'monthly'),
  yearly('سالانه', 'yearly');

  final String faLabel;
  final String wire;
  const RecurringFrequency(this.faLabel, this.wire);

  static RecurringFrequency fromWire(String? wire) =>
      RecurringFrequency.values.firstWhere((e) => e.wire == wire, orElse: () => RecurringFrequency.monthly);
}

enum SmsAutomationMode {
  smartAuto('هوشمند (ثبت خودکار موارد قطعی، بررسی موارد جدید)', 'smartAuto'),
  fullAuto('کاملاً خودکار با دسته پیش‌فرض', 'fullAuto'),
  reviewFirst('همیشه تایید دستی در صندوق', 'reviewFirst');

  final String faLabel;
  final String wire;
  const SmsAutomationMode(this.faLabel, this.wire);

  static SmsAutomationMode fromWire(String? wire) =>
      SmsAutomationMode.values.firstWhere((e) => e.wire == wire, orElse: () => SmsAutomationMode.smartAuto);
}

class Account {
  final String id;
  final String institution;
  final String name;
  final AccountKind kind;
  final String currency;
  final String cardLast4;
  final String accountNumberKey;
  final String colorHex;
  final JalaliDate openingDate;
  final String? openingTxId;
  final bool archived;
  final int? lastBankBalance;
  final JalaliDate? lastBankBalanceDate;
  final String? lastBankBalanceTime;
  final bool bankMismatchDismissed;

  const Account({
    required this.id,
    required this.institution,
    this.name = '',
    this.kind = AccountKind.bank,
    this.currency = 'IRT',
    this.cardLast4 = '',
    this.accountNumberKey = '',
    this.colorHex = '#1456A8',
    required this.openingDate,
    this.openingTxId,
    this.archived = false,
    this.lastBankBalance,
    this.lastBankBalanceDate,
    this.lastBankBalanceTime,
    this.bankMismatchDismissed = false,
  });

  String get displayName => name.trim().isEmpty ? institution : '$institution · ${name.trim()}';

  Account copyWith({
    String? id,
    String? institution,
    String? name,
    AccountKind? kind,
    String? currency,
    String? cardLast4,
    String? accountNumberKey,
    String? colorHex,
    JalaliDate? openingDate,
    String? openingTxId,
    bool clearOpeningTxId = false,
    bool? archived,
    int? lastBankBalance,
    JalaliDate? lastBankBalanceDate,
    String? lastBankBalanceTime,
    bool clearLastBankBalance = false,
    bool? bankMismatchDismissed,
  }) {
    return Account(
      id: id ?? this.id,
      institution: institution ?? this.institution,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      currency: currency ?? this.currency,
      cardLast4: cardLast4 ?? this.cardLast4,
      accountNumberKey: accountNumberKey ?? this.accountNumberKey,
      colorHex: colorHex ?? this.colorHex,
      openingDate: openingDate ?? this.openingDate,
      openingTxId: clearOpeningTxId ? null : (openingTxId ?? this.openingTxId),
      archived: archived ?? this.archived,
      lastBankBalance: clearLastBankBalance ? null : (lastBankBalance ?? this.lastBankBalance),
      lastBankBalanceDate: clearLastBankBalance ? null : (lastBankBalanceDate ?? this.lastBankBalanceDate),
      lastBankBalanceTime: clearLastBankBalance ? null : (lastBankBalanceTime ?? this.lastBankBalanceTime),
      bankMismatchDismissed: bankMismatchDismissed ?? this.bankMismatchDismissed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'institution': institution,
        'name': name,
        'kind': kind.wire,
        'currency': currency,
        'cardLast4': cardLast4,
        'accountNumberKey': accountNumberKey,
        'colorHex': colorHex,
        'openingDate': openingDate.toJson(),
        'openingTxId': openingTxId,
        'archived': archived,
        'lastBankBalance': lastBankBalance,
        'lastBankBalanceDate': lastBankBalanceDate?.toJson(),
        'lastBankBalanceTime': lastBankBalanceTime,
        'bankMismatchDismissed': bankMismatchDismissed,
      };

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: json['id'] as String,
      institution: (json['institution'] as String?) ?? 'بانک',
      name: (json['name'] as String?) ?? '',
      kind: AccountKind.fromWire(json['kind'] as String?),
      currency: (json['currency'] as String?) ?? 'IRT',
      cardLast4: (json['cardLast4'] as String?) ?? '',
      accountNumberKey: (json['accountNumberKey'] as String?) ?? '',
      colorHex: (json['colorHex'] as String?) ?? '#1456A8',
      openingDate: json['openingDate'] is Map<String, dynamic>
          ? JalaliDate.fromJson(json['openingDate'] as Map<String, dynamic>)
          : JalaliDate.today(),
      openingTxId: json['openingTxId'] as String?,
      archived: (json['archived'] as bool?) ?? false,
      lastBankBalance: (json['lastBankBalance'] as num?)?.toInt(),
      lastBankBalanceDate: json['lastBankBalanceDate'] is Map<String, dynamic>
          ? JalaliDate.fromJson(json['lastBankBalanceDate'] as Map<String, dynamic>)
          : null,
      lastBankBalanceTime: json['lastBankBalanceTime'] as String?,
      bankMismatchDismissed: (json['bankMismatchDismissed'] as bool?) ?? false,
    );
  }
}

class Category {
  final String id;
  final String name;
  final CategoryType type;
  final String iconKey;
  final String colorHex;
  final bool archived;

  const Category({
    required this.id,
    required this.name,
    required this.type,
    this.iconKey = 'more',
    this.colorHex = '#1456A8',
    this.archived = false,
  });

  Category copyWith({
    String? id,
    String? name,
    CategoryType? type,
    String? iconKey,
    String? colorHex,
    bool? archived,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      archived: archived ?? this.archived,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'type': type.wire,
        'iconKey': iconKey,
        'colorHex': colorHex,
        'archived': archived,
      };

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? 'سایر',
      type: CategoryType.fromWire(json['type'] as String?),
      iconKey: (json['iconKey'] as String?) ?? 'more',
      colorHex: (json['colorHex'] as String?) ?? '#65728C',
      archived: (json['archived'] as bool?) ?? false,
    );
  }
}

class TransactionRecord {
  final String id;
  final CategoryType direction;
  final TransactionNature nature;
  final String categoryId;
  final int amount;
  final String description;
  final JalaliDate date;
  final String? accountId;
  final String? transferId;
  final String? transferFeeFor;
  final String? loanId;
  final String? installmentId;
  final List<LoanAllocation>? dueAllocations;
  final String? recurringId;
  final ExpenseUse expenseUse;
  final bool isBalanceCorrection;
  final String source; // manual | auto_sms | sms_review | batch_import | system
  final String? smsHash;
  final String? smsRaw;
  final String? smsSender;
  final int createdAtMs;

  const TransactionRecord({
    required this.id,
    required this.direction,
    required this.nature,
    required this.categoryId,
    required this.amount,
    this.description = '',
    required this.date,
    this.accountId,
    this.transferId,
    this.transferFeeFor,
    this.loanId,
    this.installmentId,
    this.dueAllocations,
    this.recurringId,
    this.expenseUse = ExpenseUse.current,
    this.isBalanceCorrection = false,
    this.source = 'manual',
    this.smsHash,
    this.smsRaw,
    this.smsSender,
    required this.createdAtMs,
  });

  bool get isIncome => direction == CategoryType.income;
  bool get isExpense => direction == CategoryType.expense;
  bool get isPnL => nature == TransactionNature.operating;
  bool get isTransfer => nature == TransactionNature.transfer && transferId != null;
  bool get isOpening => nature == TransactionNature.opening;

  List<String> get hashtags => extractHashtags(description);

  TransactionRecord copyWith({
    String? id,
    CategoryType? direction,
    TransactionNature? nature,
    String? categoryId,
    int? amount,
    String? description,
    JalaliDate? date,
    String? accountId,
    bool clearAccountId = false,
    String? transferId,
    String? transferFeeFor,
    String? loanId,
    String? installmentId,
    List<LoanAllocation>? dueAllocations,
    String? recurringId,
    ExpenseUse? expenseUse,
    bool? isBalanceCorrection,
    String? source,
    String? smsHash,
    String? smsRaw,
    String? smsSender,
    int? createdAtMs,
  }) {
    return TransactionRecord(
      id: id ?? this.id,
      direction: direction ?? this.direction,
      nature: nature ?? this.nature,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      description: description ?? this.description,
      date: date ?? this.date,
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      transferId: transferId ?? this.transferId,
      transferFeeFor: transferFeeFor ?? this.transferFeeFor,
      loanId: loanId ?? this.loanId,
      installmentId: installmentId ?? this.installmentId,
      dueAllocations: dueAllocations ?? this.dueAllocations,
      recurringId: recurringId ?? this.recurringId,
      expenseUse: expenseUse ?? this.expenseUse,
      isBalanceCorrection: isBalanceCorrection ?? this.isBalanceCorrection,
      source: source ?? this.source,
      smsHash: smsHash ?? this.smsHash,
      smsRaw: smsRaw ?? this.smsRaw,
      smsSender: smsSender ?? this.smsSender,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'direction': direction.wire,
        'nature': nature.wire,
        'categoryId': categoryId,
        'amount': amount,
        'description': description,
        'date': date.toJson(),
        'accountId': accountId,
        'transferId': transferId,
        'transferFeeFor': transferFeeFor,
        'loanId': loanId,
        'installmentId': installmentId,
        'dueAllocations': dueAllocations?.map((e) => e.toJson()).toList(),
        'recurringId': recurringId,
        'expenseUse': expenseUse.wire,
        'isBalanceCorrection': isBalanceCorrection,
        'source': source,
        'smsHash': smsHash,
        'smsRaw': smsRaw,
        'smsSender': smsSender,
        'createdAtMs': createdAtMs,
      };

  factory TransactionRecord.fromJson(Map<String, dynamic> json) {
    final allocRaw = json['dueAllocations'] as List<dynamic>?;
    return TransactionRecord(
      id: json['id'] as String,
      direction: CategoryType.fromWire(json['direction'] as String?),
      nature: TransactionNature.fromWire(json['nature'] as String?),
      categoryId: (json['categoryId'] as String?) ?? 'exp_other',
      amount: ((json['amount'] as num?)?.toInt() ?? 0).abs(),
      description: (json['description'] as String?) ?? '',
      date: json['date'] is Map<String, dynamic>
          ? JalaliDate.fromJson(json['date'] as Map<String, dynamic>)
          : JalaliDate.today(),
      accountId: json['accountId'] as String?,
      transferId: json['transferId'] as String?,
      transferFeeFor: json['transferFeeFor'] as String?,
      loanId: json['loanId'] as String?,
      installmentId: json['installmentId'] as String?,
      dueAllocations: allocRaw
          ?.whereType<Map<String, dynamic>>()
          .map(LoanAllocation.fromJson)
          .toList(),
      recurringId: json['recurringId'] as String?,
      expenseUse: ExpenseUse.fromWire(json['expenseUse'] as String?),
      isBalanceCorrection: (json['isBalanceCorrection'] as bool?) ?? false,
      source: (json['source'] as String?) ?? 'manual',
      smsHash: json['smsHash'] as String?,
      smsRaw: json['smsRaw'] as String?,
      smsSender: json['smsSender'] as String?,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class LoanAllocation {
  final String dueId;
  final int amount;

  const LoanAllocation({required this.dueId, required this.amount});

  Map<String, dynamic> toJson() => <String, dynamic>{'dueId': dueId, 'amount': amount};

  factory LoanAllocation.fromJson(Map<String, dynamic> json) => LoanAllocation(
        dueId: json['dueId'] as String,
        amount: (json['amount'] as num?)?.toInt() ?? 0,
      );
}

class LoanScheduleItem {
  final String id;
  final int number;
  final JalaliDate dueDate;
  final int amount;
  final int interest;

  const LoanScheduleItem({
    required this.id,
    required this.number,
    required this.dueDate,
    required this.amount,
    this.interest = 0,
  });

  LoanScheduleItem copyWith({
    String? id,
    int? number,
    JalaliDate? dueDate,
    int? amount,
    int? interest,
  }) =>
      LoanScheduleItem(
        id: id ?? this.id,
        number: number ?? this.number,
        dueDate: dueDate ?? this.dueDate,
        amount: amount ?? this.amount,
        interest: interest ?? this.interest,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'number': number,
        'dueDate': dueDate.toJson(),
        'amount': amount,
        'interest': interest,
      };

  factory LoanScheduleItem.fromJson(Map<String, dynamic> json) => LoanScheduleItem(
        id: json['id'] as String,
        number: (json['number'] as num?)?.toInt() ?? 1,
        dueDate: JalaliDate.fromJson(json['dueDate'] as Map<String, dynamic>),
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        interest: (json['interest'] as num?)?.toInt() ?? 0,
      );
}

class LoanRecord {
  final String id;
  final String title;
  final String lender;
  final LoanTrackingMode mode;
  final int principalTotal;
  final int remainingPrincipal;
  final int installmentAmount;
  final int defaultInterest;
  final int dueDay;
  final int paidBeforeCount;
  final List<LoanScheduleItem> schedule;
  final String? disbursementTxId;
  final bool active;
  final String note;

  const LoanRecord({
    required this.id,
    required this.title,
    this.lender = '',
    this.mode = LoanTrackingMode.simple,
    this.principalTotal = 0,
    this.remainingPrincipal = 0,
    required this.installmentAmount,
    this.defaultInterest = 0,
    required this.dueDay,
    this.paidBeforeCount = 0,
    this.schedule = const <LoanScheduleItem>[],
    this.disbursementTxId,
    this.active = true,
    this.note = '',
  });

  LoanRecord copyWith({
    String? id,
    String? title,
    String? lender,
    LoanTrackingMode? mode,
    int? principalTotal,
    int? remainingPrincipal,
    int? installmentAmount,
    int? defaultInterest,
    int? dueDay,
    int? paidBeforeCount,
    List<LoanScheduleItem>? schedule,
    String? disbursementTxId,
    bool? active,
    String? note,
  }) =>
      LoanRecord(
        id: id ?? this.id,
        title: title ?? this.title,
        lender: lender ?? this.lender,
        mode: mode ?? this.mode,
        principalTotal: principalTotal ?? this.principalTotal,
        remainingPrincipal: remainingPrincipal ?? this.remainingPrincipal,
        installmentAmount: installmentAmount ?? this.installmentAmount,
        defaultInterest: defaultInterest ?? this.defaultInterest,
        dueDay: dueDay ?? this.dueDay,
        paidBeforeCount: paidBeforeCount ?? this.paidBeforeCount,
        schedule: schedule ?? this.schedule,
        disbursementTxId: disbursementTxId ?? this.disbursementTxId,
        active: active ?? this.active,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'lender': lender,
        'mode': mode.wire,
        'principalTotal': principalTotal,
        'remainingPrincipal': remainingPrincipal,
        'installmentAmount': installmentAmount,
        'defaultInterest': defaultInterest,
        'dueDay': dueDay,
        'paidBeforeCount': paidBeforeCount,
        'schedule': schedule.map((e) => e.toJson()).toList(),
        'disbursementTxId': disbursementTxId,
        'active': active,
        'note': note,
      };

  factory LoanRecord.fromJson(Map<String, dynamic> json) => LoanRecord(
        id: json['id'] as String,
        title: (json['title'] as String?) ?? 'اقساط',
        lender: (json['lender'] as String?) ?? '',
        mode: LoanTrackingMode.fromWire(json['mode'] as String?),
        principalTotal: (json['principalTotal'] as num?)?.toInt() ?? 0,
        remainingPrincipal: (json['remainingPrincipal'] as num?)?.toInt() ?? 0,
        installmentAmount: (json['installmentAmount'] as num?)?.toInt() ?? 0,
        defaultInterest: (json['defaultInterest'] as num?)?.toInt() ?? 0,
        dueDay: (json['dueDay'] as num?)?.toInt() ?? 1,
        paidBeforeCount: (json['paidBeforeCount'] as num?)?.toInt() ?? 0,
        schedule: (json['schedule'] as List<dynamic>?)
                ?.whereType<Map<String, dynamic>>()
                .map(LoanScheduleItem.fromJson)
                .toList() ??
            const <LoanScheduleItem>[],
        disbursementTxId: json['disbursementTxId'] as String?,
        active: (json['active'] as bool?) ?? true,
        note: (json['note'] as String?) ?? '',
      );
}

class RecurringRule {
  final String id;
  final CategoryType direction;
  final String categoryId;
  final int amount;
  final String title;
  final String? accountId;
  final RecurringFrequency frequency;
  final int dayOfPeriod; // 1..31 for monthly/yearly, 1..7 for weekly
  final bool active;

  const RecurringRule({
    required this.id,
    required this.direction,
    required this.categoryId,
    required this.amount,
    required this.title,
    this.accountId,
    this.frequency = RecurringFrequency.monthly,
    required this.dayOfPeriod,
    this.active = true,
  });

  RecurringRule copyWith({
    String? id,
    CategoryType? direction,
    String? categoryId,
    int? amount,
    String? title,
    String? accountId,
    RecurringFrequency? frequency,
    int? dayOfPeriod,
    bool? active,
  }) =>
      RecurringRule(
        id: id ?? this.id,
        direction: direction ?? this.direction,
        categoryId: categoryId ?? this.categoryId,
        amount: amount ?? this.amount,
        title: title ?? this.title,
        accountId: accountId ?? this.accountId,
        frequency: frequency ?? this.frequency,
        dayOfPeriod: dayOfPeriod ?? this.dayOfPeriod,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'direction': direction.wire,
        'categoryId': categoryId,
        'amount': amount,
        'title': title,
        'accountId': accountId,
        'frequency': frequency.wire,
        'dayOfPeriod': dayOfPeriod,
        'active': active,
      };

  factory RecurringRule.fromJson(Map<String, dynamic> json) => RecurringRule(
        id: json['id'] as String,
        direction: CategoryType.fromWire(json['direction'] as String?),
        categoryId: (json['categoryId'] as String?) ?? 'exp_bills',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        title: (json['title'] as String?) ?? 'تراکنش تکرارشونده',
        accountId: json['accountId'] as String?,
        frequency: RecurringFrequency.fromWire(json['frequency'] as String?),
        dayOfPeriod: (json['dayOfPeriod'] as num?)?.toInt() ?? 1,
        active: (json['active'] as bool?) ?? true,
      );
}

class ParsedSmsSummary {
  final String profileId;
  final String bankName;
  final CategoryType? direction;
  final int amountToman;
  final int? balanceToman;
  final String party;
  final JalaliDate date;
  final String time;
  final bool dateGuessed;
  final List<String> ownKeys;
  final List<String> counterpartyNumbers;
  final bool isOtpOrIgnore;
  final String hash;

  const ParsedSmsSummary({
    required this.profileId,
    required this.bankName,
    required this.direction,
    required this.amountToman,
    this.balanceToman,
    this.party = '',
    required this.date,
    this.time = '',
    this.dateGuessed = false,
    this.ownKeys = const <String>[],
    this.counterpartyNumbers = const <String>[],
    this.isOtpOrIgnore = false,
    required this.hash,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profileId': profileId,
        'bankName': bankName,
        'direction': direction?.wire,
        'amountToman': amountToman,
        'balanceToman': balanceToman,
        'party': party,
        'date': date.toJson(),
        'time': time,
        'dateGuessed': dateGuessed,
        'ownKeys': ownKeys,
        'counterpartyNumbers': counterpartyNumbers,
        'isOtpOrIgnore': isOtpOrIgnore,
        'hash': hash,
      };

  factory ParsedSmsSummary.fromJson(Map<String, dynamic> json) => ParsedSmsSummary(
        profileId: (json['profileId'] as String?) ?? '',
        bankName: (json['bankName'] as String?) ?? '',
        direction: json['direction'] == null ? null : CategoryType.fromWire(json['direction'] as String?),
        amountToman: (json['amountToman'] as num?)?.toInt() ?? 0,
        balanceToman: (json['balanceToman'] as num?)?.toInt(),
        party: (json['party'] as String?) ?? '',
        date: json['date'] is Map<String, dynamic>
            ? JalaliDate.fromJson(json['date'] as Map<String, dynamic>)
            : JalaliDate.today(),
        time: (json['time'] as String?) ?? '',
        dateGuessed: (json['dateGuessed'] as bool?) ?? false,
        ownKeys: (json['ownKeys'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const <String>[],
        counterpartyNumbers:
            (json['counterpartyNumbers'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const <String>[],
        isOtpOrIgnore: (json['isOtpOrIgnore'] as bool?) ?? false,
        hash: (json['hash'] as String?) ?? '',
      );
}

class SmsInboxItem {
  final String id;
  final String hash;
  final String sender;
  final String rawText;
  final int receivedAtMs;
  final String channel; // sms_direct | notification | share_sheet | manual_paste
  final ParsedSmsSummary parsed;

  const SmsInboxItem({
    required this.id,
    required this.hash,
    required this.sender,
    required this.rawText,
    required this.receivedAtMs,
    this.channel = 'manual_paste',
    required this.parsed,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'hash': hash,
        'sender': sender,
        'rawText': rawText,
        'receivedAtMs': receivedAtMs,
        'channel': channel,
        'parsed': parsed.toJson(),
      };

  factory SmsInboxItem.fromJson(Map<String, dynamic> json) => SmsInboxItem(
        id: json['id'] as String,
        hash: (json['hash'] as String?) ?? '',
        sender: (json['sender'] as String?) ?? '',
        rawText: (json['rawText'] as String?) ?? '',
        receivedAtMs: (json['receivedAtMs'] as num?)?.toInt() ?? 0,
        channel: (json['channel'] as String?) ?? 'manual_paste',
        parsed: ParsedSmsSummary.fromJson(json['parsed'] as Map<String, dynamic>),
      );
}

class SmsCategoryRule {
  final String id;
  final CategoryType direction;
  final String term;
  final String? accountId;
  final String categoryId;
  final bool enabled;

  const SmsCategoryRule({
    required this.id,
    required this.direction,
    required this.term,
    this.accountId,
    required this.categoryId,
    this.enabled = true,
  });

  SmsCategoryRule copyWith({
    String? id,
    CategoryType? direction,
    String? term,
    String? accountId,
    bool clearAccountId = false,
    String? categoryId,
    bool? enabled,
  }) =>
      SmsCategoryRule(
        id: id ?? this.id,
        direction: direction ?? this.direction,
        term: term ?? this.term,
        accountId: clearAccountId ? null : (accountId ?? this.accountId),
        categoryId: categoryId ?? this.categoryId,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'direction': direction.wire,
        'term': term,
        'accountId': accountId,
        'categoryId': categoryId,
        'enabled': enabled,
      };

  factory SmsCategoryRule.fromJson(Map<String, dynamic> json) => SmsCategoryRule(
        id: json['id'] as String,
        direction: CategoryType.fromWire(json['direction'] as String?),
        term: (json['term'] as String?) ?? '',
        accountId: json['accountId'] as String?,
        categoryId: (json['categoryId'] as String?) ?? '',
        enabled: (json['enabled'] as bool?) ?? true,
      );
}

class TarazSettings {
  final bool onboardingDone;
  final String themeMode; // auto | light | dark
  final bool hideBalances;
  final bool pinEnabled;
  final String? pinHash;
  final String? pinSalt;
  final int autoLockMinutes; // 0=immediate, 1, 2, 5, -1=off
  final bool biometricEnabled;
  final bool screenPrivacySecure; // Android FLAG_SECURE
  final SmsAutomationMode smsMode;
  final String? defaultAccountId;
  final String? supabaseUrl;
  final String? supabaseAnonKey;
  final int lastLocalBackupAtMs;
  final int lastCloudSyncAtMs;

  const TarazSettings({
    this.onboardingDone = false,
    this.themeMode = 'auto',
    this.hideBalances = false,
    this.pinEnabled = false,
    this.pinHash,
    this.pinSalt,
    this.autoLockMinutes = 2,
    this.biometricEnabled = false,
    this.screenPrivacySecure = true,
    this.smsMode = SmsAutomationMode.smartAuto,
    this.defaultAccountId,
    this.supabaseUrl,
    this.supabaseAnonKey,
    this.lastLocalBackupAtMs = 0,
    this.lastCloudSyncAtMs = 0,
  });

  TarazSettings copyWith({
    bool? onboardingDone,
    String? themeMode,
    bool? hideBalances,
    bool? pinEnabled,
    String? pinHash,
    String? pinSalt,
    bool clearPin = false,
    int? autoLockMinutes,
    bool? biometricEnabled,
    bool? screenPrivacySecure,
    SmsAutomationMode? smsMode,
    String? defaultAccountId,
    String? supabaseUrl,
    String? supabaseAnonKey,
    int? lastLocalBackupAtMs,
    int? lastCloudSyncAtMs,
  }) =>
      TarazSettings(
        onboardingDone: onboardingDone ?? this.onboardingDone,
        themeMode: themeMode ?? this.themeMode,
        hideBalances: hideBalances ?? this.hideBalances,
        pinEnabled: clearPin ? false : (pinEnabled ?? this.pinEnabled),
        pinHash: clearPin ? null : (pinHash ?? this.pinHash),
        pinSalt: clearPin ? null : (pinSalt ?? this.pinSalt),
        autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
        biometricEnabled: clearPin ? false : (biometricEnabled ?? this.biometricEnabled),
        screenPrivacySecure: screenPrivacySecure ?? this.screenPrivacySecure,
        smsMode: smsMode ?? this.smsMode,
        defaultAccountId: defaultAccountId ?? this.defaultAccountId,
        supabaseUrl: supabaseUrl ?? this.supabaseUrl,
        supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
        lastLocalBackupAtMs: lastLocalBackupAtMs ?? this.lastLocalBackupAtMs,
        lastCloudSyncAtMs: lastCloudSyncAtMs ?? this.lastCloudSyncAtMs,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'onboardingDone': onboardingDone,
        'themeMode': themeMode,
        'hideBalances': hideBalances,
        'pinEnabled': pinEnabled,
        'pinHash': pinHash,
        'pinSalt': pinSalt,
        'autoLockMinutes': autoLockMinutes,
        'biometricEnabled': biometricEnabled,
        'screenPrivacySecure': screenPrivacySecure,
        'smsMode': smsMode.wire,
        'defaultAccountId': defaultAccountId,
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
        'lastLocalBackupAtMs': lastLocalBackupAtMs,
        'lastCloudSyncAtMs': lastCloudSyncAtMs,
      };

  factory TarazSettings.fromJson(Map<String, dynamic> json) => TarazSettings(
        onboardingDone: (json['onboardingDone'] as bool?) ?? false,
        themeMode: (json['themeMode'] as String?) ?? 'auto',
        hideBalances: (json['hideBalances'] as bool?) ?? false,
        pinEnabled: (json['pinEnabled'] as bool?) ?? false,
        pinHash: json['pinHash'] as String?,
        pinSalt: json['pinSalt'] as String?,
        autoLockMinutes: (json['autoLockMinutes'] as num?)?.toInt() ?? 2,
        biometricEnabled: (json['biometricEnabled'] as bool?) ?? false,
        screenPrivacySecure: (json['screenPrivacySecure'] as bool?) ?? true,
        smsMode: SmsAutomationMode.fromWire(json['smsMode'] as String?),
        defaultAccountId: json['defaultAccountId'] as String?,
        supabaseUrl: json['supabaseUrl'] as String?,
        supabaseAnonKey: json['supabaseAnonKey'] as String?,
        lastLocalBackupAtMs: (json['lastLocalBackupAtMs'] as num?)?.toInt() ?? 0,
        lastCloudSyncAtMs: (json['lastCloudSyncAtMs'] as num?)?.toInt() ?? 0,
      );
}

class TarazState {
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final int savedAtMs;
  final List<Account> accounts;
  final List<Category> categories;
  final List<TransactionRecord> transactions;
  final List<LoanRecord> loans;
  final Map<String, Map<String, int>> budgetMonths; // "1405_1" -> {catId: cap}
  final List<RecurringRule> recurring;
  final List<SmsInboxItem> smsQueue;
  final Map<String, String> learnedSmsKeys; // "c:6037-1234" or "a:0123..." -> accountId
  final Map<String, String> smsCategoryHints; // "accId|expense" -> categoryId
  final Map<String, int> seenSmsHashes; // hash -> timestampMs
  final List<SmsCategoryRule> smsRules;
  final Set<String> dismissedKeys;
  final TarazSettings settings;

  const TarazState({
    this.schemaVersion = currentSchemaVersion,
    this.savedAtMs = 0,
    this.accounts = const <Account>[],
    this.categories = const <Category>[],
    this.transactions = const <TransactionRecord>[],
    this.loans = const <LoanRecord>[],
    this.budgetMonths = const <String, Map<String, int>>{},
    this.recurring = const <RecurringRule>[],
    this.smsQueue = const <SmsInboxItem>[],
    this.learnedSmsKeys = const <String, String>{},
    this.smsCategoryHints = const <String, String>{},
    this.seenSmsHashes = const <String, int>{},
    this.smsRules = const <SmsCategoryRule>[],
    this.dismissedKeys = const <String>{},
    this.settings = const TarazSettings(),
  });

  factory TarazState.initial() => TarazState(
        categories: DefaultCatalog.categories,
        settings: const TarazSettings(),
      );

  TarazState copyWith({
    int? schemaVersion,
    int? savedAtMs,
    List<Account>? accounts,
    List<Category>? categories,
    List<TransactionRecord>? transactions,
    List<LoanRecord>? loans,
    Map<String, Map<String, int>>? budgetMonths,
    List<RecurringRule>? recurring,
    List<SmsInboxItem>? smsQueue,
    Map<String, String>? learnedSmsKeys,
    Map<String, String>? smsCategoryHints,
    Map<String, int>? seenSmsHashes,
    List<SmsCategoryRule>? smsRules,
    Set<String>? dismissedKeys,
    TarazSettings? settings,
  }) =>
      TarazState(
        schemaVersion: schemaVersion ?? this.schemaVersion,
        savedAtMs: savedAtMs ?? this.savedAtMs,
        accounts: accounts ?? this.accounts,
        categories: categories ?? this.categories,
        transactions: transactions ?? this.transactions,
        loans: loans ?? this.loans,
        budgetMonths: budgetMonths ?? this.budgetMonths,
        recurring: recurring ?? this.recurring,
        smsQueue: smsQueue ?? this.smsQueue,
        learnedSmsKeys: learnedSmsKeys ?? this.learnedSmsKeys,
        smsCategoryHints: smsCategoryHints ?? this.smsCategoryHints,
        seenSmsHashes: seenSmsHashes ?? this.seenSmsHashes,
        smsRules: smsRules ?? this.smsRules,
        dismissedKeys: dismissedKeys ?? this.dismissedKeys,
        settings: settings ?? this.settings,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'app': 'taraz',
        'schemaVersion': schemaVersion,
        'savedAtMs': savedAtMs,
        'accounts': accounts.map((e) => e.toJson()).toList(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'loans': loans.map((e) => e.toJson()).toList(),
        'budgetMonths': budgetMonths,
        'recurring': recurring.map((e) => e.toJson()).toList(),
        'smsQueue': smsQueue.map((e) => e.toJson()).toList(),
        'learnedSmsKeys': learnedSmsKeys,
        'smsCategoryHints': smsCategoryHints,
        'seenSmsHashes': seenSmsHashes,
        'smsRules': smsRules.map((e) => e.toJson()).toList(),
        'dismissedKeys': dismissedKeys.toList(),
        'settings': settings.toJson(),
      };

  factory TarazState.fromJson(Map<String, dynamic> json) {
    final bmRaw = json['budgetMonths'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final bm = <String, Map<String, int>>{};
    for (final entry in bmRaw.entries) {
      if (entry.value is Map<String, dynamic>) {
        final inner = <String, int>{};
        for (final ce in (entry.value as Map<String, dynamic>).entries) {
          final v = (ce.value as num?)?.toInt();
          if (v != null && v > 0) inner[ce.key] = v;
        }
        bm[entry.key] = inner;
      }
    }

    final seenRaw = json['seenSmsHashes'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final seen = <String, int>{
      for (final e in seenRaw.entries) e.key: (e.value as num?)?.toInt() ?? 0,
    };

    return TarazState(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
      accounts: (json['accounts'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(Account.fromJson)
              .toList() ??
          const <Account>[],
      categories: (json['categories'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(Category.fromJson)
              .toList() ??
          DefaultCatalog.categories,
      transactions: (json['transactions'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(TransactionRecord.fromJson)
              .toList() ??
          const <TransactionRecord>[],
      loans: (json['loans'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(LoanRecord.fromJson)
              .toList() ??
          const <LoanRecord>[],
      budgetMonths: bm,
      recurring: (json['recurring'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(RecurringRule.fromJson)
              .toList() ??
          const <RecurringRule>[],
      smsQueue: (json['smsQueue'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(SmsInboxItem.fromJson)
              .toList() ??
          const <SmsInboxItem>[],
      learnedSmsKeys: (json['learnedSmsKeys'] as Map<String, dynamic>? ?? const <String, dynamic>{})
          .map((k, v) => MapEntry(k, v.toString())),
      smsCategoryHints: (json['smsCategoryHints'] as Map<String, dynamic>? ?? const <String, dynamic>{})
          .map((k, v) => MapEntry(k, v.toString())),
      seenSmsHashes: seen,
      smsRules: (json['smsRules'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(SmsCategoryRule.fromJson)
              .toList() ??
          const <SmsCategoryRule>[],
      dismissedKeys: (json['dismissedKeys'] as List<dynamic>?)?.map((e) => e.toString()).toSet() ?? const <String>{},
      settings: json['settings'] is Map<String, dynamic>
          ? TarazSettings.fromJson(json['settings'] as Map<String, dynamic>)
          : const TarazSettings(),
    );
  }
}

class InstitutionPreset {
  final String name;
  final String shortTag;
  final String colorHex;
  final AccountKind defaultKind;

  const InstitutionPreset({
    required this.name,
    required this.shortTag,
    required this.colorHex,
    this.defaultKind = AccountKind.bank,
  });
}

class DefaultCatalog {
  static const List<InstitutionPreset> iranianInstitutions = <InstitutionPreset>[
    InstitutionPreset(name: 'بلوبانک', shortTag: 'بلو', colorHex: '#2563EB'),
    InstitutionPreset(name: 'بانک ملی', shortTag: 'ملی', colorHex: '#00733E'),
    InstitutionPreset(name: 'بانک ملت', shortTag: 'ملت', colorHex: '#CE1126'),
    InstitutionPreset(name: 'بانک سامان', shortTag: 'سامان', colorHex: '#0091D5'),
    InstitutionPreset(name: 'بانک پاسارگاد', shortTag: 'پاسارگاد', colorHex: '#5B3A29'),
    InstitutionPreset(name: 'ویپاد', shortTag: 'ویپاد', colorHex: '#4F46E5'),
    InstitutionPreset(name: 'بانک تجارت', shortTag: 'تجارت', colorHex: '#00529B'),
    InstitutionPreset(name: 'بانک صادرات', shortTag: 'صادرات', colorHex: '#C9971F'),
    InstitutionPreset(name: 'بانک سپه', shortTag: 'سپه', colorHex: '#1B3B6F'),
    InstitutionPreset(name: 'بانک کشاورزی', shortTag: 'کشاورزی', colorHex: '#15803D'),
    InstitutionPreset(name: 'بانک مهر ایران', shortTag: 'مهر', colorHex: '#0F766E'),
    InstitutionPreset(name: 'بانک رسالت', shortTag: 'رسالت', colorHex: '#00A99D'),
    InstitutionPreset(name: 'بانک شهر', shortTag: 'شهر', colorHex: '#D0021B'),
    InstitutionPreset(name: 'بانک رفاه', shortTag: 'رفاه', colorHex: '#00838F'),
    InstitutionPreset(name: 'بانک پارسیان', shortTag: 'پارسیان', colorHex: '#7B2D8E'),
    InstitutionPreset(name: 'بانک مسکن', shortTag: 'مسکن', colorHex: '#8C6A3F'),
    InstitutionPreset(name: 'بانک اقتصاد نوین', shortTag: 'اقتصاد نوین', colorHex: '#6D28D9'),
    InstitutionPreset(name: 'بانک آینده', shortTag: 'آینده', colorHex: '#9333EA'),
    InstitutionPreset(name: 'کیف پول نقدی', shortTag: 'نقد', colorHex: '#146C38', defaultKind: AccountKind.cash),
    InstitutionPreset(name: 'حساب پس‌انداز', shortTag: 'پس‌انداز', colorHex: '#4A42B0', defaultKind: AccountKind.savings),
    InstitutionPreset(name: 'سبد سرمایه‌گذاری / طلا', shortTag: 'سرمایه', colorHex: '#B45309', defaultKind: AccountKind.investment),
    InstitutionPreset(name: 'سایر', shortTag: 'سایر', colorHex: '#546E7A'),
  ];

  static const List<Category> categories = <Category>[
    // Income
    Category(id: 'inc_salary', name: 'حقوق و دستمزد', type: CategoryType.income, iconKey: 'briefcase', colorHex: '#1865C2'),
    Category(id: 'inc_business', name: 'کسب‌وکار و پروژه', type: CategoryType.income, iconKey: 'trending_up', colorHex: '#0F6E56'),
    Category(id: 'inc_profit', name: 'سود و بازده سرمایه', type: CategoryType.income, iconKey: 'savings', colorHex: '#146C38'),
    Category(id: 'inc_gift', name: 'هدیه و پاداش', type: CategoryType.income, iconKey: 'gift', colorHex: '#993556'),
    Category(id: 'inc_other', name: 'سایر درآمدها', type: CategoryType.income, iconKey: 'coin', colorHex: '#534AB7'),

    // Expense
    Category(id: 'exp_food', name: 'خوراک و سوپرمارکت', type: CategoryType.expense, iconKey: 'cart', colorHex: '#A32D2D'),
    Category(id: 'exp_cafe', name: 'رستوران و کافه', type: CategoryType.expense, iconKey: 'restaurant', colorHex: '#D85A30'),
    Category(id: 'exp_home', name: 'مسکن و قبوض', type: CategoryType.expense, iconKey: 'home', colorHex: '#854F0B'),
    Category(id: 'exp_transport', name: 'حمل‌ونقل و خودرو', type: CategoryType.expense, iconKey: 'car', colorHex: '#534AB7'),
    Category(id: 'exp_health', name: 'سلامت و درمان', type: CategoryType.expense, iconKey: 'health', colorHex: '#993556'),
    Category(id: 'exp_shopping', name: 'خرید و پوشاک', type: CategoryType.expense, iconKey: 'bag', colorHex: '#0F6E56'),
    Category(id: 'exp_edu', name: 'آموزش و اشتراک‌ها', type: CategoryType.expense, iconKey: 'book', colorHex: '#1865C2'),
    Category(id: 'exp_fun', name: 'تفریح و سفر', type: CategoryType.expense, iconKey: 'plane', colorHex: '#00838F'),
    Category(id: 'exp_loan', name: 'قسط و کارمزد وام', type: CategoryType.expense, iconKey: 'coin', colorHex: '#8C4A2F'),
    Category(id: 'exp_other', name: 'سایر هزینه‌ها', type: CategoryType.expense, iconKey: 'more', colorHex: '#65728C'),
  ];

  static const Map<String, String> systemCategoryLabels = <String, String>{
    'sys_transfer': 'انتقال بین حساب‌ها',
    'sys_opening': 'موجودی اولیه',
    'sys_bank_fee': 'کارمزد بانکی',
    'sys_loan_disbursement': 'دریافت وام',
    'sys_loan_principal': 'بازپرداخت اصل وام',
    'sys_loan_unsplit': 'پرداخت قسط',
    'sys_revaluation': 'تعدیل ارزش / هم‌ترازی',
  };
}

List<String> extractHashtags(String text) {
  if (!text.contains('#')) return const <String>[];
  final re = RegExp(
    r'(?:^|[\s،,;؛(\[«])#([\p{L}\p{N}_\-‌]{2,40})',
    unicode: true,
  );
  final seen = <String>{};
  final result = <String>[];
  for (final m in re.allMatches(text)) {
    final raw = (m.group(1) ?? '').replaceAll(RegExp(r'^[\-_‌]+|[\-_‌]+$'), '');
    final key = PersianFormat.normalizeText(raw).replaceAll(' ', '_');
    if (key.length >= 2 && seen.add(key)) {
      result.add(raw);
    }
  }
  return result;
}
