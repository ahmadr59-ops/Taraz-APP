import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taraz/core/state/taraz_controller.dart';
import 'package:taraz/core/storage/storage_driver_memory.dart';
import 'package:taraz/main.dart';

void main() {
  testWidgets('TarazApp completes onboarding, adds expense, renders dashboard, and navigates tabs', (tester) async {
    final ctrl = TarazController(storage: InMemoryStorageDriver());
    await ctrl.initialize();
    await tester.pumpWidget(TarazApp(controller: ctrl));
    await tester.pumpAndSettle();

    // Onboarding step 1 visible
    expect(find.text('به «تراز» خوش آمدید'), findsOneWidget);
    await tester.tap(find.text('ذخیره و ورود به برنامه'));
    await tester.pumpAndSettle();

    // Onboarding step 2 visible (on Android defaultTargetPlatform in tests) -> tap enter home if shown
    final enterHome = find.text('ورود به صفحه اصلی تراز');
    if (enterHome.evaluate().isNotEmpty) {
      await tester.tap(enterHome);
      await tester.pumpAndSettle();
    }

    // Should now be on Dashboard
    expect(find.text('موجودی نقد و بانک'), findsOneWidget);
    expect(find.text('ثبت سریع'), findsOneWidget);

    // Open Quick Add and record an expense
    await tester.tap(find.text('ثبت سریع'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '50000');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'ثبت'));
    await tester.pumpAndSettle();
    expect(ctrl.state.transactions.length, 1);

    // Navigate to Transactions tab
    await tester.tap(find.text('تراکنش‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('خوراک و سوپرمارکت'), findsOneWidget);

    // Navigate to Reports tab
    await tester.tap(find.text('گزارش'));
    await tester.pumpAndSettle();
    expect(find.text('گزارش‌های مالی'), findsOneWidget);

    // Navigate to More tab
    await tester.tap(find.text('بیشتر'));
    await tester.pumpAndSettle();
    expect(find.text('بیشتر و تنظیمات'), findsOneWidget);
  });
}
