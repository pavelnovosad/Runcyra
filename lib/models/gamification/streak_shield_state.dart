/// Represents the state of the Rest Day Streak Shield system (Regenerační štít streaku).
///
/// Designed to prevent overtraining and burnout while safeguarding the runner's
/// hard-earned streak.
class StreakShieldState {
  static const int maxCapacity = 3;
  static const int extraShieldXpCost = 100;
  static const String defaultRecoveryDescription =
      'Tělo dnes superkompenzuje únavu.';

  /// Number of available shields in inventory (0 to [maxCapacity]).
  final int shieldCount;

  /// The timestamp/date of Monday morning when the free weekly shield was granted.
  final DateTime? lastFreeShieldGrantedMonday;

  /// If a shield was triggered recently, the calendar date of the protected rest day.
  final DateTime? activeProtectionDate;

  /// The streak count on the protected day (e.g. 42).
  final int protectedStreakDay;

  /// Inspirational/physiological note shown when the shield is active.
  final String protectionReason;

  const StreakShieldState({
    required this.shieldCount,
    this.lastFreeShieldGrantedMonday,
    this.activeProtectionDate,
    this.protectedStreakDay = 0,
    this.protectionReason = defaultRecoveryDescription,
  });

  /// Factory for a brand-new user: starts with 1 free shield.
  factory StreakShieldState.initial() {
    return StreakShieldState(
      shieldCount: 1,
      lastFreeShieldGrantedMonday: _currentWeekMonday(DateTime.now()),
      activeProtectionDate: null,
      protectedStreakDay: 0,
      protectionReason: defaultRecoveryDescription,
    );
  }

  /// Whether today (or within the last 24h) is actively under rest-day protection.
  bool get isProtectedToday {
    if (activeProtectionDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final protected = DateTime(
      activeProtectionDate!.year,
      activeProtectionDate!.month,
      activeProtectionDate!.day,
    );
    return protected == today;
  }

  /// True if the user has reached the anti-abuse inventory cap of 3 shields.
  bool get isFull => shieldCount >= maxCapacity;

  /// True if user can purchase an extra reserve shield with XP.
  bool get canPurchaseExtra => shieldCount < maxCapacity;

  /// Number of slots available for reserve shields.
  int get remainingCapacity =>
      (maxCapacity - shieldCount).clamp(0, maxCapacity);

  /// Helper to calculate the Monday 00:00:00 of the week for a given date.
  static DateTime _currentWeekMonday(DateTime dt) {
    final clean = DateTime(dt.year, dt.month, dt.day);
    return clean.subtract(Duration(days: clean.weekday - 1));
  }

  /// Checks if the weekly free shield has already been granted for the current calendar week.
  bool isFreeShieldClaimedForCurrentWeek([DateTime? referenceTime]) {
    final now = referenceTime ?? DateTime.now();
    final thisMonday = _currentWeekMonday(now);
    if (lastFreeShieldGrantedMonday == null) return false;

    final grantedMonday = _currentWeekMonday(lastFreeShieldGrantedMonday!);
    return grantedMonday.year == thisMonday.year &&
        grantedMonday.month == thisMonday.month &&
        grantedMonday.day == thisMonday.day;
  }

  StreakShieldState copyWith({
    int? shieldCount,
    DateTime? lastFreeShieldGrantedMonday,
    DateTime? activeProtectionDate,
    int? protectedStreakDay,
    String? protectionReason,
    bool clearActiveProtection = false,
  }) {
    return StreakShieldState(
      shieldCount: (shieldCount ?? this.shieldCount).clamp(0, maxCapacity),
      lastFreeShieldGrantedMonday:
          lastFreeShieldGrantedMonday ?? this.lastFreeShieldGrantedMonday,
      activeProtectionDate: clearActiveProtection
          ? null
          : (activeProtectionDate ?? this.activeProtectionDate),
      protectedStreakDay: protectedStreakDay ?? this.protectedStreakDay,
      protectionReason: protectionReason ?? this.protectionReason,
    );
  }

  Map<String, dynamic> toJson() => {
    'shieldCount': shieldCount,
    'lastFreeShieldGrantedMonday': lastFreeShieldGrantedMonday
        ?.toIso8601String(),
    'activeProtectionDate': activeProtectionDate?.toIso8601String(),
    'protectedStreakDay': protectedStreakDay,
    'protectionReason': protectionReason,
  };

  factory StreakShieldState.fromJson(Map<String, dynamic> json) {
    return StreakShieldState(
      shieldCount: (json['shieldCount'] as int? ?? 1).clamp(0, maxCapacity),
      lastFreeShieldGrantedMonday: json['lastFreeShieldGrantedMonday'] != null
          ? DateTime.tryParse(json['lastFreeShieldGrantedMonday'] as String)
          : null,
      activeProtectionDate: json['activeProtectionDate'] != null
          ? DateTime.tryParse(json['activeProtectionDate'] as String)
          : null,
      protectedStreakDay: json['protectedStreakDay'] as int? ?? 0,
      protectionReason:
          json['protectionReason'] as String? ?? defaultRecoveryDescription,
    );
  }

  @override
  String toString() =>
      'StreakShieldState(shields: $shieldCount/$maxCapacity, protectedToday: $isProtectedToday, streak: $protectedStreakDay)';
}
