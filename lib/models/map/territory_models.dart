import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;

enum TerritoryOwnerType { player, rival }

enum TerritoryEventType { captured, fortified, stolen, expanded }

enum TerritoryLeague {
  running('running', 'Běh', 26.0),
  cycling('cycling', 'Kolo', 65.0);

  const TerritoryLeague(this.storageKey, this.label, this.maxValidSpeedKmh);

  final String storageKey;
  final String label;
  final double maxValidSpeedKmh;

  static TerritoryLeague fromActivityType(String activityType) {
    final lower = activityType.toLowerCase();
    if (lower.contains('cycl') || lower.contains('bik')) {
      return TerritoryLeague.cycling;
    }
    return TerritoryLeague.running;
  }

  static TerritoryLeague fromStorageKey(String? key) {
    if (key == 'cycling') return TerritoryLeague.cycling;
    return TerritoryLeague.running;
  }
}

class TerritoryAntiCheatResult {
  final bool isValid;
  final double observedSpeedKmh;
  final double limitSpeedKmh;
  final String? reason;

  const TerritoryAntiCheatResult({
    required this.isValid,
    required this.observedSpeedKmh,
    required this.limitSpeedKmh,
    this.reason,
  });
}

enum TerritoryColorPreset {
  electricBlue('#007AFF', 'Elektrická modrá', Color(0xFF007AFF)),
  trackOrange('#FF5E3A', 'Atletická oranžová', Color(0xFFFF5E3A)),
  emerald('#10B981', 'Smaragdová', Color(0xFF10B981)),
  violet('#8B5CF6', 'Fialová', Color(0xFF8B5CF6)),
  crimson('#EF4444', 'Karmínová', Color(0xFFEF4444));

  const TerritoryColorPreset(this.hex, this.label, this.color);

  final String hex;
  final String label;
  final Color color;

  static TerritoryColorPreset fromHex(String hex) {
    final normalized = hex.trim().toUpperCase();
    for (final preset in TerritoryColorPreset.values) {
      if (preset.hex.toUpperCase() == normalized) {
        return preset;
      }
    }
    return TerritoryColorPreset.electricBlue;
  }
}

Color parseTerritoryColor(
  String hex, {
  Color fallback = const Color(0xFF007AFF),
}) {
  var cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    cleaned = 'FF$cleaned';
  }
  final parsed = int.tryParse(cleaned, radix: 16);
  return parsed != null ? Color(parsed) : fallback;
}

String formatTerritoryArea(double areaM2) {
  if (areaM2 >= 10000) {
    final km2 = areaM2 / 1e6;
    return '${km2.toStringAsFixed(2).replaceAll('.', ',')} km²';
  }
  final rounded = areaM2.round().toString();
  final buf = StringBuffer();
  for (int i = 0; i < rounded.length; i++) {
    final fromRight = rounded.length - i;
    if (i > 0 && fromRight % 3 == 0) {
      buf.write(' ');
    }
    buf.write(rounded[i]);
  }
  return '${buf.toString()} m²';
}

class CapturedTerritory {
  final String id;
  final String name;
  final String ownerId;
  final String ownerName;
  final TerritoryOwnerType ownerType;
  final TerritoryLeague league;
  final List<ll.LatLng> polygon;
  final double areaM2;
  final DateTime capturedAt;
  final DateTime lastFortifiedAt;
  final int defenseLevel;
  final int mergedZoneCount;
  final double? capturePaceSecPerKm;
  final String colorHex;
  final String? sourceRouteId;
  final String? stolenFromName;

  const CapturedTerritory({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.ownerName,
    required this.ownerType,
    this.league = TerritoryLeague.running,
    required this.polygon,
    required this.areaM2,
    required this.capturedAt,
    required this.lastFortifiedAt,
    this.defenseLevel = 1,
    this.mergedZoneCount = 1,
    this.capturePaceSecPerKm,
    required this.colorHex,
    this.sourceRouteId,
    this.stolenFromName,
  });

  double get areaKm2 => areaM2 / 1e6;

  int get empireBonusPercent => ((mergedZoneCount - 1) * 10).clamp(0, 50);

  double freshnessAt(DateTime now) {
    final elapsedDays =
        now.difference(lastFortifiedAt).inMinutes / (60.0 * 24.0);
    if (elapsedDays <= 0) return 1.0;
    return (1.0 - (elapsedDays / 14.0)).clamp(0.0, 1.0);
  }

  double get freshness => freshnessAt(DateTime.now());

  int get dominancePower {
    final defenseScore = defenseLevel.clamp(1, 5) * 15.0;
    final freshnessScore = freshness * 25.0;
    double paceBonus = 0.0;
    if (capturePaceSecPerKm != null && capturePaceSecPerKm! > 0) {
      final fasterThan360 = (360.0 - capturePaceSecPerKm!).clamp(0.0, 150.0);
      paceBonus = (fasterThan360 / 150.0) * 15.0;
    }
    return (defenseScore + freshnessScore + paceBonus).round().clamp(10, 100);
  }

  String get tierLabel {
    switch (defenseLevel.clamp(1, 5)) {
      case 1:
        return 'Průzkumník';
      case 2:
        return 'Strážce';
      case 3:
        return 'Velitel';
      case 4:
        return 'Pán čtvrti';
      default:
        return 'Legenda';
    }
  }

  ll.LatLng get centroid {
    if (polygon.isEmpty) return const ll.LatLng(0, 0);
    double sumLat = 0;
    double sumLng = 0;
    for (final pt in polygon) {
      sumLat += pt.latitude;
      sumLng += pt.longitude;
    }
    return ll.LatLng(sumLat / polygon.length, sumLng / polygon.length);
  }

  String get formattedArea => formatTerritoryArea(areaM2);

  Color get color => parseTerritoryColor(colorHex);

  CapturedTerritory copyWith({
    String? id,
    String? name,
    String? ownerId,
    String? ownerName,
    TerritoryOwnerType? ownerType,
    TerritoryLeague? league,
    List<ll.LatLng>? polygon,
    double? areaM2,
    DateTime? capturedAt,
    DateTime? lastFortifiedAt,
    int? defenseLevel,
    int? mergedZoneCount,
    double? capturePaceSecPerKm,
    String? colorHex,
    String? sourceRouteId,
    String? stolenFromName,
  }) {
    return CapturedTerritory(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      ownerType: ownerType ?? this.ownerType,
      league: league ?? this.league,
      polygon: polygon ?? this.polygon,
      areaM2: areaM2 ?? this.areaM2,
      capturedAt: capturedAt ?? this.capturedAt,
      lastFortifiedAt: lastFortifiedAt ?? this.lastFortifiedAt,
      defenseLevel: defenseLevel ?? this.defenseLevel,
      mergedZoneCount: mergedZoneCount ?? this.mergedZoneCount,
      capturePaceSecPerKm: capturePaceSecPerKm ?? this.capturePaceSecPerKm,
      colorHex: colorHex ?? this.colorHex,
      sourceRouteId: sourceRouteId ?? this.sourceRouteId,
      stolenFromName: stolenFromName ?? this.stolenFromName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerType': ownerType.name,
      'league': league.storageKey,
      'polygon': polygon
          .map((p) => {'lat': p.latitude, 'lng': p.longitude})
          .toList(growable: false),
      'areaM2': areaM2,
      'capturedAt': capturedAt.toIso8601String(),
      'lastFortifiedAt': lastFortifiedAt.toIso8601String(),
      'defenseLevel': defenseLevel,
      'mergedZoneCount': mergedZoneCount,
      'capturePaceSecPerKm': capturePaceSecPerKm,
      'colorHex': colorHex,
      'sourceRouteId': sourceRouteId,
      'stolenFromName': stolenFromName,
    };
  }

  factory CapturedTerritory.fromJson(Map<String, dynamic> json) {
    final rawPoly = json['polygon'] as List? ?? const [];
    final poly = rawPoly
        .whereType<Map>()
        .map(
          (p) => ll.LatLng(
            (p['lat'] as num?)?.toDouble() ?? 0.0,
            (p['lng'] as num?)?.toDouble() ?? 0.0,
          ),
        )
        .toList(growable: false);

    final ownerTypeName = json['ownerType'] as String? ?? 'player';
    final ownerType = TerritoryOwnerType.values.firstWhere(
      (e) => e.name == ownerTypeName,
      orElse: () => TerritoryOwnerType.player,
    );

    return CapturedTerritory(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Sektor',
      ownerId: json['ownerId'] as String? ?? 'player',
      ownerName: json['ownerName'] as String? ?? 'Ty',
      ownerType: ownerType,
      league: TerritoryLeague.fromStorageKey(json['league'] as String?),
      polygon: poly,
      areaM2: (json['areaM2'] as num?)?.toDouble() ?? 0.0,
      capturedAt:
          DateTime.tryParse(json['capturedAt'] as String? ?? '') ??
          DateTime.now(),
      lastFortifiedAt:
          DateTime.tryParse(json['lastFortifiedAt'] as String? ?? '') ??
          DateTime.now(),
      defenseLevel: (json['defenseLevel'] as num?)?.toInt() ?? 1,
      mergedZoneCount: (json['mergedZoneCount'] as num?)?.toInt() ?? 1,
      capturePaceSecPerKm: (json['capturePaceSecPerKm'] as num?)?.toDouble(),
      colorHex:
          json['colorHex'] as String? ?? TerritoryColorPreset.electricBlue.hex,
      sourceRouteId: json['sourceRouteId'] as String?,
      stolenFromName: json['stolenFromName'] as String?,
    );
  }
}

class TerritoryBattleEvent {
  final String id;
  final DateTime timestamp;
  final TerritoryEventType type;
  final String territoryId;
  final String territoryName;
  final double areaDeltaM2;
  final String? rivalName;
  final String message;

  const TerritoryBattleEvent({
    required this.id,
    required this.timestamp,
    required this.type,
    required this.territoryId,
    required this.territoryName,
    required this.areaDeltaM2,
    this.rivalName,
    required this.message,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'timestamp': timestamp.toIso8601String(),
      'type': type.name,
      'territoryId': territoryId,
      'territoryName': territoryName,
      'areaDeltaM2': areaDeltaM2,
      'rivalName': rivalName,
      'message': message,
    };
  }

  factory TerritoryBattleEvent.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'captured';
    final type = TerritoryEventType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => TerritoryEventType.captured,
    );

    return TerritoryBattleEvent(
      id: json['id'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      type: type,
      territoryId: json['territoryId'] as String? ?? '',
      territoryName: json['territoryName'] as String? ?? '',
      areaDeltaM2: (json['areaDeltaM2'] as num?)?.toDouble() ?? 0.0,
      rivalName: json['rivalName'] as String?,
      message: json['message'] as String? ?? '',
    );
  }
}

class TerritoryLeaderboardEntry {
  final String ownerId;
  final String ownerName;
  final bool isPlayer;
  final String colorHex;
  final double totalAreaM2;
  final int territoryCount;
  final int strongestTier;
  final int rank;

  const TerritoryLeaderboardEntry({
    required this.ownerId,
    required this.ownerName,
    required this.isPlayer,
    required this.colorHex,
    required this.totalAreaM2,
    required this.territoryCount,
    required this.strongestTier,
    required this.rank,
  });

  Color get color => parseTerritoryColor(colorHex);
  String get formattedArea => formatTerritoryArea(totalAreaM2);
}

class LiveLoopPreview {
  final bool isClosable;
  final double distanceToStartMeters;
  final bool isClosed;
  final double estimatedAreaM2;
  final List<ll.LatLng> previewPolygon;
  final List<String> overlappingRivalNames;
  final double estimatedStealM2;

  const LiveLoopPreview({
    required this.isClosable,
    required this.distanceToStartMeters,
    required this.isClosed,
    required this.estimatedAreaM2,
    required this.previewPolygon,
    this.overlappingRivalNames = const [],
    this.estimatedStealM2 = 0.0,
  });

  static const LiveLoopPreview empty = LiveLoopPreview(
    isClosable: false,
    distanceToStartMeters: 0.0,
    isClosed: false,
    estimatedAreaM2: 0.0,
    previewPolygon: [],
  );
}

class TerritoryCaptureResult {
  final CapturedTerritory? capturedTerritory;
  final CapturedTerritory? fortifiedTerritory;
  final double stolenAreaM2;
  final List<String> affectedRivals;
  final List<TerritoryBattleEvent> events;
  final String summaryText;
  final bool rejectedByAntiCheat;
  final String? antiCheatReason;
  final bool wasMergedIntoEmpire;
  final int splitRivalIslandsCount;

  const TerritoryCaptureResult({
    this.capturedTerritory,
    this.fortifiedTerritory,
    this.stolenAreaM2 = 0.0,
    this.affectedRivals = const [],
    this.events = const [],
    this.summaryText = '',
    this.rejectedByAntiCheat = false,
    this.antiCheatReason,
    this.wasMergedIntoEmpire = false,
    this.splitRivalIslandsCount = 0,
  });

  bool get hasChanges =>
      !rejectedByAntiCheat &&
      (capturedTerritory != null ||
          fortifiedTerritory != null ||
          stolenAreaM2 > 0);
}

class TerritorySnapshot {
  final List<CapturedTerritory> playerTerritories;
  final List<CapturedTerritory> rivalTerritories;
  final List<TerritoryBattleEvent> events;
  final List<TerritoryLeaderboardEntry> leaderboard;
  final TerritoryColorPreset playerColorPreset;
  final double totalPlayerAreaM2;
  final double totalStolenAreaM2;
  final int playerRank;
  final TerritoryLeague activeLeague;
  final int empireBonusPercent;

  const TerritorySnapshot({
    required this.playerTerritories,
    required this.rivalTerritories,
    required this.events,
    required this.leaderboard,
    required this.playerColorPreset,
    required this.totalPlayerAreaM2,
    required this.totalStolenAreaM2,
    required this.playerRank,
    this.activeLeague = TerritoryLeague.running,
    this.empireBonusPercent = 0,
  });

  List<CapturedTerritory> get allTerritories => [
    ...rivalTerritories,
    ...playerTerritories,
  ];
}
