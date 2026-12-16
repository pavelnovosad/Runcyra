import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/social/feed_models.dart';

void main() {
  group('Social Feed Security (8d6b0963)', () {
    test(
      'FeedActivityEntry.sanitizeAvatarUrl permits public HTTPS URLs only',
      () {
        expect(
          FeedActivityEntry.sanitizeAvatarUrl(
            'https://cdn.example.com/avatars/u1.png',
          ),
          'https://cdn.example.com/avatars/u1.png',
        );
        expect(FeedActivityEntry.sanitizeAvatarUrl(null), isNull);
        expect(FeedActivityEntry.sanitizeAvatarUrl('   '), isNull);

        for (final unsafe in const <String>[
          'http://cdn.example.com/avatar.png',
          'javascript:alert(1)',
          'data:image/png;base64,iVBOR',
          'file:///etc/passwd',
          'https://localhost/avatar.png',
          'https://127.0.0.1/avatar.png',
          'https://169.254.169.254/latest/meta-data',
          'https://[::1]/avatar.png',
          'https://service.internal/avatar.png',
          'https://user:pass@cdn.example.com/avatar.png',
        ]) {
          expect(
            FeedActivityEntry.sanitizeAvatarUrl(unsafe),
            isNull,
            reason: '$unsafe must be rejected before passing to NetworkImage',
          );
        }
      },
    );

    test(
      'FeedActivityEntry.fromJson accepts opaque userRef and strips unsafe userAvatarUrl',
      () {
        final entry = FeedActivityEntry.fromJson(<String, dynamic>{
          'id': 'feed-sec-1',
          'userRef': 'a1b2c3d4e5f60718',
          'userName': 'Athlete #1',
          'userAvatarUrl': 'http://169.254.169.254/ssrf.png',
          'title': 'Morning Tempo',
          'activityType': 'running',
          'distanceKm': 10.0,
          'durationSeconds': 2400,
          'kudosCount': 1,
          'timestamp': '2026-12-16T08:00:00Z',
        });

        expect(entry.userId, 'a1b2c3d4e5f60718');
        expect(entry.userAvatarUrl, isNull);
      },
    );
  });
}
