class TopListEntry {
  final int rank;
  final String mark;
  final String? wind;
  final String athleteName;
  final String athleteId; // ID from World Athletics URL
  final String countryCode;
  final DateTime? dob;
  final String venue;
  final DateTime date;
  final String discipline;
  final String ageCategory;
  final String environment;
  final String year;

  TopListEntry({
    required this.rank,
    required this.mark,
    this.wind,
    required this.athleteName,
    required this.athleteId,
    required this.countryCode,
    this.dob,
    required this.venue,
    required this.date,
    required this.discipline,
    required this.ageCategory,
    required this.environment,
    required this.year,
  });

  factory TopListEntry.fromJson(Map<String, dynamic> json) {
    return TopListEntry(
      rank: json['rank'] as int,
      mark: json['mark'] as String,
      wind: json['wind'] as String?,
      athleteName: json['athleteName'] as String,
      athleteId: json['athleteId'] as String,
      countryCode: json['countryCode'] as String,
      dob: json['dob'] != null ? DateTime.parse(json['dob'] as String) : null,
      venue: json['venue'] as String,
      date: DateTime.parse(json['date'] as String),
      discipline: json['discipline'] as String,
      ageCategory: json['ageCategory'] as String,
      environment: json['environment'] as String,
      year: json['year'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'mark': mark,
      'wind': wind,
      'athleteName': athleteName,
      'athleteId': athleteId,
      'countryCode': countryCode,
      'dob': dob?.toIso8601String(),
      'venue': venue,
      'date': date.toIso8601String(),
      'discipline': discipline,
      'ageCategory': ageCategory,
      'environment': environment,
      'year': year,
    };
  }
}
