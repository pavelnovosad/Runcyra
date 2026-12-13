import 'package:flutter/material.dart';

class CoachSeatCard {
  const CoachSeatCard({
    required this.id,
    required this.name,
    required this.role,
    required this.activeClients,
    required this.loadScore,
    required this.focusLabel,
    required this.accent,
  });

  final String id;
  final String name;
  final String role;
  final int activeClients;
  final int loadScore;
  final String focusLabel;
  final Color accent;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'role': role,
    'activeClients': activeClients,
    'loadScore': loadScore,
    'focusLabel': focusLabel,
    'accent': accent.toARGB32(),
  };

  factory CoachSeatCard.fromJson(Map<String, dynamic> json) {
    return CoachSeatCard(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      role: json['role']?.toString() ?? 'Coach',
      activeClients: (json['activeClients'] as num?)?.round() ?? 0,
      loadScore: (json['loadScore'] as num?)?.round() ?? 0,
      focusLabel: json['focusLabel']?.toString() ?? 'General',
      accent: Color((json['accent'] as num?)?.toInt() ?? 0xFF38BDF8),
    );
  }
}

class ClientRiskCard {
  const ClientRiskCard({
    required this.name,
    required this.riskLabel,
    required this.summary,
    required this.priorityLabel,
    required this.accent,
  });

  final String name;
  final String riskLabel;
  final String summary;
  final String priorityLabel;
  final Color accent;
}

class RevenueLaneCard {
  const RevenueLaneCard({
    required this.title,
    required this.clients,
    required this.monthlyValue,
    required this.renewalPressure,
    required this.accent,
  });

  final String title;
  final int clients;
  final int monthlyValue;
  final String renewalPressure;
  final Color accent;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'clients': clients,
    'monthlyValue': monthlyValue,
    'renewalPressure': renewalPressure,
    'accent': accent.toARGB32(),
  };

  factory RevenueLaneCard.fromJson(Map<String, dynamic> json) {
    return RevenueLaneCard(
      title: json['title']?.toString() ?? '',
      clients: (json['clients'] as num?)?.round() ?? 0,
      monthlyValue: (json['monthlyValue'] as num?)?.round() ?? 0,
      renewalPressure: json['renewalPressure']?.toString() ?? 'Stable',
      accent: Color((json['accent'] as num?)?.toInt() ?? 0xFF22C55E),
    );
  }
}

class CoachOpsMetric {
  const CoachOpsMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.summary,
    required this.progress,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final String summary;
  final double progress;
  final Color accent;
}

class CoachOpsSnapshot {
  const CoachOpsSnapshot({
    required this.workspaceScore,
    required this.workspaceLabel,
    required this.workspaceSummary,
    required this.metrics,
    required this.seats,
    required this.riskBoard,
    required this.revenueLanes,
  });

  final int workspaceScore;
  final String workspaceLabel;
  final String workspaceSummary;
  final List<CoachOpsMetric> metrics;
  final List<CoachSeatCard> seats;
  final List<ClientRiskCard> riskBoard;
  final List<RevenueLaneCard> revenueLanes;
}
