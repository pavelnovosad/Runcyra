import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/monetization/monetization_service.dart';
import 'package:athletics_app/widgets/premium/premium_feature_gate.dart';
import 'package:athletics_app/widgets/spotlight_command_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    MonetizationService.instance.subscriptionTierNotifier.value =
        SubscriptionTier.free;
  });

  group('Blocking Stack overlay focus and semantics isolation (02e6490a)', () {
    testWidgets(
      'SpotlightCommandBar inside Stack -> Positioned.fill -> BlockSemantics -> FocusScope renders and closes on Escape without ParentDataWidget error',
      (WidgetTester tester) async {
        bool closed = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  const ExcludeFocus(
                    excluding: true,
                    child: Center(child: Text('Underlying Shell')),
                  ),
                  Positioned.fill(
                    child: BlockSemantics(
                      blocking: true,
                      child: FocusScope(
                        autofocus: true,
                        child: SpotlightCommandBar(
                          profile: null,
                          onClose: () => closed = true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(SpotlightCommandBar), findsOneWidget);
        expect(find.byType(BlockSemantics), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(closed, isTrue);
      },
    );

    testWidgets(
      'PremiumFeatureGate isolates obscured child with ExcludeSemantics, ExcludeFocus, and BlockSemantics',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 240,
                child: PremiumFeatureGate(
                  featureTitle: 'Pro Lab Telemetry',
                  child: Center(child: Text('Locked Underlying Content')),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byType(BlockSemantics), findsWidgets);
        expect(find.byType(ExcludeSemantics), findsWidgets);
        expect(find.byType(ExcludeFocus), findsWidgets);
        expect(find.text('Pro Lab Telemetry'), findsOneWidget);
      },
    );
  });
}
