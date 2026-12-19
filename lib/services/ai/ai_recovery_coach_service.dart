import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../models/neuro_biometrics.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../api/endpoints.dart';
import '../offline/offline_mode_service.dart';

class AiRecoveryCoachService {
  AiRecoveryCoachService._();
  static final AiRecoveryCoachService instance = AiRecoveryCoachService._();

  /// Analyzes morning biometric readiness via authenticated backend AI proxy
  /// (never bundling LLM API keys in the client) with local Czech fallback.
  Future<Map<String, dynamic>> analyzeMorningReadiness({
    required String athleteName,
    required double sleepScore, // 0 - 100
    required double hrvStatus, // ms
    required double yesterdayStrain, // 0 - 21
    required String subjectiveFeeling, // Athlete's verbal report
    required NeuroBiometrics neuroData,
  }) async {
    final double baseMultiplier = neuroData.cognitiveFatigueMultiplier;
    final token = ApiClient.globalAuthToken;

    if (OfflineModeService.instance.isOfflineMode ||
        !ApiConfig.isBackendConfigured ||
        token == null ||
        token.isEmpty) {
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
      final response = await ApiClient.shared.post(
        Endpoints.coachChat,
        body: {'message': prompt},
      );
      final rawText =
          (response['reply'] ?? response['message'] ?? response['response'])
              ?.toString()
              .trim();
      if (rawText != null && rawText.startsWith('{')) {
        final parsedJson = jsonDecode(rawText) as Map<String, dynamic>;
        final mult = parsedJson['strain_multiplier'];
        final advice = parsedJson['coach_advice']?.toString();
        if (mult is num && advice != null && advice.isNotEmpty) {
          return {'strain_multiplier': mult.toDouble(), 'coach_advice': advice};
        }
      }
    } catch (e) {
      debugPrint('[AiRecoveryCoach] Exception during backend AI call: $e');
    }
    return _generateLocalFallbackAdvice(sleepScore, hrvStatus, baseMultiplier);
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
