import 'api_config.dart';

/// API endpoint definitions
class Endpoints {
  // Auth endpoints
  static String stravaConnect(String userId) =>
      '${ApiConfig.stravaConnectEndpoint}/$userId';
  static String stravaCallback = ApiConfig.stravaCallbackEndpoint;
  static String stravaExchange = ApiConfig.stravaExchangeEndpoint;
  static String stravaStatus = ApiConfig.stravaStatusEndpoint;
  static String disconnectStrava = ApiConfig.disconnectEndpoint;

  // Activity endpoints
  static String activities(String userId) =>
      '${ApiConfig.activitiesEndpoint}/$userId';
  static String activity(String activityId) =>
      '${ApiConfig.activitiesEndpoint}/activity/$activityId';
  static String activityByStrava(String stravaActivityId) =>
      '${ApiConfig.activitiesEndpoint}/strava/$stravaActivityId';
  static String syncActivities = ApiConfig.syncEndpoint;

  // Stats endpoints
  static String stats(String userId) => '${ApiConfig.statsEndpoint}/$userId';
  static String weeklyStats(String userId) =>
      '${ApiConfig.statsEndpoint}/$userId/weekly';
  static String dailyStats(String userId) =>
      '${ApiConfig.statsEndpoint}/$userId/daily';

  // AI Coach Chat & Athlete Story endpoints (Stage 8)
  static const String coachChat = '/api/v1/ai/coach/chat';
  static const String chatSessions = '/api/v1/ai/coach/chat/sessions';
  static const String athleteStory = '/api/v1/ai/athlete-story';
}
