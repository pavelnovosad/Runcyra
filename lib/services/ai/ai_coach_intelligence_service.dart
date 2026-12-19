import 'package:flutter/foundation.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../api/endpoints.dart';
import '../offline/offline_mode_service.dart';

class AiCoachIntelligenceService {
  AiCoachIntelligenceService._();
  static final AiCoachIntelligenceService instance =
      AiCoachIntelligenceService._();

  /// Generates tailored workout feedback via authenticated backend AI proxy
  /// (never bundling LLM API keys in the client) with local Czech fallback.
  Future<String> generateWorkoutFeedback({
    required String athleteName,
    required String activityType,
    required double distanceKm,
    required Duration duration,
    required int perceivedExertion, // RPE 1-10
    required String athleteFeedback,
    String? heartRateStats,
  }) async {
    final token = ApiClient.globalAuthToken;
    if (OfflineModeService.instance.isOfflineMode ||
        !ApiConfig.isBackendConfigured ||
        token == null ||
        token.isEmpty) {
      return _generateLocalFallbackFeedback(
        activityType,
        distanceKm,
        perceivedExertion,
      );
    }
    const String prompt =
        'Jsi špičkový olympijský atletický trenér a sportovní fyziolog. '
        'Analyzuj tento běžecký/cyklistický trénink a vygeneruj vysoce profesionální, realistické a '
        'motivující zhodnocení v češtině (2-3 věty). Buď přímý, vyhni se prázdným frázím a navrhni '
        'konkrétní regenerační postup.\n\n'
        'Atlet: {name}\n'
        'Disciplína: {activity}\n'
        'Vzdálenost: {distance} km\n'
        'Čas: {duration}\n'
        'Pociťované úsilí (RPE): {rpe}/10\n'
        'Pocity atleta: "{feedback}"\n'
        '{hr_context}';

    final hrContext = heartRateStats != null
        ? 'Tepová frekvence: $heartRateStats'
        : '';
    final formattedPrompt = prompt
        .replaceAll('{name}', athleteName)
        .replaceAll('{activity}', activityType)
        .replaceAll('{distance}', distanceKm.toStringAsFixed(2))
        .replaceAll('{duration}', _formatDuration(duration))
        .replaceAll('{rpe}', perceivedExertion.toString())
        .replaceAll('{feedback}', athleteFeedback)
        .replaceAll('{hr_context}', hrContext);

    try {
      final response = await ApiClient.shared.post(
        Endpoints.coachChat,
        body: {'message': formattedPrompt},
      );
      final text =
          (response['reply'] ?? response['message'] ?? response['response'])
              ?.toString()
              .trim();
      if (text != null && text.isNotEmpty) {
        return text;
      }
    } catch (e) {
      debugPrint('[AiCoach] Exception during backend AI call: $e');
    }
    return _generateLocalFallbackFeedback(
      activityType,
      distanceKm,
      perceivedExertion,
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    return hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m';
  }

  /// High quality local czech feedback engine in case API fails or key is missing.
  String _generateLocalFallbackFeedback(
    String activity,
    double distance,
    int rpe,
  ) {
    if (rpe >= 8) {
      return 'Klobouček před dnešní intenzitou! Na vzdálenosti ${distance.toStringAsFixed(1)} km jsi šel/šla do plných. '
          'Dnes se zaměř na kvalitní spánek a doplň sacharidy s proteiny do 30 minut od zátěže.';
    } else if (rpe <= 4) {
      return 'Skvělý regenerační trénink. Udržení nízké intenzity na trase ${distance.toStringAsFixed(1)} km '
          'je přesně to, co tvůj kardiovaskulární systém potřebuje k obnově sil před dalším těžkým blokem.';
    } else {
      return 'Solidní aerobní práce na ${distance.toStringAsFixed(1)} km v optimální zóně. '
          'Svaly odvedly skvělou vytrvalostní práci. Nezapomeň na lehký strečink a dostatek tekutin s elektrolyty.';
    }
  }
}
