import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Predefined category for user's safe privacy zone.
enum PrivacyZoneType {
  home('Domov', Icons.home_rounded),
  work('Práce', Icons.work_rounded),
  school('Škola', Icons.school_rounded),
  custom('Vlastní', Icons.shield_rounded);

  final String label;
  final IconData icon;
  const PrivacyZoneType(this.label, this.icon);

  static PrivacyZoneType fromString(String? value) {
    if (value == null) return PrivacyZoneType.home;
    return PrivacyZoneType.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => PrivacyZoneType.home,
    );
  }
}

/// Represents a geographic safety geofence (e.g. Home, Work, School).
///
/// Within this perimeter, live GPS coordinates are masked or suppressed,
/// and polylines are clipped on export to protect user's exact address.
class PrivacyZone {
  final String id;
  final String name;
  final PrivacyZoneType type;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final bool isEnabled;
  final DateTime createdAt;

  const PrivacyZone({
    required this.id,
    required this.name,
    this.type = PrivacyZoneType.home,
    required this.latitude,
    required this.longitude,
    this.radiusMeters = 100.0,
    this.isEnabled = true,
    required this.createdAt,
  });

  /// Factory for a default Home zone at 100m
  factory PrivacyZone.createDefault({
    required String id,
    required double latitude,
    required double longitude,
    String name = 'Domov',
    PrivacyZoneType type = PrivacyZoneType.home,
    double radiusMeters = 100.0,
  }) {
    return PrivacyZone(
      id: id,
      name: name,
      type: type,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters.clamp(100.0, 500.0),
      isEnabled: true,
      createdAt: DateTime.now(),
    );
  }

  /// Calculates geodesic distance in meters from this zone's center to (lat, lng)
  /// using high-accuracy Haversine formula.
  double distanceTo(double lat, double lng) {
    const double earthRadiusMeters = 6371000.0;
    final double phi1 = latitude * (math.pi / 180.0);
    final double phi2 = lat * (math.pi / 180.0);
    final double deltaPhi = (lat - latitude) * (math.pi / 180.0);
    final double deltaLambda = (lng - longitude) * (math.pi / 180.0);

    final double sinDeltaPhi2 = math.sin(deltaPhi / 2.0);
    final double sinDeltaLambda2 = math.sin(deltaLambda / 2.0);

    final double a =
        sinDeltaPhi2 * sinDeltaPhi2 +
        math.cos(phi1) * math.cos(phi2) * sinDeltaLambda2 * sinDeltaLambda2;
    final double c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));

    return earthRadiusMeters * c;
  }

  /// Returns true if the coordinate falls inside this privacy geofence.
  bool containsPoint(double lat, double lng) {
    if (!isEnabled) return false;
    return distanceTo(lat, lng) <= radiusMeters;
  }

  PrivacyZone copyWith({
    String? id,
    String? name,
    PrivacyZoneType? type,
    double? latitude,
    double? longitude,
    double? radiusMeters,
    bool? isEnabled,
    DateTime? createdAt,
  }) {
    return PrivacyZone(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.name,
    'latitude': latitude,
    'longitude': longitude,
    'radiusMeters': radiusMeters,
    'isEnabled': isEnabled,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PrivacyZone.fromJson(Map<String, dynamic> json) {
    return PrivacyZone(
      id:
          json['id'] as String? ??
          'zone_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Bezpečná zóna',
      type: PrivacyZoneType.fromString(json['type'] as String?),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      radiusMeters: (json['radiusMeters'] as num?)?.toDouble() ?? 100.0,
      isEnabled: json['isEnabled'] as bool? ?? true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PrivacyZone &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          latitude == other.latitude &&
          longitude == other.longitude &&
          radiusMeters == other.radiusMeters &&
          isEnabled == other.isEnabled;

  @override
  int get hashCode =>
      Object.hash(id, name, latitude, longitude, radiusMeters, isEnabled);
}
