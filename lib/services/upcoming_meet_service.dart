import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/upcoming_meet_models.dart';
import 'push_notification_handler.dart';

class UpcomingMeetService {
  static const String _kRemindedMeetsKey = 'athletics_reminded_meets_v1';

  // In-memory list of upcoming meets for the 2026 season
  static final List<UpcomingMeet> _meetsDatabase = [
    UpcomingMeet(
      id: 'doha_2026',
      name: 'Diamond League Doha',
      venue: 'Doha, QAT',
      date: DateTime(2026, 6, 15, 18, 0),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '18:05',
          discipline: 'Pole Vault',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '18:15',
          discipline: 'Triple Jump',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:04',
          discipline: '400m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:15',
          discipline: '1500m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:30',
          discipline: '100m',
          gender: 'women',
          round: 'heats',
        ),
        MeetScheduleEvent(
          time: '19:53',
          discipline: '3000m Steeplechase',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:12',
          discipline: '100m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:25',
          discipline: '100m',
          gender: 'women',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'rabat_2026',
      name: 'Meeting International Mohammed VI',
      venue: 'Rabat, MAR',
      date: DateTime(2026, 6, 22, 19, 0),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '19:10',
          discipline: 'High Jump',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:20',
          discipline: 'Discus Throw',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:05',
          discipline: '800m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:20',
          discipline: '200m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:35',
          discipline: '110m Hurdles',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:50',
          discipline: '3000m Steeplechase',
          gender: 'women',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'rome_2026',
      name: 'Golden Gala Pietro Mennea',
      venue: 'Rome, ITA',
      date: DateTime(2026, 6, 30, 19, 30),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '19:35',
          discipline: 'Pole Vault',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:45',
          discipline: 'Shot Put',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:04',
          discipline: '400m Hurdles',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:15',
          discipline: '100m Hurdles',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:30',
          discipline: '5000m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:55',
          discipline: '100m',
          gender: 'men',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'oslo_2026',
      name: 'Bislett Games',
      venue: 'Oslo, NOR',
      date: DateTime(2026, 7, 8, 19, 0),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '19:05',
          discipline: 'Long Jump',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:15',
          discipline: 'Pole Vault',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:04',
          discipline: '400m Hurdles',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:18',
          discipline: '800m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:30',
          discipline: '5000m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:50',
          discipline: 'Dream Mile (1609m)',
          gender: 'men',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'ostrava_2026',
      name: 'Zlatá Tretra Ostrava',
      venue: 'Ostrava, CZE',
      date: DateTime(2026, 7, 15, 17, 0),
      tier: 'continental_gold',
      schedule: const [
        MeetScheduleEvent(
          time: '17:15',
          discipline: 'Javelin Throw',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '17:30',
          discipline: 'High Jump',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '18:05',
          discipline: '100m',
          gender: 'women',
          round: 'heats',
        ),
        MeetScheduleEvent(
          time: '18:25',
          discipline: '800m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '18:40',
          discipline: '400m Hurdles',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:00',
          discipline: '100m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:15',
          discipline: '100m',
          gender: 'men',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'paris_2026',
      name: 'Meeting de Paris',
      venue: 'Paris, FRA',
      date: DateTime(2026, 7, 20, 18, 30),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '18:40',
          discipline: 'High Jump',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '18:50',
          discipline: 'Pole Vault',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:35',
          discipline: '110m Hurdles',
          gender: 'men',
          round: 'heats',
        ),
        MeetScheduleEvent(
          time: '20:05',
          discipline: '400m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:20',
          discipline: '800m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:35',
          discipline: '110m Hurdles',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:50',
          discipline: '200m',
          gender: 'men',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'monaco_2026',
      name: 'Herculis EBS Monaco',
      venue: 'Monaco, MON',
      date: DateTime(2026, 7, 28, 19, 30),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '19:35',
          discipline: 'Triple Jump',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:45',
          discipline: 'Javelin Throw',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:04',
          discipline: '400m Hurdles',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:15',
          discipline: '1500m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:30',
          discipline: '800m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '20:45',
          discipline: '100m',
          gender: 'women',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'london_2026',
      name: 'London Athletics Meet',
      venue: 'London, GBR',
      date: DateTime(2026, 8, 3, 13, 0),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '13:05',
          discipline: 'Shot Put',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '13:15',
          discipline: 'Long Jump',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '14:04',
          discipline: '400m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '14:15',
          discipline: '800m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '14:30',
          discipline: '200m',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '14:45',
          discipline: '100m',
          gender: 'women',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'eugene_2026',
      name: 'Prefontaine Classic',
      venue: 'Eugene, USA',
      date: DateTime(2026, 8, 15, 12, 30),
      tier: 'diamond',
      schedule: const [
        MeetScheduleEvent(
          time: '12:35',
          discipline: 'Discus Throw',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '12:45',
          discipline: 'Triple Jump',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '13:04',
          discipline: '100m Hurdles',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '13:15',
          discipline: 'Mile (1609m)',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '13:30',
          discipline: '100m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '13:45',
          discipline: '200m',
          gender: 'men',
          round: 'final',
        ),
      ],
    ),
    UpcomingMeet(
      id: 'world_champs_2026',
      name: 'World Athletics Championships',
      venue: 'Tokyo, JPN',
      date: DateTime(2026, 9, 20, 9, 0),
      tier: 'championship',
      schedule: const [
        MeetScheduleEvent(
          time: '09:00',
          discipline: '100m',
          gender: 'men',
          round: 'heats',
        ),
        MeetScheduleEvent(
          time: '09:40',
          discipline: 'High Jump',
          gender: 'women',
          round: 'heats',
        ),
        MeetScheduleEvent(
          time: '18:30',
          discipline: 'Pole Vault',
          gender: 'men',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:00',
          discipline: '10000m',
          gender: 'women',
          round: 'final',
        ),
        MeetScheduleEvent(
          time: '19:50',
          discipline: '100m',
          gender: 'men',
          round: 'semi-final',
        ),
        MeetScheduleEvent(
          time: '20:30',
          discipline: '100m',
          gender: 'men',
          round: 'final',
        ),
      ],
    ),
  ];

  /// Fetches the upcoming meets from the database, supporting text queries and tier filters.
  /// Also simulates a short network latency to feel like a real API call.
  Future<List<UpcomingMeet>> getUpcomingMeets({
    String? query,
    String? tier,
    String? discipline,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));

    Iterable<UpcomingMeet> results = _meetsDatabase;

    if (query != null && query.isNotEmpty) {
      final cleanQuery = query.toLowerCase();
      results = results.where(
        (m) =>
            m.name.toLowerCase().contains(cleanQuery) ||
            m.venue.toLowerCase().contains(cleanQuery),
      );
    }

    if (tier != null && tier.isNotEmpty && tier != 'all') {
      results = results.where((m) => m.tier == tier);
    }

    if (discipline != null && discipline.isNotEmpty && discipline != 'all') {
      final cleanDiscipline = discipline.toLowerCase();
      results = results.where(
        (m) => m.schedule.any(
          (event) => event.discipline.toLowerCase().contains(cleanDiscipline),
        ),
      );
    }

    // Sort by date ascending
    final list = results.toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  /// Checks if a meet has an active reminder set
  Future<bool> isMeetReminded(String meetId) async {
    final prefs = await SharedPreferences.getInstance();
    final reminded = prefs.getStringList(_kRemindedMeetsKey) ?? <String>[];
    return reminded.contains(meetId);
  }

  /// Toggles a meet reminder and schedules or cancels it via PushNotificationHandler
  Future<bool> toggleMeetReminder(UpcomingMeet meet) async {
    final prefs = await SharedPreferences.getInstance();
    final reminded = prefs.getStringList(_kRemindedMeetsKey) ?? <String>[];
    final hasReminder = reminded.contains(meet.id);

    if (hasReminder) {
      reminded.remove(meet.id);
      await PushNotificationHandler.instance.cancelMeetReminder(meet.id);
    } else {
      reminded.add(meet.id);
      await PushNotificationHandler.instance.scheduleMeetReminder(
        meet.id,
        meet.name,
        meet.date,
      );
    }

    await prefs.setStringList(_kRemindedMeetsKey, reminded);
    return !hasReminder;
  }
}
