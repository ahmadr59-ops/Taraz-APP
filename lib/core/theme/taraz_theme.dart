import 'package:flutter/material.dart';

class TarazColors {
  static const Color primary = Color(0xFF1456A8);
  static const Color primaryDark = Color(0xFF0B3D80);
  static const Color primarySoft = Color(0xFFE6EFFC);
  static const Color income = Color(0xFF146C38);
  static const Color incomeSoft = Color(0xFFE6F6EC);
  static const Color expense = Color(0xFFB42318);
  static const Color expenseSoft = Color(0xFFFDECEB);
  static const Color warning = Color(0xFF9A4D00);
  static const Color warningSoft = Color(0xFFFEF1E1);

  static const Color darkPrimary = Color(0xFF68A6F2);
  static const Color darkBg = Color(0xFF0B111E);
  static const Color darkCard = Color(0xFF141E33);
  static const Color darkIncome = Color(0xFF57D185);
  static const Color darkExpense = Color(0xFFF98074);
}

class TarazTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: TarazColors.primary,
      brightness: Brightness.light,
      primary: TarazColors.primary,
      surface: const Color(0xFFFFFFFF),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Vazirmatn',
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFEEF3FA),
      appBarTheme: const AppBarTheme(
        backgroundColor: TarazColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFD8E1F0)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF7FAFF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD8E1F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD8E1F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: TarazColors.primary, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: TarazColors.primarySoft,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: TarazColors.darkPrimary,
      brightness: Brightness.dark,
      primary: TarazColors.darkPrimary,
      surface: TarazColors.darkCard,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Vazirmatn',
      colorScheme: scheme,
      scaffoldBackgroundColor: TarazColors.darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF102447),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: TarazColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.11)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1B2842),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: TarazColors.darkPrimary, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: TarazColors.darkCard,
        indicatorColor: const Color(0xFF172B4D),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  static Color parseHexColor(String hex, {Color fallback = TarazColors.primary}) {
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final val = int.tryParse('FF$cleaned', radix: 16);
      if (val != null) return Color(val);
    } else if (cleaned.length == 8) {
      final val = int.tryParse(cleaned, radix: 16);
      if (val != null) return Color(val);
    }
    return fallback;
  }
}

class TarazIcons {
  static const Map<String, IconData> map = <String, IconData>{
    'briefcase': Icons.work_outline_rounded,
    'home': Icons.home_outlined,
    'building': Icons.apartment_rounded,
    'trending_up': Icons.trending_up_rounded,
    'coin': Icons.monetization_on_outlined,
    'cart': Icons.shopping_cart_outlined,
    'restaurant': Icons.restaurant_outlined,
    'heart': Icons.favorite_border_rounded,
    'savings': Icons.savings_outlined,
    'car': Icons.directions_car_outlined,
    'health': Icons.medical_services_outlined,
    'book': Icons.menu_book_outlined,
    'gift': Icons.card_giftcard_outlined,
    'bag': Icons.shopping_bag_outlined,
    'plane': Icons.flight_takeoff_rounded,
    'swap': Icons.swap_horiz_rounded,
    'more': Icons.category_outlined,
  };

  static IconData forKey(String key) => map[key] ?? Icons.category_outlined;
}
