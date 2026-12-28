import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/meet_data.dart';
import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/meet_calendar_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';

class MockApiClient extends ApiClient {
  final List<Map<String, dynamic>> mockMeetsResponse;
  final bool shouldThrow;
  int getCallCount = 0;

  MockApiClient({required this.mockMeetsResponse, this.shouldThrow = false});

  @override
  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    Duration? timeout,
    String? authTokenOverride,
    Map<String, String>? extraHeaders,
    bool skipOfflineCheck = false,
  }) async {
    getCallCount++;
    if (shouldThrow) {
      throw Exception('Mock connection error');
    }
    if (endpoint == '/api/v1/meets') {
      return mockMeetsResponse;
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MeetCalendarService Remote API Integration Tests', () {
    final pivotDate = DateTime(2026, 6, 12, 12, 0, 0);

    setUpAll(() {
      SharedPreferences.setMockInitialValues({});
    });

    setUp(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      MeetCalendarService.clearCache();
      MeetCalendarService.mockApiClient = null;
      await OfflineModeService.instance.setOfflineMode(false);
    });

    tearDown(() async {
      MeetCalendarService.clearCache();
      MeetCalendarService.mockApiClient = null;
      await OfflineModeService.instance.setOfflineMode(true);
    });

    test('fetchMeets returns remote meets on success', () async {
      final mockData = [
        {
          'id': 'meet_mock_api',
          'name': 'API Meet',
          'venue': 'Mock Venue',
          'countryCode': 'USA',
          'date': pivotDate.toIso8601String(),
          'tier': 'diamondLeague',
          'events': ['100m'],
          'schedule': {'100m': '12:00'},
          'weather': 'Sunny',
          'results': null,
        },
      ];

      final mockClient = MockApiClient(mockMeetsResponse: mockData);
      MeetCalendarService.mockApiClient = mockClient;

      final service = const MeetCalendarService();
      final meets = await service.fetchMeets(pivotDate);

      expect(mockClient.getCallCount, 1);
      expect(meets.length, 1);
      expect(meets.first.id, 'meet_mock_api');
      expect(meets.first.name, 'API Meet');
      expect(meets.first.tier, MeetTier.diamondLeague);
    });

    test('fetchMeets falls back to local meets on API error', () async {
      final mockClient = MockApiClient(
        mockMeetsResponse: [],
        shouldThrow: true,
      );
      MeetCalendarService.mockApiClient = mockClient;

      final service = const MeetCalendarService();
      final meets = await service.fetchMeets(pivotDate);

      // Verify call count was 1 (it tried to fetch)
      expect(mockClient.getCallCount, 1);

      // Verify it fell back to local meets (expecting 7 items)
      expect(meets.length, 7);
      expect(meets.any((m) => m.id == 'meet_prague_odlozil'), isTrue);
    });
  });
}
