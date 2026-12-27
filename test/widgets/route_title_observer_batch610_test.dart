import 'package:athletics_app/widgets/app_cinematic_background.dart';
import 'package:athletics_app/widgets/cyra/cyra_route_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'CyraRouteTitleObserver.formatRouteName formats snake/slash route names',
    () {
      expect(
        CyraRouteTitleObserver.formatRouteName('/command_deck'),
        'Command Deck',
      );
      expect(
        CyraRouteTitleObserver.formatRouteName('/training/live_gym'),
        'Training Live Gym',
      );
      expect(CyraRouteTitleObserver.formatRouteName('/'), 'RunCyra');
      expect(CyraRouteTitleObserver.formatRouteName(null), 'RunCyra');
    },
  );

  testWidgets('CyraRouteTitleObserver tracks pushed and popped route titles', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: <NavigatorObserver>[
          CyraRouteTitleObserver.instance,
        ],
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/privacy_settings'),
                  builder: (_) => const Scaffold(body: Text('Privacy')),
                ),
              );
            },
            child: const Text('Go'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expect(
      CyraRouteTitleObserver.instance.activeTitle.value,
      'Privacy Settings',
    );

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(CyraRouteTitleObserver.instance.activeTitle.value, 'RunCyra');
  });

  testWidgets(
    'AppSectionScaffold unwraps Semantics-wrapped Text titles into CyraRouteTitle',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppSectionScaffold(
            variant: AppBackgroundVariant.arena,
            title: Semantics(
              header: true,
              headingLevel: 1,
              child: const Text('Guild Fortress'),
            ),
            body: const Text('Content'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final routeTitle = tester.widget<CyraRouteTitle>(
        find.byType(CyraRouteTitle),
      );
      expect(routeTitle.title, 'Guild Fortress');
    },
  );
}
