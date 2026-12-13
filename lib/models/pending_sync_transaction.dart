class PendingSyncTransaction {
  final String id;
  final String workoutId;
  final double calories;
  final double distance;
  final DateTime timestamp;
  final bool isProcessed;
  final String hmacSignature;

  const PendingSyncTransaction({
    required this.id,
    required this.workoutId,
    required this.calories,
    required this.distance,
    required this.timestamp,
    this.isProcessed = false,
    required this.hmacSignature,
  });

  PendingSyncTransaction copyWith({
    String? id,
    String? workoutId,
    double? calories,
    double? distance,
    DateTime? timestamp,
    bool? isProcessed,
    String? hmacSignature,
  }) {
    return PendingSyncTransaction(
      id: id ?? this.id,
      workoutId: workoutId ?? this.workoutId,
      calories: calories ?? this.calories,
      distance: distance ?? this.distance,
      timestamp: timestamp ?? this.timestamp,
      isProcessed: isProcessed ?? this.isProcessed,
      hmacSignature: hmacSignature ?? this.hmacSignature,
    );
  }

  factory PendingSyncTransaction.fromJson(Map<String, dynamic> json) {
    return PendingSyncTransaction(
      id: json['id'] as String,
      workoutId: json['workoutId'] as String,
      calories: (json['calories'] as num).toDouble(),
      distance: (json['distance'] as num).toDouble(),
      timestamp: DateTime.parse(json['timestamp'] as String),
      isProcessed: json['isProcessed'] as bool? ?? false,
      hmacSignature: json['hmacSignature'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workoutId': workoutId,
      'calories': calories,
      'distance': distance,
      'timestamp': timestamp.toIso8601String(),
      'isProcessed': isProcessed,
      'hmacSignature': hmacSignature,
    };
  }
}
