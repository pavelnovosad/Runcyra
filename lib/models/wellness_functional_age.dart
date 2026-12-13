class WellnessFunctionalAgeContributor {
  const WellnessFunctionalAgeContributor({
    required this.label,
    required this.impactYears,
    required this.detail,
    required this.positive,
  });

  final String label;
  final double impactYears;
  final String detail;
  final bool positive;
}

class WellnessFunctionalAgeInsight {
  const WellnessFunctionalAgeInsight({
    required this.chronologicalAge,
    required this.functionalAge,
    required this.deltaYears,
    required this.statusLabel,
    required this.summary,
    required this.paceOfAging,
    required this.paceLabel,
    required this.contributors,
    required this.missingSignals,
  });

  final double chronologicalAge;
  final double functionalAge;
  final double deltaYears;
  final String statusLabel;
  final String summary;
  final double paceOfAging;
  final String paceLabel;
  final List<WellnessFunctionalAgeContributor> contributors;
  final List<String> missingSignals;
}
