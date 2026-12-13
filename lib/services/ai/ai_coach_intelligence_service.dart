import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../offline/offline_mode_service.dart';

class AiCoachIntelligenceService {
  AiCoachIntelligenceService._();
  static final AiCoachIntelligenceService instance =
      AiCoachIntelligenceService._();

  static const String _apiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  /// Calls Google Gemini API to analyze a workout and player feedback.
  /// Generates extremely tailored, professional feedback in Czech.
  Future<String> generateWorkoutFeedback({
    required String athleteName,
    required String activityType,
    required double distanceKm,
    required Duration duration,
    required int perceivedExertion, // RPE 1-10
    required String athleteFeedback,
    String? heartRateStats,
  }) async {
    // Use local Czech physiological coach heuristic offline or when key is unset
    if (OfflineModeService.instance.isOfflineMode || _apiKey.isEmpty) {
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
      final response = await http.post(
        Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$_apiKey',
        ),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': formattedPrompt},
              ],
            },
          ],
          'generationConfig': {'temperature': 0.7, 'maxOutputTokens': 150},
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final String text =
            decoded['candidates'][0]['content']['parts'][0]['text'] as String;
        return text.trim();
      } else {
        debugPrint(
          '[AiCoach] Gemini API failed with status ${response.statusCode}: ${response.body}',
        );
        return _generateLocalFallbackFeedback(
          activityType,
          distanceKm,
          perceivedExertion,
        );
      }
    } catch (e) {
      debugPrint('[AiCoach] Exception during Gemini API call: $e');
      return _generateLocalFallbackFeedback(
        activityType,
        distanceKm,
        perceivedExertion,
      );
    }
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
