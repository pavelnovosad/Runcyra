import 'package:athletics_app/widgets/spotlight_command_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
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
  });
}
