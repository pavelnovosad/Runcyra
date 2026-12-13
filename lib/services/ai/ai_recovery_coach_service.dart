import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../models/neuro_biometrics.dart';
import '../offline/offline_mode_service.dart';

class AiRecoveryCoachService {
  AiRecoveryCoachService._();
  static final AiRecoveryCoachService instance = AiRecoveryCoachService._();

  static const String _apiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  /// Analyzes morning biometric readiness and subjective reports to compute an adjusted Strain target.
  /// Generates a premium training recommendation and load multiplier.
  Future<Map<String, dynamic>> analyzeMorningReadiness({
    required String athleteName,
    required double sleepScore, // 0 - 100
    required double hrvStatus, // ms
    required double yesterdayStrain, // 0 - 21
    required String subjectiveFeeling, // Athlete's verbal report
    required NeuroBiometrics neuroData,
  }) async {
    // Cognitive load baseline adjuster
    final double baseMultiplier = neuroData.cognitiveFatigueMultiplier;

    // Execute local biological heuristic immediately offline or without key
    if (OfflineModeService.instance.isOfflineMode || _apiKey.isEmpty) {
      return _generateLocalFallbackAdvice(
        sleepScore,
        hrvStatus,
        baseMultiplier,
      );
    }

    final String prompt =
        'Jsi neurofyziolog a špičkový sportovní coach. '
        'Analyzuj ranní biometrická data a slovní hlášení atleta. Navrhni úpravu tréninkového plánu pro dnešek.\n\n'
        'Atlet: $athleteName\n'
        'Spánek: $sleepScore/100\n'
        'HRV: $hrvStatus ms (Baseline)\n'
        'Včerejší zátěž (Strain): $yesterdayStrain/21\n'
        'Kognitivní únava (Stroop reakce): ${neuroData.cognitiveReactionTimeMs} ms\n'
        'Pocity atleta: "$subjectiveFeeling"\n\n'
        'Vygeneruj výhradně platný JSON objekt s klíči:\n'
        '1. "strain_multiplier": (číslo mezi 0.5 a 1.2 reprezentující doporučenou úpravu tréninkové zátěže)\n'
        '2. "coach_advice": (2-3 věty v češtině, vysoce odborné, chápavé a povzbuzující, navrhující konkrétní typ aktivity a dýchání/regeneraci)';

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
                {'text': prompt},
              ],
            },
          ],
          'generationConfig': {
            'temperature': 0.4,
            'responseMimeType': 'application/json',
          },
        }),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final String text =
            decoded['candidates'][0]['content']['parts'][0]['text'] as String;
        final parsedJson = jsonDecode(text.trim());

        return {
          'strain_multiplier': (parsedJson['strain_multiplier'] as num)
              .toDouble(),
          'coach_advice': parsedJson['coach_advice'] as String,
        };
      } else {
        debugPrint(
          '[AiRecoveryCoach] Gemini API failed with status ${response.statusCode}',
        );
        return _generateLocalFallbackAdvice(
          sleepScore,
          hrvStatus,
          baseMultiplier,
        );
      }
    } catch (e) {
      debugPrint('[AiRecoveryCoach] Exception during Gemini API call: $e');
      return _generateLocalFallbackAdvice(
        sleepScore,
        hrvStatus,
        baseMultiplier,
      );
    }
  }

  /// High-fidelity local biological heuristic in Czech in case API is offline.
  Map<String, dynamic> _generateLocalFallbackAdvice(
    double sleepScore,
    double hrvStatus,
    double baseMultiplier,
  ) {
    double finalMultiplier = 1.0;
    String advice = 'Lokální bio-model detekoval stabilní kondici. ';

    if (sleepScore < 60 || hrvStatus < 40) {
      finalMultiplier = 0.7 * baseMultiplier;
      advice =
          'Vzhledem k nízkému skóre spánku ($sleepScore/100) a sníženému HRV ($hrvStatus ms) dnes doporučuji výhradně lehký regenerační klus nebo kompenzační strečink. Vyhni se zóně 4 a 5 pro ochranu srdce i kloubů.';
    } else if (sleepScore >= 85 && hrvStatus >= 70) {
      finalMultiplier = 1.15 * baseMultiplier;
      advice =
          'Vynikající regenerační profil! Spánek i variabilita tepu jsou na maximu. Tvůj systém je superkompenzován a připraven na intenzivní intervalový trénink nebo dlouhý tempový běh.';
    } else {
      finalMultiplier = 1.0 * baseMultiplier;
      advice =
          'Tvoje biometriky jsou v optimální rovnováze. Dnes je skvělý den pro pokračování ve tvém standardním tréninkovém plánu. Udržuj stabilní tempo a nezapomínej na hydrataci.';
    }

    return {'strain_multiplier': finalMultiplier, 'coach_advice': advice};
  }
}
