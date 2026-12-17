import '../calendar/jalali_date.dart';
import '../domain/accounting_engine.dart';
import '../domain/models.dart';
import '../utils/persian_format.dart';
import 'bank_sms_parser.dart';

class AutoBookBatchResult {
  final TarazState nextState;
  final int autoBookedCount;
  final int queuedForReviewCount;
  final int duplicateSkippedCount;
  final int otpSkippedCount;
  final List<String> autoBookedSummaries;

  const AutoBookBatchResult({
    required this.nextState,
    required this.autoBookedCount,
    required this.queuedForReviewCount,
    required this.duplicateSkippedCount,
    required this.otpSkippedCount,
    required this.autoBookedSummaries,
  });
}

class AutoBookEngine {
  static String? resolveAccountId(ParsedSmsSummary parsed, TarazState state) {
    final active = state.accounts.where((a) => !a.archived).toList();
    if (active.isEmpty) return null;

    // 1) Exact learned keys (e.g. c:6037-1234 or a:01023456)
    for (final k in parsed.ownKeys) {
      final learned = state.learnedSmsKeys[k];
      if (learned != null && active.any((a) => a.id == learned)) {
        return learned;
      }
    }

    // 2) Match card last4 or accountNumberKey defined on account
    for (final k in parsed.ownKeys) {
      if (k.startsWith('last4:')) {
        final l4 = k.substring(6);
        final matches = active.where((a) => a.cardLast4 == l4).toList();
        if (matches.length == 1) return matches.first.id;
      } else if (k.startsWith('a:')) {
        final digits = k.substring(2);
        final matches = active
            .where((a) =>
                a.accountNumberKey.isNotEmpty &&
                (a.accountNumberKey == digits ||
                    a.accountNumberKey.endsWith(digits) ||
                    digits.endsWith(a.accountNumberKey)))
            .toList();
        if (matches.length == 1) return matches.first.id;
      }
    }

    // 3) Unique institution match (e.g. only one BluBank account)
    if (parsed.bankName.isNotEmpty) {
      final shortBank = parsed.bankName.replaceFirst('بانک ', '').trim();
      final matches = active
          .where((a) =>
              a.institution == parsed.bankName ||
              (shortBank.isNotEmpty && a.institution.contains(shortBank)))
          .toList();
      if (matches.length == 1) return matches.first.id;
    }

    return null;
  }

  static String? resolveOtherOwnAccount(
    ParsedSmsSummary parsed,
    String mainAccountId,
    TarazState state,
  ) {
    final active = state.accounts.where((a) => !a.archived && a.id != mainAccountId).toList();
    for (final numDigits in parsed.counterpartyNumbers) {
      final learned = state.learnedSmsKeys['a:$numDigits'];
      if (learned != null && active.any((a) => a.id == learned)) {
        return learned;
      }
      final match = active.where((a) {
        final k = a.accountNumberKey.replaceAll(RegExp(r'\D'), '');
        return k.length >= 8 && (k == numDigits || k.endsWith(numDigits) || numDigits.endsWith(k));
      }).firstOrNull;
      if (match != null) return match.id;
    }
    return null;
  }

  static ({String? categoryId, bool conflict, String? matchedRuleTerm}) suggestCategory({
    required String rawText,
    required CategoryType direction,
    required String? accountId,
    required TarazState state,
  }) {
    final normalizedRaw = PersianFormat.normalizeText(rawText);
    final validCats = state.categories
        .where((c) => !c.archived && c.type == direction)
        .map((c) => c.id)
        .toSet();

    final matched = <SmsCategoryRule>[];
    for (final r in state.smsRules) {
      if (!r.enabled || r.direction != direction) continue;
      if (r.accountId != null && r.accountId!.isNotEmpty && r.accountId != accountId) continue;
      final normTerm = PersianFormat.normalizeText(r.term);
      if (normTerm.length < 2) continue;
      if (normalizedRaw.contains(normTerm) && validCats.contains(r.categoryId)) {
        matched.add(r);
      }
    }

    final catSet = matched.map((r) => r.categoryId).toSet();
    if (catSet.length > 1) {
      return (categoryId: null, conflict: true, matchedRuleTerm: null);
    }
    if (catSet.length == 1) {
      return (categoryId: catSet.first, conflict: false, matchedRuleTerm: matched.first.term);
    }

    // Built-in safe keyword heuristics for common Iranian merchants
    if (direction == CategoryType.expense) {
      const builtin = <(String, String)>[
        ('اسنپ', 'exp_transport'),
        ('تپسی', 'exp_transport'),
        ('پمپ بنزین', 'exp_transport'),
        ('سوپرمارکت', 'exp_food'),
        ('هایپر', 'exp_food'),
        ('نانوایی', 'exp_food'),
        ('رستوران', 'exp_cafe'),
        ('کافه', 'exp_cafe'),
        ('داروخانه', 'exp_health'),
        ('درمانگاه', 'exp_health'),
        ('بیمارستان', 'exp_health'),
        ('قبض', 'exp_home'),
        ('برق', 'exp_home'),
        ('آب', 'exp_home'),
        ('گاز', 'exp_home'),
        ('دیجی کالا', 'exp_shopping'),
        ('دیجیکالا', 'exp_shopping'),
      ];
      for (final (kw, catId) in builtin) {
        if (normalizedRaw.contains(kw) && validCats.contains(catId)) {
          return (categoryId: catId, conflict: false, matchedRuleTerm: null);
        }
      }
    }

    if (accountId != null) {
      final hint = state.smsCategoryHints['$accountId|${direction.wire}'];
      if (hint != null && validCats.contains(hint)) {
        return (categoryId: hint, conflict: false, matchedRuleTerm: null);
      }
    }

    return (categoryId: null, conflict: false, matchedRuleTerm: null);
  }

  static TransactionRecord? findExistingTransferTwin(
    ParsedSmsSummary parsed,
    String accountId,
    List<TransactionRecord> txs,
  ) {
    if (parsed.direction == null || parsed.amountToman <= 0) return null;
    final pOrd = parsed.date.ordinalDay;
    for (final t in txs) {
      if (!t.isTransfer || t.smsHash != null) continue;
      if (t.accountId != accountId) continue;
      if (t.direction != parsed.direction) continue;
      if ((t.amount - parsed.amountToman).abs() > 1) continue;
      if ((t.date.ordinalDay - pOrd).abs() <= 1) return t;
    }
    return null;
  }

  static bool hasPotentialDuplicate(
    ParsedSmsSummary parsed,
    String accountId,
    List<TransactionRecord> txs,
  ) {
    if (parsed.direction == null || parsed.amountToman <= 0) return false;
    final pOrd = parsed.date.ordinalDay;
    final win = parsed.dateGuessed ? 30 : 1;
    return txs.any((t) =>
        t.accountId == accountId &&
        !t.isOpening &&
        t.nature != TransactionNature.revaluation &&
        t.direction == parsed.direction &&
        (t.amount - parsed.amountToman).abs() <= 1 &&
        (t.date.ordinalDay - pOrd).abs() <= win);
  }

  static AutoBookBatchResult processIncoming({
    required List<RawCapturedMessage> messages,
    required TarazState state,
    required String Function() idGenerator,
  }) {
    var accounts = List<Account>.from(state.accounts);
    var txs = List<TransactionRecord>.from(state.transactions);
    var queue = List<SmsInboxItem>.from(state.smsQueue);
    final seen = Map<String, int>.from(state.seenSmsHashes);
    final learnedKeys = Map<String, String>.from(state.learnedSmsKeys);
    final hints = Map<String, String>.from(state.smsCategoryHints);

    var autoBooked = 0;
    var queued = 0;
    var dupSkipped = 0;
    var otpSkipped = 0;
    final summaries = <String>[];

    for (final msg in messages) {
      final ref = msg.receivedAtMs > 0
          ? JalaliDate.fromDateTime(DateTime.fromMillisecondsSinceEpoch(msg.receivedAtMs))
          : JalaliDate.today();
      final parsed = BankSmsParser.parse(msg.rawText, sender: msg.sender, referenceDate: ref);

      if (seen.containsKey(parsed.hash) || queue.any((q) => q.hash == parsed.hash)) {
        dupSkipped++;
        continue;
      }

      if (parsed.isOtpOrIgnore || (parsed.amountToman <= 0 && !BankSmsParser.looksLikeFinancialSms(msg.rawText))) {
        seen[parsed.hash] = DateTime.now().millisecondsSinceEpoch;
        otpSkipped++;
        continue;
      }

      final intermediateState = state.copyWith(
        accounts: accounts,
        transactions: txs,
        learnedSmsKeys: learnedKeys,
      );
      final resolvedAccId = resolveAccountId(parsed, intermediateState);
      final mode = state.settings.smsMode;

      var bookedThis = false;
      if (mode != SmsAutomationMode.reviewFirst &&
          resolvedAccId != null &&
          parsed.amountToman > 0 &&
          parsed.direction != null) {
        // Case A: Twin leg of an already-recorded internal transfer
        final twin = findExistingTransferTwin(parsed, resolvedAccId, txs);
        if (twin != null) {
          txs = txs
              .map((t) => t.id == twin.id
                  ? t.copyWith(
                      smsHash: parsed.hash,
                      smsRaw: msg.rawText,
                      smsSender: msg.sender,
                    )
                  : t)
              .toList();
          bookedThis = true;
          summaries.add('اتصال رسید به انتقال (${PersianFormat.formatMoney(parsed.amountToman)})');
        } else {
          // Case B: Internal transfer detected via counterparty account number
          final otherAccId = resolveOtherOwnAccount(parsed, resolvedAccId, intermediateState);
          if (otherAccId != null && !hasPotentialDuplicate(parsed, resolvedAccId, txs)) {
            final isOut = parsed.direction == CategoryType.expense;
            final fromId = isOut ? resolvedAccId : otherAccId;
            final toId = isOut ? otherAccId : resolvedAccId;
            final fromAcc = accounts.firstWhere((a) => a.id == fromId);
            final toAcc = accounts.firstWhere((a) => a.id == toId);
            final transferRows = AccountingEngine.createTransferTransactions(
              transferId: idGenerator(),
              outTxId: idGenerator(),
              inTxId: idGenerator(),
              fromAccountId: fromId,
              toAccountId: toId,
              fromLabel: fromAcc.displayName,
              toLabel: toAcc.displayName,
              amount: parsed.amountToman,
              date: parsed.date,
              createdAtMs: msg.receivedAtMs > 0
                  ? msg.receivedAtMs
                  : DateTime.now().millisecondsSinceEpoch,
              note: parsed.party,
              smsHash: parsed.hash,
              smsRaw: msg.rawText,
              smsSender: msg.sender,
              source: 'auto_sms',
            );
            txs.addAll(transferRows);
            bookedThis = true;
            summaries.add(
              'انتقال خودکار: ${fromAcc.displayName} ← ${toAcc.displayName} (${PersianFormat.formatMoney(parsed.amountToman)})',
            );
          } else if (!hasPotentialDuplicate(parsed, resolvedAccId, txs)) {
            // Case C: Operating Income / Expense
            final catRes = suggestCategory(
              rawText: msg.rawText,
              direction: parsed.direction!,
              accountId: resolvedAccId,
              state: state,
            );
            String? finalCatId = catRes.categoryId;
            if (finalCatId == null && mode == SmsAutomationMode.fullAuto && !catRes.conflict) {
              finalCatId = parsed.direction == CategoryType.income ? 'inc_other' : 'exp_other';
            }
            if (finalCatId != null && !catRes.conflict) {
              final desc = parsed.party.isNotEmpty
                  ? parsed.party
                  : (parsed.bankName.isNotEmpty ? '${parsed.bankName} (پیامک)' : 'پیامک بانکی');
              txs.add(TransactionRecord(
                id: idGenerator(),
                direction: parsed.direction!,
                nature: TransactionNature.operating,
                categoryId: finalCatId,
                amount: parsed.amountToman,
                description: desc,
                date: parsed.date,
                accountId: resolvedAccId,
                source: 'auto_sms',
                smsHash: parsed.hash,
                smsRaw: msg.rawText,
                smsSender: msg.sender,
                createdAtMs: msg.receivedAtMs > 0
                    ? msg.receivedAtMs
                    : DateTime.now().millisecondsSinceEpoch,
              ));
              bookedThis = true;
              final catName = state.categories
                      .where((c) => c.id == finalCatId)
                      .firstOrNull
                      ?.name ??
                  'سایر';
              summaries.add(
                '${parsed.direction == CategoryType.income ? 'واریز' : 'برداشت'} خودکار: $catName · ${PersianFormat.formatMoney(parsed.amountToman)}',
              );
            }
          }
        }
      }

      if (bookedThis) {
        autoBooked++;
        seen[parsed.hash] = DateTime.now().millisecondsSinceEpoch;
        for (final k in parsed.ownKeys) {
          if (k.startsWith('c:') || k.startsWith('a:')) {
            learnedKeys[k] = resolvedAccId!;
          }
        }
        if (parsed.balanceToman != null && resolvedAccId != null) {
          accounts = _updateLatestBankBalance(accounts, resolvedAccId, parsed);
        }
      } else {
        queue.add(SmsInboxItem(
          id: idGenerator(),
          hash: parsed.hash,
          sender: msg.sender,
          rawText: msg.rawText,
          receivedAtMs: msg.receivedAtMs > 0
              ? msg.receivedAtMs
              : DateTime.now().millisecondsSinceEpoch,
          channel: msg.channel,
          parsed: parsed,
        ));
        queued++;
      }
    }

    queue.sort((a, b) => a.parsed.date.compareTo(b.parsed.date));

    return AutoBookBatchResult(
      nextState: state.copyWith(
        accounts: accounts,
        transactions: txs,
        smsQueue: queue,
        seenSmsHashes: seen,
        learnedSmsKeys: learnedKeys,
        smsCategoryHints: hints,
      ),
      autoBookedCount: autoBooked,
      queuedForReviewCount: queued,
      duplicateSkippedCount: dupSkipped,
      otpSkippedCount: otpSkipped,
      autoBookedSummaries: summaries,
    );
  }

  static List<Account> _updateLatestBankBalance(
    List<Account> accounts,
    String accountId,
    ParsedSmsSummary parsed,
  ) {
    return accounts.map((a) {
      if (a.id != accountId || parsed.balanceToman == null) return a;
      final curDate = a.lastBankBalanceDate;
      final isNewer = curDate == null ||
          parsed.date.ordinalDay > curDate.ordinalDay ||
          (parsed.date.ordinalDay == curDate.ordinalDay &&
              parsed.time.compareTo(a.lastBankBalanceTime ?? '') >= 0);
      if (!isNewer) return a;
      return a.copyWith(
        lastBankBalance: parsed.balanceToman,
        lastBankBalanceDate: parsed.date,
        lastBankBalanceTime: parsed.time,
        bankMismatchDismissed: false,
      );
    }).toList();
  }
}
