import 'package:flutter/material.dart';

import '../../models/client_plan_export_models.dart';
import '../../models/day_planner_command_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_os_models.dart';
import '../day_planner/day_planner_command_service.dart';
import '../weekly/weekly_os_service.dart';

class ClientPlanExportService {
  ClientPlanExportService({
    WeeklyOsService? weeklyOsService,
    DayPlannerCommandService? dayPlannerService,
  }) : _weeklyOsService = weeklyOsService ?? WeeklyOsService(),
       _dayPlannerService = dayPlannerService ?? DayPlannerCommandService();

  final WeeklyOsService _weeklyOsService;
  final DayPlannerCommandService _dayPlannerService;

  Future<ClientPlanExportSnapshot> build({required UserProfile profile}) async {
    final weeklyOs = await _weeklyOsService.build(profile: profile);
    final dayPlanner = await _dayPlannerService.build(profile: profile);

    final exportScore =
        ((weeklyOs.weekScore * 0.56) + (dayPlanner.plannerScore * 0.44))
            .round()
            .clamp(0, 100);

    final sections = _buildSections(weeklyOs: weeklyOs, dayPlanner: dayPlanner);
    final headerTitle = '${profile.name} plan';
    final headerSubtitle =
        'A translated client plan built from week rhythm and day execution logic.';

    return ClientPlanExportSnapshot(
      exportScore: exportScore,
      exportLabel: exportScore >= 80
          ? 'Plan Export Strong'
          : exportScore >= 64
          ? 'Plan Export Ready'
          : 'Plan Export Thin',
      exportSummary:
          'This layer is stronger than a normal export because it translates system logic into a client-facing plan instead of dumping internal scores and labels.',
      headerTitle: headerTitle,
      headerSubtitle: headerSubtitle,
      metrics: <ClientPlanExportMetric>[
        ClientPlanExportMetric(
          label: 'Clarity',
          value: '$exportScore',
          unit: '/100',
          status: exportScore >= 80
              ? 'Clear'
              : exportScore >= 64
              ? 'Usable'
              : 'Dense',
          summary:
              'Measures whether the plan is translated cleanly enough for a client to act on it without needing the whole command system explained live.',
          progress: exportScore / 100,
          accent: const Color(0xFF22C55E),
        ),
        ClientPlanExportMetric(
          label: 'Week rhythm',
          value: '${weeklyOs.weekScore}',
          unit: '/100',
          status: weeklyOs.weekLabel,
          summary:
              'A good export preserves the weekly rhythm, so the client understands the role of each day instead of seeing seven isolated tasks.',
          progress: weeklyOs.weekScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        ClientPlanExportMetric(
          label: 'Day execution',
          value: '${dayPlanner.plannerScore}',
          unit: '/100',
          status: dayPlanner.plannerLabel,
          summary:
              'A strong export also tells the client how to carry the best day, not only what the week should theoretically look like.',
          progress: dayPlanner.plannerScore / 100,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      sections: sections,
      shareText: _buildShareText(
        title: headerTitle,
        subtitle: headerSubtitle,
        sections: sections,
      ),
    );
  }

  List<ClientPlanExportSection> _buildSections({
    required WeeklyOsSnapshot weeklyOs,
    required DayPlannerCommandSnapshot dayPlanner,
  }) {
    final weekBullets = weeklyOs.rhythm
        .map((item) => '${item.title}: ${item.summary}')
        .toList(growable: false);
    final dayBullets = dayPlanner.timeline
        .map((item) => '${item.title}: ${item.summary}')
        .toList(growable: false);
    final protectBullets = <String>[
      ...weeklyOs.pressures.map((item) => '${item.title}: ${item.summary}'),
      ...dayPlanner.pressures.map((item) => '${item.title}: ${item.summary}'),
    ];

    return <ClientPlanExportSection>[
      ClientPlanExportSection(
        title: 'Week rhythm',
        summary:
            'The plan gives each part of the week a role so training and recovery stop fighting each other.',
        bullets: weekBullets,
        accent: const Color(0xFF38BDF8),
      ),
      ClientPlanExportSection(
        title: 'Best day execution',
        summary:
            'This section explains how to carry the strongest day so energy actually turns into a useful result.',
        bullets: dayBullets,
        accent: const Color(0xFF22C55E),
      ),
      ClientPlanExportSection(
        title: 'Protection rules',
        summary:
            'These are the guardrails that stop the week from bending when pressure rises.',
        bullets: protectBullets,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  String _buildShareText({
    required String title,
    required String subtitle,
    required List<ClientPlanExportSection> sections,
  }) {
    final buffer = StringBuffer()
      ..writeln(title)
      ..writeln(subtitle)
      ..writeln();

    for (final section in sections) {
      buffer.writeln(section.title);
      buffer.writeln(section.summary);
      for (final bullet in section.bullets) {
        buffer.writeln('- $bullet');
      }
      buffer.writeln();
    }

    return buffer.toString().trim();
  }
}
