/// Exact Jalali (Persian Solar Hijri) calendar math and formatting.
/// Pure Dart with zero Flutter UI dependencies.
class JalaliDate implements Comparable<JalaliDate> {
  final int year;
  final int month; // 1..12
  final int day; // 1..31

  const JalaliDate(this.year, this.month, this.day);

  static const List<String> monthNames = <String>[
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  static const List<String> monthShortNames = <String>[
    'فرو',
    'ارد',
    'خرد',
    'تیر',
    'مرد',
    'شهر',
    'مهر',
    'آبا',
    'آذر',
    'دی',
    'بهم',
    'اسف',
  ];

  static const List<String> weekdayNames = <String>[
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
    'شنبه',
    'یکشنبه',
  ];

  static bool isLeapYear(int jy) {
    const leapRemainders = <int>{1, 5, 9, 13, 17, 22, 26, 30};
    return leapRemainders.contains(((jy % 33) + 33) % 33);
  }

  static int maxDayOfMonth(int jy, int jm) {
    if (jm <= 6) return 31;
    if (jm <= 11) return 30;
    return isLeapYear(jy) ? 30 : 29;
  }

  static bool isValid(int jy, int jm, int jd) {
    if (jy < 1300 || jy > 1500) return false;
    if (jm < 1 || jm > 12) return false;
    return jd >= 1 && jd <= maxDayOfMonth(jy, jm);
  }

  factory JalaliDate.today() => JalaliDate.fromDateTime(DateTime.now());

  factory JalaliDate.fromDateTime(DateTime dt) {
    final gdm = <int>[0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    var gy = dt.year;
    final gm = dt.month;
    final gd = dt.day;

    var jy = gy <= 1600 ? 0 : 979;
    gy -= gy <= 1600 ? 621 : 1600;
    final g2 = gm > 2 ? gy + 1 : gy;
    var days = (365 * gy) +
        ((g2 + 3) ~/ 4) -
        ((g2 + 99) ~/ 100) +
        ((g2 + 399) ~/ 400) -
        80 +
        gd +
        gdm[gm - 1];
    jy += 33 * (days ~/ 12053);
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    final jm = days < 186 ? 1 + (days ~/ 31) : 7 + ((days - 186) ~/ 30);
    final jd = 1 + (days < 186 ? (days % 31) : ((days - 186) % 30));
    return JalaliDate(jy, jm, jd);
  }

  DateTime toDateTime() {
    var gy = year <= 979 ? 621 : 1600;
    final jy2 = year <= 979 ? year : year - 979;
    var days = (365 * jy2) +
        ((jy2 ~/ 33) * 8) +
        (((jy2 % 33) + 3) ~/ 4) +
        78 +
        day +
        (month < 7 ? (month - 1) * 31 : ((month - 7) * 30) + 186);
    gy += 400 * (days ~/ 146097);
    days %= 146097;
    if (days > 36524) {
      gy += 100 * (--days ~/ 36524);
      days %= 36524;
      if (days >= 365) days++;
    }
    gy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      gy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    var gd = days + 1;
    final isGLeap = (gy % 4 == 0 && gy % 100 != 0) || (gy % 400 == 0);
    final salA = <int>[0, 31, isGLeap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    var gm = 1;
    for (; gm <= 12; gm++) {
      if (gd <= salA[gm]) break;
      gd -= salA[gm];
    }
    return DateTime(gy, gm, gd);
  }

  int get ordinalDay {
    final g = toDateTime();
    return DateTime.utc(g.year, g.month, g.day).millisecondsSinceEpoch ~/ 86400000;
  }

  int get monthIndex => year * 12 + (month - 1);

  String get monthName => monthNames[(month - 1).clamp(0, 11)];

  String get shortMonthName => monthShortNames[(month - 1).clamp(0, 11)];

  String get weekdayName {
    final wd = toDateTime().weekday; // 1=Monday .. 7=Sunday
    return weekdayNames[(wd - 1).clamp(0, 6)];
  }

  JalaliDate addMonths(int delta) {
    final total = monthIndex + delta;
    final ny = total ~/ 12;
    final nm = (total % 12) + 1;
    final nd = day.clamp(1, maxDayOfMonth(ny, nm));
    return JalaliDate(ny, nm, nd);
  }

  JalaliDate addDays(int delta) {
    final dt = toDateTime().add(Duration(days: delta));
    return JalaliDate.fromDateTime(dt);
  }

  int toCompactInt() => year * 10000 + month * 100 + day;

  String formatNumeric({bool persianDigits = true}) {
    final raw =
        '${year.toString().padLeft(4, '0')}/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';
    return persianDigits ? _toFa(raw) : raw;
  }

  String formatMonthYear({bool persianDigits = true}) {
    final y = persianDigits ? _toFa(year.toString()) : year.toString();
    return '$monthName $y';
  }

  String formatFull({bool persianDigits = true}) =>
      '$weekdayName ${formatNumeric(persianDigits: persianDigits)}';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'y': year,
        'm': month,
        'd': day,
      };

  factory JalaliDate.fromJson(Map<String, dynamic> json) {
    final y = (json['y'] as num?)?.toInt() ?? 1405;
    final m = (json['m'] as num?)?.toInt() ?? 1;
    final d = (json['d'] as num?)?.toInt() ?? 1;
    final clampedM = m.clamp(1, 12);
    final clampedD = d.clamp(1, maxDayOfMonth(y, clampedM));
    return JalaliDate(y, clampedM, clampedD);
  }

  static JalaliDate? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final norm = _toEn(raw);
    final match = RegExp(r'(\d{3,4})[/\-.](\d{1,2})[/\-.](\d{1,2})').firstMatch(norm);
    if (match == null) return null;
    final y = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    final d = int.tryParse(match.group(3)!);
    if (y == null || m == null || d == null) return null;
    if (!isValid(y, m, d)) return null;
    return JalaliDate(y, m, d);
  }

  @override
  int compareTo(JalaliDate other) => toCompactInt().compareTo(other.toCompactInt());

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JalaliDate && year == other.year && month == other.month && day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => formatNumeric(persianDigits: false);
}

const List<String> _faDigits = <String>['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

String _toFa(String input) {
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

String _toEn(String input) {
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
