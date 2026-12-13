import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:athletics_app/services/aws/aws_auth_service.dart';
import 'package:athletics_app/widgets/auth/google_brand_icon.dart';
import 'package:athletics_app/widgets/auth/apple_google_sign_in_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AwsAuthService & Compliance Tests', () {
    test('AwsAuthService initial state and provider getters', () {
      final auth = AwsAuthService.instance;
      expect(auth, isNotNull);
      expect(auth.isConfigured, isTrue);

      // Verify AuthCanceledException definition
      const canceledEx = AuthCanceledException('Canceled by user');
      expect(canceledEx.toString(), equals('Canceled by user'));
    });

    test('AwsAuthService signOut resets state gracefully', () async {
      final auth = AwsAuthService.instance;
      await auth.signOut();
      expect(auth.isSignedIn, isFalse);
      expect(auth.currentUser, isNull);
      expect(auth.displayName, equals('Not signed in'));
    });
  });

  group('Auth Widgets Tests', () {
    testWidgets('GoogleBrandIcon renders cleanly at custom size', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: GoogleBrandIcon(size: 24))),
        ),
      );

      expect(find.byType(GoogleBrandIcon), findsOneWidget);
    });

    testWidgets(
      'AppleGoogleSignInCard displays Google button and Privacy links when signed out',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: AppleGoogleSignInCard()),
            ),
          ),
        );
        await tester.pump();

        // Should show Google sign-in button
        expect(find.text('Pokračovat přes Google'), findsOneWidget);

        // Should show legal links required by Apple Review Guidelines 5.1.1 & 5.1.2
        expect(find.text('Zásadami ochrany soukromí'), findsOneWidget);
        expect(find.text('Podmínkami služby'), findsOneWidget);
      },
    );
  });
}
