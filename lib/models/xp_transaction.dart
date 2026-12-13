enum XpTransactionType {
  workout,
  personalRecord,
  dailyStreak,
  weeklyStreak,
  other,
  gameUpgrade,
  freeXpAd,
}

class XpTransaction {
  final String id;
  final int amount;
  final String title;
  final DateTime timestamp;
  final XpTransactionType type;

  XpTransaction({
    required this.id,
    required this.amount,
    required this.title,
    required this.timestamp,
    required this.type,
  });

  factory XpTransaction.fromJson(Map<String, dynamic> json) {
    final rawType = json['type'] as int? ?? XpTransactionType.other.index;
    final safeType = rawType >= 0 && rawType < XpTransactionType.values.length
        ? rawType
        : XpTransactionType.other.index;

    return XpTransaction(
      id: json['id'] as String,
      amount: json['amount'] as int,
      title: json['title'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      type: XpTransactionType.values[safeType],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'amount': amount,
      'title': title,
      'timestamp': timestamp.toIso8601String(),
      'type': type.index,
    };
  }
}
