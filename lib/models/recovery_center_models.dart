import 'package:flutter/material.dart';

enum RecoveryCenterActionRoute { training, nutrition, sleep, signals }

class RecoveryCenterAction {
  const RecoveryCenterAction({
    required this.title,
    required this.detail,
    required this.route,
    required this.accent,
    required this.icon,
  });

  final String title;
  final String detail;
  final RecoveryCenterActionRoute route;
  final Color accent;
  final IconData icon;
}

class RecoveryCenterSnapshot {
  const RecoveryCenterSnapshot({
    required this.score,
    required this.label,
    required this.summary,
    required this.primaryMessage,
    required this.readinessValue,
    required this.bodyEnergyValue,
    required this.fuelValue,
    required this.loadValue,
    required this.functionalAgeLabel,
    required this.signalCoverageLabel,
    required this.actions,
    required this.recoveryDebtValue,
    this.readinessScore,
    this.readinessStatus,
    this.bodyEnergyScore,
    this.fuelScore,
    this.loadScore,
    this.recoveryDebtScore,
  });

  final int score;
  final String label;
  final String summary;
  final String primaryMessage;
  final String readinessValue;
  final String bodyEnergyValue;
  final String fuelValue;
  final String loadValue;
  final String functionalAgeLabel;
  final String signalCoverageLabel;
  final List<RecoveryCenterAction> actions;
  final String recoveryDebtValue;

  final int? readinessScore;
  final String? readinessStatus;
  final int? bodyEnergyScore;
  final int? fuelScore;
  final int? loadScore;
  final double? recoveryDebtScore;

  int get safeReadinessScore => readinessScore ?? _extractInt(readinessValue);
  int get safeBodyEnergyScore =>
      bodyEnergyScore ?? _extractInt(bodyEnergyValue);
  int get safeFuelScore => fuelScore ?? _extractInt(fuelValue);
  int get safeLoadScore => loadScore ?? _extractInt(loadValue);
  double get safeRecoveryDebtScore =>
      recoveryDebtScore ?? _extractDouble(recoveryDebtValue);

  String get safeReadinessStatus {
    if (readinessStatus != null && readinessStatus!.trim().isNotEmpty) {
      return readinessStatus!.trim();
    }
    final stripped = readinessValue
        .replaceFirst(RegExp(r'^\d+/100\s*'), '')
        .trim();
    return stripped;
  }

  static int _extractInt(String value) {
    final match = RegExp(r'(\d+)').firstMatch(value);
    return match != null ? (int.tryParse(match.group(1)!) ?? 0) : 0;
  }

  static double _extractDouble(String value) {
    final match = RegExp(r'([0-9]+(?:\.[0-9]+)?)').firstMatch(value);
    return match != null ? (double.tryParse(match.group(1)!) ?? 0.0) : 0.0;
  }
}
