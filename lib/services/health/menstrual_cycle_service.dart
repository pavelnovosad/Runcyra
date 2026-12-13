import '../../models/cycle_command_models.dart';
import 'cycle_command_service.dart';

class MenstrualCycleService {
  MenstrualCycleService._();
  static final MenstrualCycleService instance = MenstrualCycleService._();

  final CycleCommandService _commandService = CycleCommandService();

  Future<CycleCommandSnapshot> getSnapshot() async {
    return _commandService.build();
  }

  Future<void> saveLog({
    required int flowLevel,
    required List<String> symptoms,
    required String note,
  }) async {
    await _commandService.addLogEntry(
      flowLevel: flowLevel,
      symptoms: symptoms,
      note: note,
    );
  }

  Future<void> saveSettings({
    required DateTime lastCycleStart,
    required int cycleLengthDays,
    required int periodLengthDays,
  }) async {
    await _commandService.saveSettings(
      CycleCommandSettings(
        lastCycleStart: lastCycleStart,
        cycleLengthDays: cycleLengthDays,
        periodLengthDays: periodLengthDays,
      ),
    );
  }

  /// Získá název fáze v češtině.
  String getPhaseNameCz(CyclePhase phase) {
    switch (phase) {
      case CyclePhase.menstrual:
        return 'Menstruační fáze';
      case CyclePhase.follicular:
        return 'Folikulární fáze';
      case CyclePhase.ovulatory:
        return 'Ovulační fáze';
      case CyclePhase.luteal:
        return 'Luteální fáze';
    }
  }

  /// Získá doporučení v češtině pro aktuální fázi cyklu.
  String getTrainingAdvice(CyclePhase phase) {
    switch (phase) {
      case CyclePhase.menstrual:
        return 'Priorita na lehký aerobní běh, regenerační cvičení a spánek. Netlač na vysokou intenzitu.';
      case CyclePhase.follicular:
        return 'Estrogen stoupá. Skvělý čas pro náročné silové tréninky, tempové běhy a rozvoj rychlosti.';
      case CyclePhase.ovulatory:
        return 'Estrogen vrcholí. Máš maximum síly na překonávání osobních rekordů! Dbej na stabilitu kloubů a vazů.';
      case CyclePhase.luteal:
        return 'Progesteron stoupá. Zvýšená teplota a tepová frekvence. Zaměř se na stabilní aerobní vytrvalost a kvalitní pitný režim.';
    }
  }

  /// Vrací doporučený multiplikátor tréninkové zátěže (0.0 až 1.0) na základě fáze a symptom loadu.
  double getLoadMultiplier(CyclePhase phase, int symptomLoad) {
    double base = switch (phase) {
      CyclePhase.menstrual => 0.75,
      CyclePhase.follicular => 1.0,
      CyclePhase.ovulatory => 1.0,
      CyclePhase.luteal => 0.85,
    };

    // Snížení podle závažnosti symptomů
    if (symptomLoad > 60) {
      base -= 0.20;
    } else if (symptomLoad > 30) {
      base -= 0.10;
    }

    return base.clamp(0.5, 1.0);
  }
}
