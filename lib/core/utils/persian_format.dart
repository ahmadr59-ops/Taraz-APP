/// Persian text normalization, number formatting, words conversion,
/// and inline arithmetic evaluator (+ and -) for rapid transaction entry.
class PersianFormat {
  static const int maxSafeAmount = 1000000000000; // 1 Trillion Toman

  static const List<String> _faDigits = <String>['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  static String toEnDigits(String input) {
    final sb = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final c = input.codeUnitAt(i);
      if (c >= 0x06F0 && c <= 0x06F9) {
        sb.writeCharCode(48 + (c - 0x06F0));
      } else if (c >= 0x0660 && c <= 0x0669) {
        sb.writeCharCode(48 + (c - 0x0660));
      } else {
        sb.writeCharCode(c);
      }
    }
    return sb.toString();
  }

  static String toFaDigits(String input) {
    final sb = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final c = input.codeUnitAt(i);
      if (c >= 48 && c <= 57) {
        sb.write(_faDigits[c - 48]);
      } else {
        sb.writeCharCode(c);
      }
    }
    return sb.toString();
  }

  /// Normalizes Persian/Arabic characters (`ي`/`ك` -> `ی`/`ک`), digits, ZWNJ, and whitespace.
  static String normalizeText(String input) {
    return toEnDigits(input)
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('\u200c', ' ')
        .replaceAll('\u200d', '')
        .replaceAll('\u200e', '')
        .replaceAll('\u200f', '')
        .replaceAll('\r', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  static String formatNumber(int value, {bool persianDigits = true}) {
    final absStr = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < absStr.length; i++) {
      if (i > 0 && (absStr.length - i) % 3 == 0) {
        buf.write('٬');
      }
      buf.write(absStr[i]);
    }
    final formatted = value < 0 ? '−$buf' : buf.toString();
    return persianDigits ? toFaDigits(formatted) : formatted;
  }

  static String formatMoney(
    int amount, {
    String currency = 'IRT',
    bool showSign = false,
    bool compactUnit = false,
  }) {
    final unit = switch (currency) {
      'IRR' => 'ریال',
      'USD' => 'دلار',
      'EUR' => 'یورو',
      _ => compactUnit ? 'ت' : 'تومان',
    };
    final prefix = showSign && amount > 0 ? '+' : '';
    return '$prefix${formatNumber(amount)} $unit';
  }

  static int parseIntOrZero(String raw) {
    final cleaned = toEnDigits(raw).replaceAll(RegExp(r'[,،٬\s]'), '').trim();
    if (!RegExp(r'^[+-]?\d+$').hasMatch(cleaned)) return 0;
    return int.tryParse(cleaned) ?? 0;
  }

  static String amountToWordsFa(int amount) {
    final abs = amount.abs();
    if (abs == 0) return 'صفر';
    const units = <(int, String)>[
      (1000000000, 'میلیارد'),
      (1000000, 'میلیون'),
      (1000, 'هزار'),
    ];
    final parts = <String>[];
    var rem = abs;
    for (final (div, label) in units) {
      final q = rem ~/ div;
      if (q > 0) {
        parts.add('${toFaDigits(q.toString())} $label');
        rem -= q * div;
      }
    }
    if (rem > 0) {
      parts.add(toFaDigits(rem.toString()));
    }
    return parts.join(' و ');
  }
}

class AmountExpressionEvaluator {
  static String normalizeExpr(String raw) {
    return PersianFormat.toEnDigits(raw)
        .replaceAll(RegExp(r'[,،٬\s]'), '')
        .replaceAll('＋', '+')
        .replaceAll(RegExp(r'[−–—－]'), '-')
        .trim();
  }

  static bool hasOperator(String raw) {
    final s = normalizeExpr(raw);
    if (s.length <= 1) return false;
    return RegExp(r'[+-]').hasMatch(s.substring(1));
  }

  static int? evaluate(String raw, {bool allowTrailingOperator = false}) {
    var s = normalizeExpr(raw);
    if (s.isEmpty) return null;
    if (allowTrailingOperator && (s.endsWith('+') || s.endsWith('-'))) {
      s = s.substring(0, s.length - 1);
    }
    if (s.isEmpty) return null;
    if (!RegExp(r'^\d+(?:[+-]\d+)*$').hasMatch(s)) return null;

    final matches = RegExp(r'[+-]?\d+').allMatches(s);
    var sum = 0;
    for (final m in matches) {
      final term = int.tryParse(m.group(0)!);
      if (term == null) return null;
      sum += term;
    }
    if (sum <= 0 || sum > PersianFormat.maxSafeAmount) return null;
    return sum;
  }

  static String formatExpr(String raw) {
    final s = normalizeExpr(raw);
    if (s.isEmpty) return '';
    if (!RegExp(r'^\d+(?:[+-]\d+)*[+-]?$').hasMatch(s)) {
      final single = PersianFormat.parseIntOrZero(raw);
      return single > 0 ? PersianFormat.formatNumber(single) : '';
    }
    return s.replaceAllMapped(RegExp(r'\d+'), (m) {
      final v = int.tryParse(m.group(0)!) ?? 0;
      return PersianFormat.formatNumber(v);
    }).replaceAll('-', '−');
  }

  static String? scaleLastTerm(String raw, int factor) {
    final s = normalizeExpr(raw);
    if (s.isEmpty) {
      return formatExpr(factor.toString());
    }
    if (s.endsWith('+') || s.endsWith('-')) {
      return formatExpr('$s$factor');
    }
    final match = RegExp(r'^(.*?)(\d+)$').firstMatch(s);
    if (match == null) return null;
    final current = int.tryParse(match.group(2)!);
    if (current == null || current <= 0) return null;
    final scaled = current * factor;
    if (scaled <= 0 || scaled > PersianFormat.maxSafeAmount) return null;
    return formatExpr('${match.group(1)}$scaled');
  }

  static String? appendOperator(String raw, String op) {
    if (op != '+' && op != '-') return null;
    final s = normalizeExpr(raw);
    if (s.isEmpty) return null;
    if (s.endsWith('+') || s.endsWith('-')) {
      return formatExpr('${s.substring(0, s.length - 1)}$op');
    }
    if (!RegExp(r'^\d+(?:[+-]\d+)*$').hasMatch(s)) return null;
    return formatExpr('$s$op');
  }
}
