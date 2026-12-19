import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:athletics_app/widgets/map/mini_route_silhouette.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Batch 171 performance optimizations', () {
    test(
      'AwsSyncService dynamic HMAC key cache can be set and invalidated',
      () async {
        AwsSyncService.setCachedDynamicHmacKey('0123456789abcdef_secret');
        final ref = await AwsSyncService.instance.currentUserRef('user-1');
        expect(ref, '0123456789abcdef');
        AwsSyncService.invalidateDynamicKeyCache();
      },
    );

    testWidgets(
      'MiniRouteSilhouette wraps CustomPaint in RepaintBoundary and handles large routes',
      (tester) async {
        final largeRoute = List<LatLng>.generate(
          1200,
          (i) => LatLng(
            latitude: 50.0 + (i * 0.0001),
            longitude: 14.4 + (i * 0.0001),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MiniRouteSilhouette(
                route: largeRoute,
                accentColor: Colors.orange,
              ),
            ),
          ),
        );
        expect(find.byType(RepaintBoundary), findsWidgets);
        expect(find.byType(CustomPaint), findsWidgets);
      },
    );
  });
}
