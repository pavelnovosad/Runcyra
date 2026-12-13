import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/social/gym_workout_story_share_modal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('GymWorkoutStoryShareModal tap share button test', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final log = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async {
            log.add(methodCall);
            if (methodCall.method == 'getTemporaryDirectory') {
              return '/tmp';
            }
            return null;
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'),
          (MethodCall methodCall) async {
            log.add(methodCall);
            return 'dev.fluttercommunity.plus/share/unavailable';
          },
        );

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: GymWorkoutStoryShareModal())),
    );

    await tester.pumpAndSettle();

    final buttonFinder = find.text('Sdílet příběh');
    await tester.ensureVisible(buttonFinder);
    await tester.pumpAndSettle();

    await tester.tap(buttonFinder);
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final snackBarFinder = find.byType(SnackBar);
    if (snackBarFinder.evaluate().isNotEmpty) {
      final snackBar = tester.widget<SnackBar>(snackBarFinder);
      debugPrint('FOUND SNACKBAR: ${(snackBar.content as Text).data}');
    }
    debugPrint('METHOD LOG: $log');
  });
}
