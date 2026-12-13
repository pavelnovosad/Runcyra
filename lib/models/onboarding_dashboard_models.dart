import 'package:flutter/material.dart';

class OnboardingDashboardModule {
  const OnboardingDashboardModule({
    required this.title,
    required this.detail,
    required this.accent,
    required this.icon,
  });

  final String title;
  final String detail;
  final Color accent;
  final IconData icon;
}

class OnboardingDashboardPreview {
  const OnboardingDashboardPreview({
    required this.modeTitle,
    required this.heroSummary,
    required this.dailyRitualLine,
    required this.returnHookLine,
    required this.firstWeekFocus,
    required this.modules,
  });

  final String modeTitle;
  final String heroSummary;
  final String dailyRitualLine;
  final String returnHookLine;
  final List<String> firstWeekFocus;
  final List<OnboardingDashboardModule> modules;
}
