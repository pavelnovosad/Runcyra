class MeetScheduleEvent {
  final String time; // e.g., "19:05"
  final String discipline; // e.g., "100m", "Pole Vault"
  final String gender; // "men" or "women"
  final String round; // "heats", "semi-final", or "final"

  const MeetScheduleEvent({
    required this.time,
    required this.discipline,
    required this.gender,
    required this.round,
  });

  Map<String, dynamic> toJson() => {
    'time': time,
    'discipline': discipline,
    'gender': gender,
    'round': round,
  };

  factory MeetScheduleEvent.fromJson(Map<String, dynamic> json) =>
      MeetScheduleEvent(
        time: json['time'] as String,
        discipline: json['discipline'] as String,
        gender: json['gender'] as String,
        round: json['round'] as String,
      );
}

class UpcomingMeet {
  final String id;
  final String name;
  final String venue;
  final DateTime date;
  final String tier; // "diamond", "continental_gold", "championship"
  final List<MeetScheduleEvent> schedule;

  const UpcomingMeet({
    required this.id,
    required this.name,
    required this.venue,
    required this.date,
    required this.tier,
    required this.schedule,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'venue': venue,
    'date': date.toIso8601String(),
    'tier': tier,
    'schedule': schedule.map((e) => e.toJson()).toList(),
  };

  factory UpcomingMeet.fromJson(Map<String, dynamic> json) => UpcomingMeet(
    id: json['id'] as String,
    name: json['name'] as String,
    venue: json['venue'] as String,
    date: DateTime.parse(json['date'] as String),
    tier: json['tier'] as String,
    schedule: (json['schedule'] as List<dynamic>)
        .map((e) => MeetScheduleEvent.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
