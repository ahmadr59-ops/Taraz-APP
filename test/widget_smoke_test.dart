import 'package:flutter_test/flutter_test.dart';
import 'package:taraz/core/state/taraz_controller.dart';
import 'package:taraz/core/storage/storage_driver_memory.dart';
import 'package:taraz/main.dart';

void main() {
  testWidgets('TarazApp completes onboarding, renders dashboard, and navigates tabs', (tester) async {
    final ctrl = TarazController(storage: InMemoryStorageDriver());
    await tester.pumpWidget(TarazApp(controller: ctrl));
    await tester.pumpAndSettle();

    // Onboarding step 1 visible
    expect(find.text('به «تراز» خوش آمدید'), findsOneWidget);
    await tester.tap(find.text('ذخیره و ورود به برنامه'));
    await tester.pumpAndSettle();

    // Should now be on Dashboard
    expect(find.text('موجودی نقد و بانک'), findsOneWidget);
    expect(find.text('ثبت سریع'), findsOneWidget);

    // Navigate to Transactions tab
    await tester.tap(find.text('تراکنش‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('تراکنشی با این فیلتر پیدا نشد.'), findsOneWidget);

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
