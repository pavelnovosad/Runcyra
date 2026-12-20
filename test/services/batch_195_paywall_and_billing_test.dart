import 'package:athletics_app/screens/game_mode/currency_vault_screen.dart';
import 'package:athletics_app/widgets/premium/pro_paywall_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 195 honest billing & discount badges (01d9b6ef)', () {
    testWidgets(
      'ProPaywallSheet omits hardcoded -30% badge when offerings are unavailable',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ProPaywallSheet(onPurchaseCompleted: () {})),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('-30%'), findsNothing);
      },
    );

    testWidgets('CurrencyVaultScreen omits hardcoded -80% claims', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CurrencyVaultScreen()));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('-80%'), findsNothing);
    });
  });
}
