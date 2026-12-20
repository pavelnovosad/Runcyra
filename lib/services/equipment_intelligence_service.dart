import 'dart:collection';
import 'dart:math' as math;
import '../models/equipment_intelligence_models.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';

class EquipmentIntelligenceService {
  const EquipmentIntelligenceService();

  static const int _maxCacheEntries = 16;
  static final LinkedHashMap<String, EquipmentIntelligenceSnapshot> _cache =
      LinkedHashMap<String, EquipmentIntelligenceSnapshot>();

  static void clearCache() {
    _cache.clear();
  }

  static String _buildCacheKey({
    required List<EquipmentItem> equipment,
    required List<TrainingSession> sessions,
    required UserProfile? profile,
    required DateTime referenceTime,
  }) {
    final dayKey =
        '${referenceTime.year}-${referenceTime.month}-${referenceTime.day}';
    int eqHash = 17;
    for (final item in equipment) {
      eqHash =
          0x1fffffff &
          (eqHash * 31 +
              Object.hash(
                item.id,
                item.totalDistance,
                item.initialDistance,
                item.maxDistanceKm,
                item.isRetired,
                item.isDefault,
                item.defaultFor,
                item.isCarbonPlated,
              ));
    }
    int sessHash = 17;
    int latestMs = 0;
    for (final s in sessions) {
      final ms = s.dateTime.millisecondsSinceEpoch;
      if (ms > latestMs) latestMs = ms;
      sessHash =
          0x1fffffff &
          (sessHash * 31 + Object.hash(s.id, s.equipmentId, s.distance, ms));
    }
    final profileKey = profile == null
        ? 'null'
        : '${profile.gender.name}:${profile.context.injuryKnee}:${profile.context.injuryAchilles}:${profile.context.asphaltTolerance}';
    return '$dayKey|${equipment.length}:$eqHash|${sessions.length}:$latestMs:$sessHash|$profileKey';
  }

  EquipmentIntelligenceSnapshot build({
    required List<EquipmentItem> equipment,
    required List<TrainingSession> sessions,
    UserProfile? profile,
    DateTime? now,
  }) {
    final referenceTime = now ?? DateTime.now();
    final cacheKey = _buildCacheKey(
      equipment: equipment,
      sessions: sessions,
      profile: profile,
      referenceTime: referenceTime,
    );
    final cached = _cache.remove(cacheKey);
    if (cached != null) {
      _cache[cacheKey] = cached;
      return cached;
    }

    final usageByEquipmentId = <String, EquipmentUsageSummary>{};

    final weightClass = _estimateWeightClass(profile);
    final weightMultiplier = _getWeightMultiplier(weightClass);

    // Pre-group sessions by equipmentId in a single O(N) pass instead of O(M*N).
    final sessionsByEquipmentId = <String, List<TrainingSession>>{};
    for (final session in sessions) {
      final eqId = session.equipmentId;
      if (eqId == null || eqId.isEmpty) continue;
      (sessionsByEquipmentId[eqId] ??= <TrainingSession>[]).add(session);
    }

    for (final item in equipment) {
      final bucket = sessionsByEquipmentId[item.id];
      final linkedSessions = bucket == null
          ? const <TrainingSession>[]
          : (bucket
                .where(
                  (session) => _isSessionWithinEquipmentWindow(session, item),
                )
                .toList()
              ..sort((a, b) => b.dateTime.compareTo(a.dateTime)));

      double linkedDistanceKm = 0;
      double effectiveDistanceKm = 0;
      int wetRunCount = 0;
      final isCarbonPlated =
          item.isCarbonPlated ?? _checkIfCarbonPlated(item.name);

      for (final session in linkedSessions) {
        final distance = session.distance;
        linkedDistanceKm += distance;

        // 1. Terrain Abrasiveness Factor
        double terrainMultiplier = 1.0;
        if (session.activityType == ActivityType.trailRunning ||
            session.activityType == ActivityType.hiking) {
          terrainMultiplier = 1.15;
        }

        // 2. Wetness/Moisture Factor (foam damp cell fatigue)
        double wetMultiplier = 1.0;
        if (_checkIfWetSession(session)) {
          wetRunCount++;
          wetMultiplier = 1.25;
        }

        // Effective load combines distance, terrain, wetness, and runner weight
        final sessionEffectiveDistance =
            distance * terrainMultiplier * wetMultiplier * weightMultiplier;
        effectiveDistanceKm += sessionEffectiveDistance;
      }

      // Pre-existing unlinked distance (if user set initialDistance or totalDistance):
      final baseUnlinkedKm = math.max(
        item.initialDistance > 0
            ? item.initialDistance
            : (item.totalDistance - linkedDistanceKm),
        0.0,
      );
      if (baseUnlinkedKm > 0) {
        effectiveDistanceKm += baseUnlinkedKm * weightMultiplier;
      }

      final displayDistanceKm = linkedDistanceKm > 0
          ? math.max(
              linkedDistanceKm + item.initialDistance,
              item.totalDistance,
            )
          : math.max(item.initialDistance, item.totalDistance);

      // Calculate overall decay modifier for reference
      final decayRateModifier = displayDistanceKm > 0
          ? effectiveDistanceKm / displayDistanceKm
          : weightMultiplier;

      final threshold =
          item.maxDistanceKm ??
          _recommendedDistanceKm(item.category, isCarbonPlated: isCarbonPlated);

      // Cushioning Integrity degrades towards 0.0
      final cushioningIntegrity = (1.0 - (effectiveDistanceKm / threshold))
          .clamp(0.0, 1.0);

      // Carbon Plate stiffness snap (only for carbon plated shoes)
      double? carbonPlateIntegrity;
      if (isCarbonPlated && item.category == EquipmentCategory.runningShoes) {
        final plateLimit = math.min(threshold, 350.0);
        carbonPlateIntegrity = (1.0 - (effectiveDistanceKm / plateLimit)).clamp(
          0.0,
          1.0,
        );
      }

      final wearPercentage = (effectiveDistanceKm / threshold * 100.0).clamp(
        0.0,
        150.0,
      );

      final activityBuckets = <ActivityType, double>{};
      for (final session in linkedSessions) {
        activityBuckets.update(
          session.activityType,
          (value) => value + session.distance,
          ifAbsent: () => session.distance,
        );
      }

      final activityBreakdown =
          activityBuckets.entries
              .map(
                (entry) => EquipmentActivityBreakdownEntry(
                  activityType: entry.key,
                  label: entry.key.displayName,
                  distanceKm: entry.value,
                ),
              )
              .toList()
            ..sort((a, b) => b.distanceKm.compareTo(a.distanceKm));

      usageByEquipmentId[item.id] = EquipmentUsageSummary(
        equipmentId: item.id,
        linkedDistanceKm: linkedDistanceKm,
        displayDistanceKm: displayDistanceKm,
        activityCount: linkedSessions.length,
        lastUsedAt: linkedSessions.isNotEmpty
            ? linkedSessions.first.dateTime
            : null,
        activityBreakdown: activityBreakdown,
        cushioningIntegrity: cushioningIntegrity,
        effectiveDistanceKm: effectiveDistanceKm,
        wetRunCount: wetRunCount,
        isCarbonPlated: isCarbonPlated,
        carbonPlateIntegrity: carbonPlateIntegrity,
        decayRateModifier: decayRateModifier,
        wearPercentage: wearPercentage,
        weightClass: weightClass,
      );
    }

    final activeEquipment = equipment.where((item) => !item.isRetired).toList();
    final retiredCount = equipment.length - activeEquipment.length;
    final defaultsCount = equipment.where((item) => item.isDefault).length;
    final totalTrackedDistanceKm = usageByEquipmentId.values.fold<double>(
      0,
      (sum, usage) => sum + usage.linkedDistanceKm,
    );
    final totalLinkedActivities = usageByEquipmentId.values.fold<int>(
      0,
      (sum, usage) => sum + usage.activityCount,
    );
    final gearInRotation = activeEquipment
        .where((item) => (usageByEquipmentId[item.id]?.activityCount ?? 0) > 0)
        .length;

    final trackedActive = List<EquipmentItem>.from(activeEquipment)
      ..sort((a, b) {
        final aDistance = usageByEquipmentId[a.id]?.linkedDistanceKm ?? 0;
        final bDistance = usageByEquipmentId[b.id]?.linkedDistanceKm ?? 0;
        return bDistance.compareTo(aDistance);
      });
    trackedActive.removeWhere(
      (item) => (usageByEquipmentId[item.id]?.activityCount ?? 0) == 0,
    );

    final highestMileage = trackedActive.isNotEmpty
        ? trackedActive.first
        : null;
    final rotationCandidate = trackedActive.length > 1
        ? trackedActive[1]
        : null;
    final unlinkedEquipmentIds = activeEquipment
        .where((item) => (usageByEquipmentId[item.id]?.activityCount ?? 0) == 0)
        .map((item) => item.id)
        .toList(growable: false);

    final staleEquipmentIds = activeEquipment
        .where((item) {
          final usage = usageByEquipmentId[item.id];
          final lastUsedAt = usage?.lastUsedAt;
          if (lastUsedAt == null) {
            return false;
          }
          final isCarbon = usage?.isCarbonPlated ?? false;
          return referenceTime.difference(lastUsedAt).inDays >=
              _staleThresholdDays(item.category, isCarbonPlated: isCarbon);
        })
        .map((item) => item.id)
        .toList(growable: false);

    final overloadedEquipmentIds = activeEquipment
        .where((item) {
          final usage = usageByEquipmentId[item.id];
          if (usage == null) {
            return false;
          }
          final isCarbon = usage.isCarbonPlated;
          final maxDist =
              item.maxDistanceKm ??
              _recommendedDistanceKm(item.category, isCarbonPlated: isCarbon);
          return usage.displayDistanceKm >= maxDist * 0.85;
        })
        .map((item) => item.id)
        .toList(growable: false);

    final hasRunningGear = activeEquipment.any(
      (item) =>
          item.category == EquipmentCategory.runningShoes ||
          item.category == EquipmentCategory.spikes,
    );
    final hasCyclingGear = activeEquipment.any(
      (item) => item.category == EquipmentCategory.bike,
    );
    final missingRunningDefault =
        hasRunningGear &&
        !activeEquipment.any(
          (item) => item.defaultFor == EquipmentDefaultFor.running,
        );
    final missingCyclingDefault =
        hasCyclingGear &&
        !activeEquipment.any(
          (item) => item.defaultFor == EquipmentDefaultFor.cycling,
        );

    final signals = _buildSignals(
      activeEquipment: activeEquipment,
      usageByEquipmentId: usageByEquipmentId,
      highestMileage: highestMileage,
      rotationCandidate: rotationCandidate,
      unlinkedEquipmentIds: unlinkedEquipmentIds,
      staleEquipmentIds: staleEquipmentIds,
      missingRunningDefault: missingRunningDefault,
      missingCyclingDefault: missingCyclingDefault,
      now: referenceTime,
      profile: profile,
    );

    final snapshot = EquipmentIntelligenceSnapshot(
      usageByEquipmentId: usageByEquipmentId,
      totalTrackedDistanceKm: totalTrackedDistanceKm,
      totalLinkedActivities: totalLinkedActivities,
      activeCount: activeEquipment.length,
      retiredCount: retiredCount,
      defaultsCount: defaultsCount,
      gearInRotation: gearInRotation,
      highestMileageEquipmentId: highestMileage?.id,
      rotationCandidateEquipmentId: rotationCandidate?.id,
      unlinkedEquipmentIds: unlinkedEquipmentIds,
      staleEquipmentIds: staleEquipmentIds,
      overloadedEquipmentIds: overloadedEquipmentIds,
      missingRunningDefault: missingRunningDefault,
      missingCyclingDefault: missingCyclingDefault,
      signals: signals,
    );
    _cache[cacheKey] = snapshot;
    while (_cache.length > _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    return snapshot;
  }

  List<EquipmentIntelligenceSignal> _buildSignals({
    required List<EquipmentItem> activeEquipment,
    required Map<String, EquipmentUsageSummary> usageByEquipmentId,
    required EquipmentItem? highestMileage,
    required EquipmentItem? rotationCandidate,
    required List<String> unlinkedEquipmentIds,
    required List<String> staleEquipmentIds,
    required bool missingRunningDefault,
    required bool missingCyclingDefault,
    required DateTime now,
    UserProfile? profile,
  }) {
    if (activeEquipment.isEmpty) {
      return const <EquipmentIntelligenceSignal>[];
    }

    final signals = <EquipmentIntelligenceSignal>[];

    // 1. Wetness warning (if default/highest mileage shoe was used wet within 24 hours)
    if (highestMileage != null) {
      final usage = usageByEquipmentId[highestMileage.id];
      if (usage != null && usage.lastUsedAt != null) {
        final hoursSinceLastUse = now.difference(usage.lastUsedAt!).inHours;
        final wasWet = usage.wetRunCount > 0 && hoursSinceLastUse < 24;
        if (wasWet) {
          signals.add(
            EquipmentIntelligenceSignal(
              title: '⚠️ Tlumení regeneruje po dešti',
              detail:
                  'Bota ${highestMileage.name} byla nedávno vystavena vlhku/blátu. Pěnová struktura (EVA/PEBAX) potřebuje 24-48 hodin na úplné vyschnutí a obnovení elasticity. Dnes raději zvolte náhradní model.',
              tone: EquipmentIntelligenceSignalTone.warning,
              equipmentId: highestMileage.id,
            ),
          );
        }
      }
    }

    // 2. Active Injury Cushioning Alert
    if (profile != null) {
      final context = profile.context;
      String? injuryLocation;
      if (context.injuryKnee == 'active') {
        injuryLocation = 'kolenem';
      } else if (context.injuryAchilles == 'active') {
        injuryLocation = 'achilovkou';
      } else if (context.injuryAnkle == 'active') {
        injuryLocation = 'kotníkem';
      } else if (context.injuryHip == 'active') {
        injuryLocation = 'kyčlí';
      }

      if (injuryLocation != null) {
        for (final gear in activeEquipment) {
          final usage = usageByEquipmentId[gear.id];
          if (usage != null &&
              gear.category == EquipmentCategory.runningShoes &&
              usage.cushioningIntegrity < 0.40 &&
              usage.activityCount > 0) {
            signals.add(
              EquipmentIntelligenceSignal(
                title: '🚨 Riziko zranění: Tlumení je ploché',
                detail:
                    'Máte aktivní potíže s $injuryLocation. Tlumicí schopnost boty ${gear.name} klesla na ${(usage.cushioningIntegrity * 100).toStringAsFixed(0)}%. Pro ochranu kloubů zvolte novější obuv.',
                tone: EquipmentIntelligenceSignalTone.warning,
                equipmentId: gear.id,
              ),
            );
            break; // Show at most one critical injury alert
          }
        }
      }
    }

    // 3. Carbon Plated Shoe easy run warning
    for (final gear in activeEquipment) {
      final usage = usageByEquipmentId[gear.id];
      if (usage != null &&
          usage.isCarbonPlated &&
          gear.category == EquipmentCategory.runningShoes) {
        if (usage.activityCount > 0) {
          signals.add(
            EquipmentIntelligenceSignal(
              title: '⚡ Šetřete karbonové rakety',
              detail:
                  'Model ${gear.name} disponuje tuhým karbonovým plátem (plát zbývá ${(usage.carbonPlateIntegrity ?? 0.0 * 100).toStringAsFixed(0)}%). Používání karbonových bot na lehké klusy přetěžuje achilovky. Ušetřete je na závody!',
              tone: EquipmentIntelligenceSignalTone.opportunity,
              equipmentId: gear.id,
            ),
          );
          break; // Show at most one carbon warning
        }
      }
    }

    // 4. Primary high workload / cushioning decay signal (overrides generic one)
    if (highestMileage != null) {
      final usage = usageByEquipmentId[highestMileage.id]!;
      final inWarning = usage.cushioningIntegrity <= 0.20;
      final inApproaching =
          usage.cushioningIntegrity <= 0.40 && usage.cushioningIntegrity > 0.20;

      if (inWarning) {
        signals.add(
          EquipmentIntelligenceSignal(
            title: '❌ Kritické opotřebení tlumení: ${highestMileage.name}',
            detail:
                'Integrita tlumení klesla na ${(usage.cushioningIntegrity * 100).toStringAsFixed(0)}% (efektivně naběháno: ${usage.effectiveDistanceKm.toStringAsFixed(1)} km). Mezipodešev již netlumí nárazy a je čas boty vyměnit.',
            tone: EquipmentIntelligenceSignalTone.warning,
            equipmentId: highestMileage.id,
          ),
        );
      } else if (inApproaching) {
        final hasExceeded500 = usage.displayDistanceKm >= 500.0;
        signals.add(
          EquipmentIntelligenceSignal(
            title: hasExceeded500
                ? '⚠️ Bota překročila 500 km: ${highestMileage.name}'
                : '⚠️ Tlumení se blíží k limitu: ${highestMileage.name}',
            detail: hasExceeded500
                ? 'Bota ${highestMileage.name} má najeto ${usage.displayDistanceKm.toStringAsFixed(0)} km. Mezipodešev ztrácí tlumicí vlastnosti. Doporučujeme postupně zařadit nový pár do rotace pro snížení zátěže na klouby.'
                : 'Tlumicí schopnost boty je na ${(usage.cushioningIntegrity * 100).toStringAsFixed(0)}%. U běžců s vyšším zatížením nebo na tvrdém povrchu doporučujeme začít střídat s jiným párem.',
            tone: EquipmentIntelligenceSignalTone.warning,
            equipmentId: highestMileage.id,
          ),
        );
      } else {
        signals.add(
          EquipmentIntelligenceSignal(
            title: '👟 Dominantní model lockeru: ${highestMileage.name}',
            detail:
                'Tato bota nese většinu zátěže s integritou tlumení na ${(usage.cushioningIntegrity * 100).toStringAsFixed(0)}%. Podíl na celkovém naběhaném objemu je zdravý, ale střídání obuvi prospěje vaší biomechanice.',
            tone: EquipmentIntelligenceSignalTone.stable,
            equipmentId: highestMileage.id,
          ),
        );
      }
    }

    // 4B. Specific warning for other shoes/spikes exceeding 500km
    for (final gear in activeEquipment) {
      if (gear.id == highestMileage?.id) continue;
      if (gear.category == EquipmentCategory.runningShoes ||
          gear.category == EquipmentCategory.spikes) {
        final usage = usageByEquipmentId[gear.id];
        if (usage != null && usage.displayDistanceKm >= 500.0) {
          signals.add(
            EquipmentIntelligenceSignal(
              title: '⚠️ Bota překročila 500 km: ${gear.name}',
              detail:
                  'Bota ${gear.name} má najeto ${usage.displayDistanceKm.toStringAsFixed(0)} km. Mezipodešev ztrácí tlumicí vlastnosti. Doporučujeme postupně zařadit nový pár do rotace pro snížení zátěže na klouby.',
              tone: EquipmentIntelligenceSignalTone.warning,
              equipmentId: gear.id,
            ),
          );
        }
      }
    }

    // 5. Rotation Candidate Signal
    if (rotationCandidate != null) {
      final usage = usageByEquipmentId[rotationCandidate.id]!;
      signals.add(
        EquipmentIntelligenceSignal(
          title: '🔄 Skvělý kandidát pro rotaci: ${rotationCandidate.name}',
          detail:
              'Tento pár má skvělé tlumení (${(usage.cushioningIntegrity * 100).toStringAsFixed(0)}%). Pravidelným střídáním s dominantním modelem prokazatelně snížíte riziko běžeckých zranění až o 39 %.',
          tone: EquipmentIntelligenceSignalTone.opportunity,
          equipmentId: rotationCandidate.id,
        ),
      );
    } else {
      signals.add(
        const EquipmentIntelligenceSignal(
          title: '🔄 Rotace obuvi: Přidejte druhý pár',
          detail:
              'V lockeru máte pouze jeden aktivně používaný model. Střídání obuvi sníží jednostranné přetěžování kloubů a prodlouží celkovou životnost obou bot.',
          tone: EquipmentIntelligenceSignalTone.opportunity,
        ),
      );
    }

    // 5B. Gear Rotation Recommendation
    final carbonShoes = activeEquipment.where((e) {
      final usage = usageByEquipmentId[e.id];
      return usage != null &&
          usage.isCarbonPlated &&
          e.category == EquipmentCategory.runningShoes;
    }).toList();
    final normalShoes = activeEquipment.where((e) {
      final usage = usageByEquipmentId[e.id];
      return usage != null &&
          !usage.isCarbonPlated &&
          e.category == EquipmentCategory.runningShoes;
    }).toList();

    if (carbonShoes.isNotEmpty && normalShoes.isNotEmpty) {
      final carbon = carbonShoes.first;
      final normal = normalShoes.first;
      signals.add(
        EquipmentIntelligenceSignal(
          title: '🔄 Gear Rotation Recommendation',
          detail:
              'We recommend rotating your shoes: Use the fast ${carbon.name} (carbon-plated) for tempo workouts and races. For recovery and long runs, choose the cushioned ${normal.name}.',
          tone: EquipmentIntelligenceSignalTone.opportunity,
        ),
      );
    }

    // 6. Stale equipment signals
    if (staleEquipmentIds.isNotEmpty) {
      final item = activeEquipment.firstWhere(
        (gear) => gear.id == staleEquipmentIds.first,
      );
      final lastUsedAt = usageByEquipmentId[item.id]?.lastUsedAt;
      final days = lastUsedAt == null ? 0 : now.difference(lastUsedAt).inDays;
      signals.add(
        EquipmentIntelligenceSignal(
          title: '💤 Bota ${item.name} zahálí',
          detail:
              'Tento model nebyl použit již $days dní. Pokud jej stále používáte, přiřaďte jej k tréninku, ať jsou statistiky opotřebení přesné.',
          tone: EquipmentIntelligenceSignalTone.warning,
          equipmentId: item.id,
        ),
      );
    } else if (unlinkedEquipmentIds.isNotEmpty) {
      final item = activeEquipment.firstWhere(
        (gear) => gear.id == unlinkedEquipmentIds.first,
      );
      signals.add(
        EquipmentIntelligenceSignal(
          title: '🆕 Nová výbava čeká na zářez',
          detail:
              'Bota ${item.name} nemá zaznamenaný žádný trénink. Propojte ji s příštím během, abychom mohli začít počítat únavu materiálu.',
          tone: EquipmentIntelligenceSignalTone.opportunity,
          equipmentId: item.id,
        ),
      );
    }

    if (missingRunningDefault || missingCyclingDefault) {
      final coverage = <String>[];
      if (missingRunningDefault) {
        coverage.add('běh');
      }
      if (missingCyclingDefault) {
        coverage.add('cyklistiku');
      }
      signals.add(
        EquipmentIntelligenceSignal(
          title: '⚙️ Chybí výchozí vybavení',
          detail:
              'Nastavte si výchozí botu pro ${coverage.join(' a ')}, aby se nové tréninky párovaly zcela automaticky.',
          tone: EquipmentIntelligenceSignalTone.opportunity,
        ),
      );
    }

    return signals.take(4).toList(growable: false);
  }

  RunnerWeightClass _estimateWeightClass(UserProfile? profile) {
    if (profile == null) return RunnerWeightClass.midweight;
    final gender = profile.gender;
    final isHeavy =
        profile.context.injuryKnee == 'active' ||
        profile.context.injuryAchilles == 'active' ||
        profile.context.asphaltTolerance < 4;

    if (gender == AthleteGender.female) {
      return isHeavy
          ? RunnerWeightClass.midweight
          : RunnerWeightClass.lightweight;
    } else {
      return isHeavy
          ? RunnerWeightClass.heavyweight
          : RunnerWeightClass.midweight;
    }
  }

  double _getWeightMultiplier(RunnerWeightClass weightClass) {
    switch (weightClass) {
      case RunnerWeightClass.lightweight:
        return 0.85;
      case RunnerWeightClass.midweight:
        return 1.0;
      case RunnerWeightClass.heavyweight:
        return 1.25;
      case RunnerWeightClass.ultraheavy:
        return 1.5;
    }
  }

  bool _checkIfCarbonPlated(String name) {
    final lowerName = name.toLowerCase();
    return lowerName.contains('vaporfly') ||
        lowerName.contains('alphafly') ||
        lowerName.contains('adios pro') ||
        lowerName.contains('carbon') ||
        lowerName.contains('metaspeed') ||
        lowerName.contains('endorphin pro') ||
        lowerName.contains('deviate') ||
        lowerName.contains('sc elite') ||
        lowerName.contains('rocket x') ||
        lowerName.contains('prime x');
  }

  bool _checkIfWetSession(TrainingSession session) {
    final notes = session.notes?.toLowerCase() ?? '';
    final label = session.activityTypeLabel?.toLowerCase() ?? '';
    final isWet =
        notes.contains('wet') ||
        notes.contains('rain') ||
        notes.contains('mud') ||
        notes.contains('snow') ||
        notes.contains('water') ||
        notes.contains('dešť') ||
        notes.contains('blát') ||
        notes.contains('mokr') ||
        notes.contains('vlhk') ||
        notes.contains('sněh') ||
        notes.contains('břečk') ||
        label.contains('wet') ||
        label.contains('rain') ||
        label.contains('mud');
    return isWet;
  }

  bool _isSessionWithinEquipmentWindow(
    TrainingSession session,
    EquipmentItem item,
  ) {
    if (session.dateTime.isBefore(item.addedAt)) {
      return false;
    }
    final retiredAt = item.retiredAt;
    if (retiredAt != null && session.dateTime.isAfter(retiredAt)) {
      return false;
    }
    return true;
  }

  double _recommendedDistanceKm(
    EquipmentCategory category, {
    bool isCarbonPlated = false,
  }) {
    if (isCarbonPlated && category == EquipmentCategory.runningShoes) {
      return 350.0;
    }
    switch (category) {
      case EquipmentCategory.runningShoes:
        return 700;
      case EquipmentCategory.spikes:
        return 250;
      case EquipmentCategory.bike:
        return 5000;
    }
  }

  int _staleThresholdDays(
    EquipmentCategory category, {
    bool isCarbonPlated = false,
  }) {
    if (isCarbonPlated && category == EquipmentCategory.runningShoes) {
      return 14; // carbon shoes used less frequently but should be tracked closely
    }
    switch (category) {
      case EquipmentCategory.runningShoes:
      case EquipmentCategory.spikes:
        return 21;
      case EquipmentCategory.bike:
        return 30;
    }
  }
}
