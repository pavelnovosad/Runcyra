DateTime calendarDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

bool isSameCalendarDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

DateTime monthStart(DateTime date) => DateTime(date.year, date.month, 1);

Map<DateTime, List<T>> groupByCalendarDay<T>(
  Iterable<T> items,
  DateTime Function(T item) selector,
) {
  final grouped = <DateTime, List<T>>{};
  for (final item in items) {
    final key = calendarDay(selector(item));
    grouped.putIfAbsent(key, () => []).add(item);
  }
  return grouped;
}
