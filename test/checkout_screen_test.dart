import 'package:belitine_app/screens/checkout_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('checkout radio groups survive selection and route disposal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const CheckoutScreen(subtotal: 0),
                  ),
                );
              },
              child: const Text('Open checkout'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open checkout'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Checkout'), findsOneWidget);

    await tester.tap(find.text('Kargo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Midtrans (QRIS/VA)'));
    await tester.tap(find.text('Midtrans (QRIS/VA)'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open checkout'), findsOneWidget);
  });
}
