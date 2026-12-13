enum MeetTier {
  diamondLeague,
  continentalTourGold,
  nationalChampionship,
  regional,
}

extension MeetTierExtension on MeetTier {
  String get displayName {
    switch (this) {
      case MeetTier.diamondLeague:
        return 'Diamond League';
      case MeetTier.continentalTourGold:
        return 'Continental Tour Gold';
      case MeetTier.nationalChampionship:
        return 'National Championship';
      case MeetTier.regional:
        return 'Regional Meet';
    }
  }
}

class MeetResultEntry {
  final int rank;
  final String athleteName;
  final String mark;
  final String countryCode;

  const MeetResultEntry({
    required this.rank,
    required this.athleteName,
    required this.mark,
    required this.countryCode,
  });

  factory MeetResultEntry.fromJson(Map<String, dynamic> json) {
    return MeetResultEntry(
      rank: json['rank'] as int,
      athleteName: json['athleteName'] as String,
      mark: json['mark'] as String,
      countryCode: json['countryCode'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rank': rank,
      'athleteName': athleteName,
      'mark': mark,
      'countryCode': countryCode,
    };
  }
}

class MeetData {
  final String id;
  final String name;
  final String venue;
  final String countryCode;
  final DateTime date;
  final MeetTier tier;
  final List<String> events;
  final Map<String, String> schedule;
  final String weather;
  final Map<String, List<MeetResultEntry>>? results;

  const MeetData({
    required this.id,
    required this.name,
    required this.venue,
    required this.countryCode,
    required this.date,
    required this.tier,
    required this.events,
    required this.schedule,
    required this.weather,
    this.results,
  });

  factory MeetData.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'] as Map<String, dynamic>?;
    Map<String, List<MeetResultEntry>>? parsedResults;
    if (rawResults != null) {
      parsedResults = rawResults.map((key, value) {
        final list = value as List<dynamic>;
        return MapEntry(
          key,
          list
              .map(
                (item) =>
                    MeetResultEntry.fromJson(item as Map<String, dynamic>),
              )
              .toList(),
        );
      });
    }

    return MeetData(
      id: json['id'] as String,
      name: json['name'] as String,
      venue: json['venue'] as String,
      countryCode: json['countryCode'] as String,
      date: DateTime.parse(json['date'] as String),
      tier: MeetTier.values.firstWhere((e) => e.name == json['tier']),
      events: List<String>.from(json['events'] as List),
      schedule: Map<String, String>.from(json['schedule'] as Map),
      weather: json['weather'] as String,
      results: parsedResults,
    );
  }

  Map<String, dynamic> toJson() {
    final rawResults = results?.map((key, value) {
      return MapEntry(key, value.map((item) => item.toJson()).toList());
    });

    return {
      'id': id,
      'name': name,
      'venue': venue,
      'countryCode': countryCode,
      'date': date.toIso8601String(),
      'tier': tier.name,
      'events': events,
      'schedule': schedule,
      'weather': weather,
      'results': rawResults,
    };
  }

  bool isCompleted(DateTime now) {
    // A meet is completed if its date is in the past (more than 24 hours ago)
    return date.isBefore(now.subtract(const Duration(days: 1)));
  }

  bool isLive(DateTime now) {
    // A meet is live if it takes place today
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool isUpcoming(DateTime now) {
    return date.isAfter(now) && !isLive(now);
  }
}
