import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/social/athlete_connection_models.dart';
import 'package:athletics_app/services/social/athlete_connection_service.dart';
import 'package:athletics_app/widgets/social/athlete_qr_sheet.dart';
import 'package:athletics_app/widgets/social/athlete_connections_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Athlete Connections Models', () {
    test('AthleteConnection serialization and deserialization', () {
      final conn = AthleteConnection(
        id: 'conn_123',
        requesterId: 'usr_me',
        targetId: 'usr_petr',
        status: AthleteConnectionStatus.accepted,
        canViewLiveTraining: true,
        createdAt: DateTime(2026, 10, 27, 21, 0),
      );

      final json = conn.toJson();
      final parsed = AthleteConnection.fromJson(json);

      expect(parsed.id, 'conn_123');
      expect(parsed.requesterId, 'usr_me');
      expect(parsed.targetId, 'usr_petr');
      expect(parsed.status, AthleteConnectionStatus.accepted);
      expect(parsed.canViewLiveTraining, isTrue);
    });

    test('AthleteProfileSummary serialization and following flags', () {
      const summary = AthleteProfileSummary(
        userId: 'usr_petr',
        name: 'Petr Svoboda',
        handle: '@petr_svoboda',
        club: 'Dukla Praha',
        connectionStatus: AthleteConnectionStatus.accepted,
        canViewLiveTraining: true,
      );

      expect(summary.isFollowing, isTrue);
      expect(summary.isPending, isFalse);

      final json = summary.toJson();
      final parsed = AthleteProfileSummary.fromJson(json);

      expect(parsed.name, 'Petr Svoboda');
      expect(parsed.club, 'Dukla Praha');
      expect(parsed.connectionStatus, AthleteConnectionStatus.accepted);
    });
  });

  group('AthleteConnectionService', () {
    setUp(() {
      AthleteConnectionService.instance.resetForTesting(withTestData: true);
    });

    test('Search finds athletes by name, handle and athletic club', () {
      final service = AthleteConnectionService.instance;

      // Search by club: "Dukla"
      final duklaResults = service.searchAthletes('Dukla');
      expect(duklaResults, isNotEmpty);
      expect(duklaResults.any((a) => a.name == 'Petr Svoboda'), isTrue);

      // Search by handle: "@tereza"
      final terezaResults = service.searchAthletes('@tereza');
      expect(terezaResults, isNotEmpty);
      expect(terezaResults.first.name, 'Tereza Dvořáková');

      // Search by name: "Jakub"
      final jakubResults = service.searchAthletes('Jakub');
      expect(jakubResults, isNotEmpty);
      expect(jakubResults.first.club, 'Olymp Praha');
    });

    test('Follow, unfollow and live permissions toggling', () async {
      final service = AthleteConnectionService.instance;
      service.resetForTesting();
      const myId = 'test_athlete_me';

      // Follow Martin Veselý
      await service.followAthlete(myId, 'demo_martin');
      final following = service.getFollowing(myId);
      expect(following.any((a) => a.userId == 'demo_martin'), isTrue);

      // Follower list should be empty (Martin didn't follow back)
      final followers = service.getFollowers(myId);
      expect(followers.any((a) => a.userId == 'demo_martin'), isFalse);

      // Toggle live permission to false
      final martin = following.firstWhere((a) => a.userId == 'demo_martin');
      expect(martin.connectionId, isNotNull);
      await service.updateLivePermission(martin.connectionId!, false);

      final eligibleFollowing = await service.getLiveEligibleFollowingIds(myId);
      // Martin should no longer be in eligible list when permission is false
      expect(eligibleFollowing.contains('demo_martin'), isFalse);

      // Re-enable live permission
      await service.updateLivePermission(martin.connectionId!, true);
      final eligibleAgain = await service.getLiveEligibleFollowingIds(myId);
      expect(eligibleAgain.contains('demo_martin'), isTrue);

      // Unfollow
      await service.unfollowAthlete(myId, 'demo_martin');
      final followingAfter = service.getFollowing(myId);
      expect(followingAfter.any((a) => a.userId == 'demo_martin'), isFalse);
    });

    test(
      'Immediate stadium QR connection parses payload and executes mutual follow',
      () async {
        final service = AthleteConnectionService.instance;
        service.resetForTesting();
        const myId = 'runner_me';

        final connected = await service.connectViaQr(
          myId,
          'runcyra://athlete/demo_david',
        );
        expect(connected, isNotNull);
        expect(connected!.userId, 'demo_david');
        expect(connected.name, 'David Černý');

        final following = service.getFollowing(myId);
        expect(following.any((a) => a.userId == 'demo_david'), isTrue);

        final followers = service.getFollowers(myId);
        expect(followers.any((a) => a.userId == 'demo_david'), isTrue);
      },
    );

    test('Generates valid QR payload and shareable profile URL', () {
      final service = AthleteConnectionService.instance;

      final qr = service.generateQrPayload('usr_pavel');
      expect(qr, 'runcyra://athlete/usr_pavel');

      final url = service.generateShareableProfileUrl('usr_pavel');
      expect(url, 'https://runcyra.app/athlete/usr_pavel');
    });
  });

  group('Athlete Social Widgets', () {
    testWidgets('AthleteQrSheet renders athlete details and QR code view', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AthleteQrSheet(
              userId: 'usr_test_runner',
              name: 'Pavel Novosad',
              club: 'SK Čtyři Dvory',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pavel Novosad'), findsOneWidget);
      expect(find.text('SK Čtyři Dvory'), findsOneWidget);
      expect(
        find.text('Ukaž kamarádovi na stadionu pro okamžité propojení'),
        findsOneWidget,
      );
      expect(find.text('Sdílet odkaz na profil'), findsOneWidget);
      expect(find.text('Skenovat'), findsOneWidget);
    });

    testWidgets(
      'AthleteConnectionsSheet displays empty states when no connections',
      (tester) async {
        final service = AthleteConnectionService.instance;
        service.resetForTesting();

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AthleteConnectionsSheet(
                currentUserId: 'current_user',
                initialTabIndex: 0,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sleduji'), findsOneWidget);
        expect(find.text('Sledující'), findsOneWidget);
        expect(find.text('Zatím nikoho nesledujete.'), findsOneWidget);
        expect(find.text('Petr Svoboda'), findsNothing);

        // Switch to Followers tab (Sledující)
        await tester.tap(find.text('Sledující'));
        await tester.pumpAndSettle();

        expect(find.text('Zatím nemáte žádné sledující.'), findsOneWidget);
      },
    );

    testWidgets(
      'AthleteConnectionsSheet displays following list with live permission switches',
      (tester) async {
        final service = AthleteConnectionService.instance;
        service.resetForTesting();
        await service.followAthlete('current_user', 'demo_petr');

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AthleteConnectionsSheet(
                currentUserId: 'current_user',
                initialTabIndex: 0,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sleduji'), findsOneWidget);
        expect(find.text('Sledující'), findsOneWidget);
        expect(find.text('Petr Svoboda'), findsOneWidget);
        expect(find.text('Živé sledování'), findsWidgets);

        // Open menu and unfollow
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();

        expect(find.text('Zrušit sledování'), findsOneWidget);
        await tester.tap(find.text('Zrušit sledování'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextButton),
              )
              .last,
        );
        await tester.pumpAndSettle();

        expect(find.text('Petr Svoboda'), findsNothing);
        expect(find.text('Zatím nikoho nesledujete.'), findsOneWidget);
      },
    );

    testWidgets(
      'Mutual QR connection appears in both tabs and follower can be removed',
      (tester) async {
        final service = AthleteConnectionService.instance;
        service.resetForTesting();
        await service.connectViaQr(
          'current_user',
          'runcyra://athlete/demo_tereza',
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AthleteConnectionsSheet(
                currentUserId: 'current_user',
                initialTabIndex: 1, // Start on Sledující
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tereza Dvořáková'), findsOneWidget);

        // Open menu and remove follower
        await tester.tap(find.byIcon(Icons.more_vert_rounded));
        await tester.pumpAndSettle();

        expect(find.text('Odebrat sledujícího'), findsOneWidget);
        await tester.tap(find.text('Odebrat sledujícího'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextButton),
              )
              .last,
        );
        await tester.pumpAndSettle();

        expect(find.text('Tereza Dvořáková'), findsNothing);
        expect(find.text('Zatím nemáte žádné sledující.'), findsOneWidget);
      },
    );
  });
}
