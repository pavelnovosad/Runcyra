part of 'training_plan_screen.dart';

extension _TrainingPlanInsightsPart on _TrainingPlanScreenState {
  Widget _buildTrendSnapshot() {
    final trend = _trendSnapshot;
    if (trend == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Control tower'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trend.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _controlPill('Readiness', trend.readinessTrend),
              _controlPill('Load', trend.loadBalance),
              _controlPill('Consistency', trend.consistencyTrend),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataAudit() {
    final audit = _dataAudit;
    if (audit == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Data quality audit'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${audit.coverageScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Coach precision is only as strong as the signals feeding it. This audit shows what the engine can trust and what is still blurring decisions.'
                .tr(),
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _connectedMetric(
            'Current quality',
            audit.qualityLabel,
            'How dependable the current coaching signal is',
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Reliable signals',
            color: const Color(0xFF06364D),
            items: audit.reliableSignals,
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Precision blockers',
            color: const Color(0xFF9C6B3E),
            items: audit.precisionBlockers,
          ),
        ],
      ),
    );
  }

  Widget _buildWeekExecutionSummary() {
    final summary = _weekExecutionSummary;
    if (summary == null) {
      return _surface(
        color: const Color(0xFFFFFBF3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Coach horizon execution'.tr(),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Export the current coach horizon to calendar to unlock execution scoring, post-workout reviews, and debrief quality.'
                  .tr(),
              style: TextStyle(color: Color(0xFF42626C), height: 1.4),
            ),
          ],
        ),
      );
    }

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Coach horizon execution'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This is where the coach judges how the current 7-day horizon was actually absorbed, not just how it looked on paper.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _roadmapStat('${summary.executionScore}', 'execution score'),
              _roadmapStat(
                '${(summary.completionRate * 100).round()}%',
                'completion rate',
              ),
              _roadmapStat(
                '${(summary.reviewRate * 100).round()}%',
                'review coverage',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Completed',
                  '${summary.completedCount}/${summary.totalCount}',
                  'Planned sessions marked complete',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Average RPE',
                  summary.averagePerceivedEffort == null
                      ? '--'
                      : summary.averagePerceivedEffort!.toStringAsFixed(1),
                  'Average perceived effort from reviewed sessions',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Actual duration',
                  _durationLabel(summary.actualDuration),
                  'Logged duration versus the plan',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Actual distance',
                  UnitPreferencesService.instance.formatDistance(
                    summary.actualDistance,
                    decimals: 1,
                  ),
                  'Logged distance versus the plan',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoggingPriorities() {
    if (_loggingPriorities.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What to log next'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the highest-leverage inputs to improve coach accuracy next, not just more data for the sake of data.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._loggingPriorities.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF9C6B3E).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF9C6B3E),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF42626C),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReplanWatch() {
    final watch = _replanWatch;
    if (watch == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Replan watch'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${watch.replanRiskScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            watch.stabilityLabel,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This is where the coach decides whether the week should be protected, trimmed, or structurally rebuilt.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Why hold steady',
            color: const Color(0xFF00A7C2),
            items: watch.holdSteadyReasons,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'What would trigger a replan',
            color: const Color(0xFFFF7A45),
            items: watch.replanTriggers,
          ),
        ],
      ),
    );
  }

  Widget _buildReplanConfidence() {
    final confidence = _replanConfidence;
    if (confidence == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Replan confidence'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${confidence.confidenceScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            confidence.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Confidence signals',
            color: const Color(0xFF00A7C2),
            items: confidence.confidenceSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Uncertainty signals',
            color: const Color(0xFFFF7A45),
            items: confidence.uncertaintySignals,
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyStrategyMemo() {
    final memo = _weeklyStrategyMemo;
    if (memo == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Weekly strategy memo'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            memo.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Must-win moments',
            color: const Color(0xFF06364D),
            items: memo.mustWinMoments,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Avoidable mistakes',
            color: const Color(0xFFFF7A45),
            items: memo.avoidableMistakes,
          ),
        ],
      ),
    );
  }

  Widget _buildMicroCycleVerdict() {
    final verdict = _microCycleVerdict;
    if (verdict == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Micro-cycle verdict'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            verdict.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Why this verdict',
            color: const Color(0xFF06364D),
            items: verdict.verdictReasons,
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseExitCriteria() {
    final criteria = _phaseExitCriteria;
    if (criteria == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Phase exit criteria'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            criteria.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Ready signals',
            color: const Color(0xFF00A7C2),
            items: criteria.readySignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Hold-back signals',
            color: const Color(0xFFFF7A45),
            items: criteria.holdBackSignals,
          ),
        ],
      ),
    );
  }

  Widget _buildBlockNarrative() {
    final narrative = _blockNarrative;
    if (narrative == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Block narrative'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            narrative.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Storyline beats',
            color: const Color(0xFF06364D),
            items: narrative.storylineBeats,
          ),
        ],
      ),
    );
  }

  Widget _buildBlockMomentumSnapshot() {
    final momentum = _blockMomentumSnapshot;
    if (momentum == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Block momentum'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${momentum.momentumScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            momentum.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Tailwinds',
            color: const Color(0xFF00A7C2),
            items: momentum.tailwinds,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Headwinds',
            color: const Color(0xFFFF7A45),
            items: momentum.headwinds,
          ),
        ],
      ),
    );
  }

  Widget _buildWeekVolatility() {
    final volatility = _weekVolatility;
    if (volatility == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Week volatility'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${volatility.volatilityScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            volatility.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Stabilizers',
            color: const Color(0xFF00A7C2),
            items: volatility.stabilizers,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Volatility drivers',
            color: const Color(0xFFFF7A45),
            items: volatility.volatilityDrivers,
          ),
        ],
      ),
    );
  }

  Widget _buildRaceExecutionConfidence() {
    final confidence = _raceExecutionConfidence;
    if (confidence == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Race execution confidence'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${confidence.confidenceScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            confidence.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Confidence signals',
            color: const Color(0xFF00A7C2),
            items: confidence.confidenceSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Weak links',
            color: const Color(0xFFFF7A45),
            items: confidence.weakLinks,
          ),
        ],
      ),
    );
  }

  Widget _buildDecisionDebtSnapshot() {
    final debt = _decisionDebtSnapshot;
    if (debt == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Decision debt'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            debt.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Outstanding debts',
            color: const Color(0xFFFF7A45),
            items: debt.debts,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Paydown moves',
            color: const Color(0xFF06364D),
            items: debt.paydownMoves,
          ),
        ],
      ),
    );
  }

  Widget _buildComplianceForecast() {
    final forecast = _complianceForecast;
    if (forecast == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Compliance forecast'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${forecast.forecastScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            forecast.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Tailwinds',
            color: const Color(0xFF00A7C2),
            items: forecast.tailwinds,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Risks',
            color: const Color(0xFFFF7A45),
            items: forecast.risks,
          ),
        ],
      ),
    );
  }

  Widget _buildReadinessDecayRisk() {
    final risk = _readinessDecayRisk;
    if (risk == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Readiness decay risk'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${risk.riskScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            risk.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Preservation moves',
            color: const Color(0xFF00A7C2),
            items: risk.preservationMoves,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Decay drivers',
            color: const Color(0xFFFF7A45),
            items: risk.decayDrivers,
          ),
        ],
      ),
    );
  }

  Widget _buildStressBalanceSnapshot() {
    final stress = _stressBalanceSnapshot;
    if (stress == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Stress balance'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${stress.balanceScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            stress.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Supportive factors',
            color: const Color(0xFF00A7C2),
            items: stress.supportiveFactors,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Imbalance signals',
            color: const Color(0xFFFF7A45),
            items: stress.imbalanceSignals,
          ),
        ],
      ),
    );
  }

  Widget _buildLoadHonestyCheck() {
    final honesty = _loadHonestyCheck;
    if (honesty == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Load honesty'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            honesty.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Honest signals',
            color: const Color(0xFF00A7C2),
            items: honesty.honestSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Distortion signals',
            color: const Color(0xFFFF7A45),
            items: honesty.distortionSignals,
          ),
        ],
      ),
    );
  }

  Widget _buildDurabilityWatch() {
    final durability = _durabilityWatch;
    if (durability == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Durability watch'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${durability.durabilityScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            durability.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Durable signals',
            color: const Color(0xFF00A7C2),
            items: durability.durableSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Fragility signals',
            color: const Color(0xFFFF7A45),
            items: durability.fragilitySignals,
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryConfidence() {
    final confidence = _recoveryConfidence;
    if (confidence == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recovery confidence'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${confidence.confidenceScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            confidence.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Confidence signals',
            color: const Color(0xFF00A7C2),
            items: confidence.confidenceSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Blockers',
            color: const Color(0xFFFF7A45),
            items: confidence.blockers,
          ),
        ],
      ),
    );
  }

  Widget _buildReadinessWindows() {
    if (_readinessWindows.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Readiness windows'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the windows in the week where readiness should either be protected, restored, or spent carefully.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._readinessWindows.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanStability() {
    final stability = _planStability;
    if (stability == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Plan stability'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            stability.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Stabilizers',
            color: const Color(0xFF06364D),
            items: stability.stabilizers,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Fragilities',
            color: const Color(0xFFFF7A45),
            items: stability.fragilities,
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseGuardrails() {
    if (_phaseGuardrails.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Phase guardrails'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Each phase has a job, and most wasted weeks come from drifting away from that job without noticing.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._phaseGuardrails.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: Color(0xFF06364D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.body,
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseFit() {
    final fit = _phaseFit;
    if (fit == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Phase fit'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            fit.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Fit signals',
            color: const Color(0xFF00A7C2),
            items: fit.fitSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Mismatch signals',
            color: const Color(0xFFFF7A45),
            items: fit.mismatchSignals,
          ),
        ],
      ),
    );
  }

  Widget _buildRaceReadinessSnapshot() {
    final readiness = _raceReadinessSnapshot;
    if (readiness == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Race readiness'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${readiness.readinessScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            readiness.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Supporting signals',
            color: const Color(0xFF06364D),
            items: readiness.supportingSignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Missing pieces',
            color: const Color(0xFFFF7A45),
            items: readiness.missingPieces,
          ),
        ],
      ),
    );
  }

  Widget _buildConfidencePulse() {
    final pulse = _confidencePulse;
    if (pulse == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Confidence pulse'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${pulse.confidenceScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pulse.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Confidence builders',
            color: const Color(0xFF00A7C2),
            items: pulse.confidenceBuilders,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Confidence drains',
            color: const Color(0xFFFF7A45),
            items: pulse.confidenceDrains,
          ),
        ],
      ),
    );
  }

  Widget _buildFreshnessBudget() {
    final budget = _freshnessBudget;
    if (budget == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Freshness budget'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${budget.reserveScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            budget.headline,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Freshness is a resource. The coach should show where it needs to be protected and where it is most likely to leak away.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Protect here',
            color: const Color(0xFF00A7C2),
            items: budget.protectMoments,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Leak risks',
            color: const Color(0xFFFF7A45),
            items: budget.leakRisks,
          ),
        ],
      ),
    );
  }

  Widget _buildSessionCostMap() {
    if (_sessionCostMap.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Session cost map'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the sessions or decision points carrying the biggest cost in the week, so the user knows what deserves protection.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._sessionCostMap.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimumEffectiveWeek() {
    final week = _minimumEffectiveWeek;
    if (week == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Minimum effective week'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            week.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Essential pieces',
            color: const Color(0xFF06364D),
            items: week.essentialPieces,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Optional pieces',
            color: const Color(0xFFFF7A45),
            items: week.optionalPieces,
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryLadder() {
    final ladder = _recoveryLadder;
    if (ladder == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recovery ladder'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ladder.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Step-down options',
            color: const Color(0xFF06364D),
            items: ladder.stepDownOptions,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Return-to-flow rules',
            color: const Color(0xFFFF7A45),
            items: ladder.returnToFlowRules,
          ),
        ],
      ),
    );
  }

  Widget _buildSupportPressureSnapshot() {
    final support = _supportPressureSnapshot;
    if (support == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Support pressure'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            support.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Support wins',
            color: const Color(0xFF00A7C2),
            items: support.supportWins,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Support leaks',
            color: const Color(0xFFFF7A45),
            items: support.supportLeaks,
          ),
        ],
      ),
    );
  }

  Widget _buildSupportBottleneck() {
    final bottleneck = _supportBottleneck;
    if (bottleneck == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Support bottleneck'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            bottleneck.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Bottlenecks',
            color: const Color(0xFFFF7A45),
            items: bottleneck.bottlenecks,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Unlocks',
            color: const Color(0xFF06364D),
            items: bottleneck.unlocks,
          ),
        ],
      ),
    );
  }

  Widget _buildCostOfAggression() {
    final aggression = _costOfAggression;
    if (aggression == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cost of aggression'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            aggression.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Hidden costs',
            color: const Color(0xFFFF7A45),
            items: aggression.hiddenCosts,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Smarter alternatives',
            color: const Color(0xFF06364D),
            items: aggression.smarterAlternatives,
          ),
        ],
      ),
    );
  }

  Widget _buildKeySessionMap() {
    if (_keySessionMap.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Key session map'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the sessions that actually carry the week. Everything else should support them instead of competing with them.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._keySessionMap.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.role,
                            style: const TextStyle(
                              color: AppTheme.accessibleCyan,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.protectionRule,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadDistributionSnapshot() {
    final snapshot = _loadDistributionSnapshot;
    if (snapshot == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Load distribution'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Load calls',
            color: const Color(0xFF06364D),
            items: snapshot.loadCalls,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Rebalancing ideas',
            color: const Color(0xFFFF7A45),
            items: snapshot.rebalancingIdeas,
          ),
        ],
      ),
    );
  }

  Widget _buildAdaptationOpportunities() {
    if (_adaptationOpportunities.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Adaptation opportunities'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the next places where the coach sees real upside, without pretending every improvement has to come from adding more training.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._adaptationOpportunities.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00A7C2).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: AppTheme.accessibleCyan,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityStack() {
    if (_priorityStack.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Priority stack'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The coach should make it obvious what matters most right now instead of treating every recommendation as equally urgent.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._priorityStack.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiskAlerts() {
    if (_riskAlerts.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Risk alerts'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the things most likely to reduce the value of the block if they are ignored.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._riskAlerts.map(
            (alert) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _riskColor(alert.severity).withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _riskColor(alert.severity).withValues(alpha: 0.22),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _riskColor(
                              alert.severity,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            alert.severity,
                            style: TextStyle(
                              color: _riskColor(alert.severity),
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            alert.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF06364D),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      alert.body,
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecisionDigest() {
    final digest = _decisionDigest;
    if (digest == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Coach decision digest'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            digest.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Key calls',
            color: const Color(0xFF06364D),
            items: digest.keyCalls,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Key warnings',
            color: const Color(0xFFFF7A45),
            items: digest.keyWarnings,
          ),
        ],
      ),
    );
  }

  Widget _buildResourceAllocation() {
    final allocation = _resourceAllocation;
    if (allocation == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resource allocation'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            allocation.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Spend here',
            color: const Color(0xFF06364D),
            items: allocation.spendHere,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Save here',
            color: const Color(0xFFFF7A45),
            items: allocation.saveHere,
          ),
        ],
      ),
    );
  }

  Widget _buildConsistencyEconomics() {
    final economics = _consistencyEconomics;
    if (economics == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Consistency economics'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            economics.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'High-return moves',
            color: const Color(0xFF00A7C2),
            items: economics.highReturnMoves,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Poor-return moves',
            color: const Color(0xFFFF7A45),
            items: economics.poorReturnMoves,
          ),
        ],
      ),
    );
  }

  Widget _buildNextBestActions() {
    if (_nextBestActions.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Next best actions'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the highest-value next moves right now, not the longest possible to-do list.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._nextBestActions.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperatingMode() {
    final mode = _operatingMode;
    if (mode == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Coach operating mode'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            mode.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Priorities',
            color: const Color(0xFF06364D),
            items: mode.priorities,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Avoid',
            color: const Color(0xFFFF7A45),
            items: mode.avoidances,
          ),
        ],
      ),
    );
  }

  Widget _buildContradictionCheck() {
    final check = _contradictionCheck;
    if (check == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Coach contradiction check'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            check.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Aligned calls',
            color: const Color(0xFF00A7C2),
            items: check.alignedCalls,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Tension points',
            color: const Color(0xFFFF7A45),
            items: check.tensionPoints,
          ),
        ],
      ),
    );
  }

  Widget _buildTrustSummary() {
    final trust = _trustSummary;
    if (trust == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Coach trust summary'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${trust.trustScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            trust.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Trust builders',
            color: const Color(0xFF00A7C2),
            items: trust.trustBuilders,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Trust risks',
            color: const Color(0xFFFF7A45),
            items: trust.trustRisks,
          ),
        ],
      ),
    );
  }

  Widget _buildStrategicPatience() {
    final patience = _strategicPatience;
    if (patience == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Strategic patience'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            patience.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Patience wins',
            color: const Color(0xFF00A7C2),
            items: patience.patienceWins,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Impatience costs',
            color: const Color(0xFFFF7A45),
            items: patience.impatienceCosts,
          ),
        ],
      ),
    );
  }

  Widget _buildFailureModeRadar() {
    final radar = _failureModeRadar;
    if (radar == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Failure mode radar'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            radar.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Likely failure modes',
            color: const Color(0xFFFF7A45),
            items: radar.likelyFailureModes,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Prevention moves',
            color: const Color(0xFF06364D),
            items: radar.preventionMoves,
          ),
        ],
      ),
    );
  }

  Widget _buildExecutionSimplicity() {
    final simplicity = _executionSimplicity;
    if (simplicity == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Execution simplicity'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            simplicity.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Simplifiers',
            color: const Color(0xFF06364D),
            items: simplicity.simplifiers,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Complexity leaks',
            color: const Color(0xFFFF7A45),
            items: simplicity.complexityLeaks,
          ),
        ],
      ),
    );
  }

  Widget _buildFocusLadder() {
    final ladder = _focusLadder;
    if (ladder == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Focus ladder'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ladder.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Primary focus',
            color: const Color(0xFF06364D),
            items: ladder.primaryFocus,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Secondary focus',
            color: const Color(0xFF00A7C2),
            items: ladder.secondaryFocus,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Deprioritize',
            color: const Color(0xFFFF7A45),
            items: ladder.deprioritize,
          ),
        ],
      ),
    );
  }

  Widget _buildCoachTransparency() {
    final transparency = _transparencySnapshot;
    if (transparency == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Coach transparency'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${transparency.confidenceScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            transparency.confidenceLabel,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'The coach should show what it knows, what it is inferring, and what would make the decision sharper.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          _transparencyBlock(
            'What the coach is using',
            transparency.dataInputs,
          ),
          if (transparency.assumptions.isNotEmpty) ...[
            const SizedBox(height: 12),
            _transparencyBlock('Assumptions', transparency.assumptions),
          ],
          if (transparency.unknowns.isNotEmpty) ...[
            const SizedBox(height: 12),
            _transparencyBlock('Unknowns', transparency.unknowns),
          ],
          if (transparency.waysToImprove.isNotEmpty) ...[
            const SizedBox(height: 12),
            _transparencyBlock(
              'What improves accuracy',
              transparency.waysToImprove,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaperShield() {
    final shield = _taperShield;
    if (shield == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Taper shield'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            shield.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Protectors',
            color: const Color(0xFF00A7C2),
            items: shield.protectors,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Saboteurs',
            color: const Color(0xFFFF7A45),
            items: shield.saboteurs,
          ),
        ],
      ),
    );
  }

  Widget _buildFrictionMap() {
    if (_frictionMap.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Friction map'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the places where the week is most likely to lose value inside real life, not just inside the training theory.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._frictionMap.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF7A45).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: TextStyle(
                          color: AppTheme.resolveLightStatusTone(
                            const Color(0xFFFF7A45),
                            surface: AppTheme.shellBackground,
                            tintAlpha: 0.12,
                          ),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsistencyRescueSnapshot() {
    final rescue = _consistencyRescueSnapshot;
    if (rescue == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Consistency rescue'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            rescue.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Rescue priorities',
            color: const Color(0xFF06364D),
            items: rescue.rescuePriorities,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Simplifiers',
            color: const Color(0xFFFF7A45),
            items: rescue.simplifiers,
          ),
        ],
      ),
    );
  }

  Widget _buildAutopilotCues() {
    if (_autopilotCues.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Autopilot cues'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are simple default rules the athlete can follow without negotiating every situation from scratch.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._autopilotCues.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.trigger,
                      style: const TextStyle(
                        color: Color(0xFF06364D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.cue,
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBenchmarkGaps() {
    if (_benchmarkGaps.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Benchmark gaps'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the missing anchors that still limit how precise the coach can be about performance and progression.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._benchmarkGaps.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF7A45).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: TextStyle(
                          color: AppTheme.resolveLightStatusTone(
                            const Color(0xFFFF7A45),
                            surface: AppTheme.shellBackground,
                            tintAlpha: 0.12,
                          ),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignalBlindSpots() {
    if (_signalBlindSpots.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Signal blind spots'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the places where the coach still does not see clearly enough and has to infer more than ideal.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._signalBlindSpots.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF7A45).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: TextStyle(
                          color: AppTheme.resolveLightStatusTone(
                            const Color(0xFFFF7A45),
                            surface: AppTheme.shellBackground,
                            tintAlpha: 0.12,
                          ),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStimulusCoverage() {
    final coverage = _stimulusCoverage;
    if (coverage == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stimulus coverage'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            coverage.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Covered stimuli',
            color: const Color(0xFF00A7C2),
            items: coverage.coveredStimuli,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Missing or thin stimuli',
            color: const Color(0xFFFF7A45),
            items: coverage.missingStimuli,
          ),
        ],
      ),
    );
  }

  Widget _buildTrainingIdentity() {
    final identity = _trainingIdentity;
    if (identity == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Training identity'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            identity.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Identity signals',
            color: const Color(0xFF00A7C2),
            items: identity.identitySignals,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Identity risks',
            color: const Color(0xFFFF7A45),
            items: identity.identityRisks,
          ),
        ],
      ),
    );
  }

  Widget _buildGoalPressureAlignment() {
    final alignment = _goalPressureAlignment;
    if (alignment == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Goal pressure alignment'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            alignment.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Aligned pressure',
            color: const Color(0xFF00A7C2),
            items: alignment.alignedPressures,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Misaligned pressure',
            color: const Color(0xFFFF7A45),
            items: alignment.misalignedPressures,
          ),
        ],
      ),
    );
  }

  Widget _buildEventProximityPressure() {
    final pressure = _eventProximityPressure;
    if (pressure == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Event proximity pressure'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${pressure.pressureScore}%',
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pressure.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Helpful pressure',
            color: const Color(0xFF00A7C2),
            items: pressure.helpfulPressures,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Risky pressure',
            color: const Color(0xFFFF7A45),
            items: pressure.riskyPressures,
          ),
        ],
      ),
    );
  }

  Widget _buildAdaptationScorecard() {
    final scorecard = _adaptationScorecard;
    if (scorecard == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Adaptation scorecard'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            scorecard.headline,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Where adaptation is landing',
            color: const Color(0xFF00A7C2),
            items: scorecard.gains,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Where adaptation is leaking',
            color: const Color(0xFFFF7A45),
            items: scorecard.leaks,
          ),
        ],
      ),
    );
  }

  Widget _buildExecutionRobustness() {
    final robustness = _executionRobustness;
    if (robustness == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Execution robustness'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'A strong plan is not just physiologically smart. It also survives real weeks, protects key sessions, and recovers quickly when things slip.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Key-session protection',
            color: const Color(0xFF06364D),
            items: robustness.keySessionProtections,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Schedule friction points',
            color: const Color(0xFFFF7A45),
            items: robustness.scheduleFrictionPoints,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Consistency rescue',
            color: const Color(0xFF00A7C2),
            items: robustness.consistencyRescuePlan,
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessMarkers() {
    if (_successMarkers.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Success markers'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the signs that the week is actually working, plus the traps that usually make it look productive while leaking value.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._successMarkers.map(
            (marker) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      marker.title,
                      style: const TextStyle(
                        color: Color(0xFF06364D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Success: {definition}'.trWith({
                        'definition': marker.successDefinition,
                      }),
                      style: const TextStyle(
                        color: AppTheme.accessibleCyan,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Trap: {trap}'.trWith({'trap': marker.failureTrap}),
                      style: TextStyle(
                        color: AppTheme.resolveLightStatusTone(
                          const Color(0xFFFF7A45),
                          surface: AppTheme.shellBackground,
                        ),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDecisionWindows() {
    if (_decisionWindows.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Decision windows'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the moments in the week where small decisions have outsized consequences.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._decisionWindows.map(
            (window) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        window.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            window.focus,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            window.decisionRule,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTomorrowPreview() {
    final preview = _tomorrowPreview;
    if (preview == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tomorrow preview'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            preview.title,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            preview.body,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 12),
          ...preview.cues.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                '• $item',
                style: const TextStyle(color: Color(0xFF315866), height: 1.35),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScenarioRules() {
    if (_scenarioRules.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'If-then rules'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These rules make the coach easier to use under pressure, because the response is already decided before the moment gets noisy.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._scenarioRules.map(
            (rule) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rule.scenario,
                      style: const TextStyle(
                        color: Color(0xFF06364D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      rule.response,
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackOptions() {
    if (_fallbackOptions.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fallback options'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'If the day does not feel the way the plan expected, these are the next safest decisions.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._fallbackOptions.map(
            (option) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF06364D),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      option.description,
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionIntervention() {
    final intervention = _nutritionIntervention;
    if (intervention == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fueling intervention'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            intervention.headline,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            intervention.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 12),
          ...intervention.actions.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                '• $item',
                style: const TextStyle(color: Color(0xFF315866), height: 1.35),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSnapshot() {
    final snapshot = _progressSnapshot;
    if (snapshot == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Progress snapshot'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.phaseBrief,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 14),
          _snapshotBlock(
            title: 'Biggest wins',
            color: const Color(0xFF00A7C2),
            items: snapshot.biggestWins,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Biggest gaps',
            color: const Color(0xFFE76F51),
            items: snapshot.biggestGaps,
          ),
          const SizedBox(height: 12),
          _snapshotBlock(
            title: 'Next block focus',
            color: const Color(0xFF06364D),
            items: snapshot.nextBlockFocus,
          ),
        ],
      ),
    );
  }

  Widget _buildHabitPlan() {
    if (_habitPlan.isEmpty) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Behavior goals'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'These are the small repeated actions that make the plan more likely to work in real life.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 14),
          ..._habitPlan.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF06364D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          color: Color(0xFF06364D),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              color: Color(0xFF06364D),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryProtocol() {
    final protocol = _recoveryProtocol;
    if (protocol == null) return const SizedBox.shrink();

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recovery protocol'.tr(),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            protocol.headline,
            style: const TextStyle(
              color: Color(0xFF7A5C61),
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            protocol.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 12),
          ...protocol.actions.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                '• $item',
                style: const TextStyle(color: Color(0xFF315866), height: 1.35),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArchitecture(CoachWeek currentWeek) {
    final distribution = currentWeek.intensityDistribution;
    return _surface(
      color: const Color(0xFF06364D),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Weekly architecture'.tr(),
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            currentWeek.theme,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _architectureStat(
                  UnitPreferencesService.instance.formatDistance(
                    currentWeek.runningKmTarget,
                    decimals: 0,
                  ),
                  'Running target',
                ),
              ),
              Expanded(
                child: _architectureStat(
                  '${currentWeek.cyclingHoursTarget.toStringAsFixed(1)} h',
                  'Cycling target',
                ),
              ),
              Expanded(
                child: _architectureStat(
                  '${currentWeek.strengthSessionsTarget}',
                  'Strength sessions',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Intensity distribution'.tr(),
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Row(
              children: [
                _distributionSlice(distribution.low, const Color(0xFFB7E4C7)),
                _distributionSlice(
                  distribution.moderate,
                  const Color(0xFFF4A261),
                ),
                _distributionSlice(distribution.high, const Color(0xFFE76F51)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Low {low}%  •  Moderate {moderate}%  •  High {high}%'.trWith({
              'low': distribution.low,
              'moderate': distribution.moderate,
              'high': distribution.high,
            }),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Guardrails'.tr(),
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ..._coachPlan!.guardrails.map(
            (guardrail) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Color(0xFFF4A261),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      guardrail,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _architectureStat(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _distributionSlice(int percent, Color color) {
    return Expanded(
      flex: percent,
      child: Container(height: 14, color: color),
    );
  }

  Widget _buildRoadmap(List<CoachWeek> weeks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Block roadmap'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        ...weeks.map(
          (week) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _phaseColor(
                            week.phase,
                          ).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          week.phase.displayName,
                          style: TextStyle(
                            color: _phaseColor(week.phase),
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _TrainingPlanScreenState._dfDayMonth.format(
                          week.startDate,
                        ),
                        style: const TextStyle(
                          color: Color(0xFF42626C),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    week.theme,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _miniTag(
                        '${UnitPreferencesService.instance.formatDistance(week.runningKmTarget, decimals: 0)} run',
                      ),
                      _miniTag(
                        '${week.cyclingHoursTarget.toStringAsFixed(1)} h bike',
                      ),
                      _miniTag('${week.strengthSessionsTarget}x strength'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...week.adaptationTargets.map(
                    (target) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• $target',
                        style: const TextStyle(
                          color: Color(0xFF315866),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProCoachRoadmap(CoachPlanBlueprint coachPlan) {
    final buckets = coachPlan.proUpgradeBuckets;
    final totalUpgrades = buckets.fold<int>(
      0,
      (sum, bucket) => sum + bucket.upgrades.length,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Pro coach roadmap'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        _surface(
          color: const Color(0xFFFFFBF3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This is the capability map that takes the product from a good planner to a real performance coach.'
                    .tr(),
                style: TextStyle(color: Color(0xFF42626C), height: 1.42),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _roadmapStat(
                    '$totalUpgrades',
                    'upgrade ideas implemented in the roadmap layer',
                  ),
                  _roadmapStat('${buckets.length}', 'pro domains'),
                  _roadmapStat(
                    '${coachPlan.profile.goal.displayName} fit',
                    'goal-aware capability map',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...buckets.asMap().entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildUpgradeBucketCard(
              bucket: entry.value,
              bucketIndex: entry.key,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpgradeBucketCard({
    required CoachUpgradeBucket bucket,
    required int bucketIndex,
  }) {
    final accent = _bucketAccent(bucketIndex);
    final preview = bucket.upgrades.take(5).toList();
    return _surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bucket.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      bucket.subtitle,
                      style: const TextStyle(
                        color: Color(0xFF615B50),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '{n} idea|{n} ideas|{n} ideas'.trPlural(
                    bucket.upgrades.length,
                  ),
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...preview.asMap().entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${entry.key + 1}',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entry.value,
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '{n} more capability is mapped in this domain.|{n} more capabilities are mapped in this domain.|{n} more capabilities are mapped in this domain.'
                      .trPlural(bucket.upgrades.length - preview.length),
                  style: const TextStyle(
                    color: Color(0xFF42626C),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _showUpgradeBucketSheet(bucket, accent),
                child: Text('View all'.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roadmapStat(String value, String label) {
    return _coachGlassBlock(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF42626C),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  PlannedWorkout? _findSyncedWorkout(DateTime date, CoachWorkout workout) {
    final weekStart = _TrainingPlanScreenState._mondayOf(date);
    final syncedWeek = _historicalPlans.firstWhere(
      (plan) => _sameDay(plan.weekStartDate, weekStart),
      orElse: () => WeeklyPlan(
        id: '__empty__',
        name: 'Empty',
        weekStartDate: weekStart,
        workouts: const [],
        totalPlannedDistance: 0,
        totalPlannedDuration: Duration.zero,
      ),
    );
    if (syncedWeek.id == '__empty__') return null;
    final weekDay = WeekDay.values[date.weekday - 1];
    for (final candidate in syncedWeek.workouts) {
      if (candidate.day == weekDay &&
          candidate.type == workout.type &&
          candidate.title == workout.title) {
        return candidate;
      }
    }
    return null;
  }

  Widget _statusTag(PlannedWorkout workout) {
    final reviewed = workout.review != null;
    final completed = workout.isCompleted;
    final color = reviewed
        ? const Color(0xFF00A7C2)
        : completed
        ? const Color(0xFFFF7A45)
        : const Color(0xFF5E6AD2);
    final label = reviewed
        ? 'Reviewed'
        : completed
        ? 'Completed'
        : 'Planned';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.18),
            Colors.white.withValues(alpha: 0.92),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _transparencyBlock(String title, List<String> items) {
    return _coachGlassBlock(
      accent: const Color(0xFF00A7C2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.auto_awesome,
                      size: 12,
                      color: AppTheme.accessibleCyan,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.tr(),
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.38,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _snapshotBlock({
    required String title,
    required Color color,
    required List<String> items,
  }) {
    return _coachGlassBlock(
      accent: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(top: 7),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.30),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      item.tr(),
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.38,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controlPill(String label, String value) {
    return _coachGlassBlock(
      width: 180,
      accent: const Color(0xFFFF7A45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF42626C),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF061525),
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openDailyCheckIn({
    required DateTime focusDate,
    CoachDailyCheckIn? existing,
  }) async {
    double sleep = (existing?.sleepQuality ?? 3).toDouble();
    double soreness = (existing?.soreness ?? 3).toDouble();
    double stress = (existing?.stress ?? 3).toDouble();
    double motivation = (existing?.motivation ?? 3).toDouble();
    bool hasPain = existing?.hasPain ?? false;
    bool feelsIll = existing?.feelsIll ?? false;
    final noteController = TextEditingController(text: existing?.note ?? '');

    if (!mounted) return;
    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Readiness check-in'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => _coachSheetScaffold(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Readiness check-in'.tr(),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Log the signal for ${_TrainingPlanScreenState._dfWeekdayDayMonth.format(focusDate)} so the coach can decide how aggressive today should be.',
                    style: const TextStyle(
                      color: Color(0xFF42626C),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _checkInSlider(
                    label: 'Sleep quality',
                    value: sleep,
                    leading: 'Poor',
                    trailing: 'Excellent',
                    onChanged: (value) => setSheetState(() => sleep = value),
                  ),
                  _checkInSlider(
                    label: 'Soreness',
                    value: soreness,
                    leading: 'Fresh',
                    trailing: 'Heavy',
                    onChanged: (value) => setSheetState(() => soreness = value),
                  ),
                  _checkInSlider(
                    label: 'Stress',
                    value: stress,
                    leading: 'Calm',
                    trailing: 'High',
                    onChanged: (value) => setSheetState(() => stress = value),
                  ),
                  _checkInSlider(
                    label: 'Motivation',
                    value: motivation,
                    leading: 'Flat',
                    trailing: 'Sharp',
                    onChanged: (value) =>
                        setSheetState(() => motivation = value),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    value: hasPain,
                    onChanged: (value) {
                      HapticService.selection();
                      setSheetState(() => hasPain = value);
                    },
                    title: Text(
                      'Pain flag'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Use this when there is a mechanical issue, not just normal fatigue.'
                          .tr(),
                    ),
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFFE76F51),
                    activeTrackColor: const Color(0xFFF1B6A7),
                  ),
                  SwitchListTile(
                    value: feelsIll,
                    onChanged: (value) {
                      HapticService.selection();
                      setSheetState(() => feelsIll = value);
                    },
                    title: Text(
                      'Illness flag'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Use this for cold, fever, systemic symptoms, or feeling clearly unwell.'
                          .tr(),
                    ),
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFF7A5C61),
                    activeTrackColor: const Color(0xFFD6B7BC),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Optional note'.tr(),
                      hintText:
                          'Heavy legs after travel, poor sleep, mild calf tightness...'
                              .tr(),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            final navigator = Navigator.of(context);
                            await _planService.saveCoachCheckIn(
                              CoachDailyCheckIn(
                                date: focusDate,
                                sleepQuality: sleep.round(),
                                soreness: soreness.round(),
                                stress: stress.round(),
                                motivation: motivation.round(),
                                hasPain: hasPain,
                                feelsIll: feelsIll,
                                note: noteController.text.trim().isEmpty
                                    ? null
                                    : noteController.text.trim(),
                              ),
                            );
                            if (!mounted) return;
                            HapticService.success();
                            navigator.pop();
                            await _loadCoachWorkspace();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF06364D),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(
                            'Save check-in'.tr(),
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openWorkoutReview({
    required PlannedWorkout plannedWorkout,
    required Duration defaultDuration,
    double? defaultDistance,
  }) async {
    final syncedWeek = _syncedWeek;
    if (syncedWeek == null || !mounted) return;

    double distance =
        plannedWorkout.review?.actualDistance ?? defaultDistance ?? 0;
    double durationMinutes =
        (plannedWorkout.review?.actualDuration ?? defaultDuration).inMinutes
            .toDouble();
    double effort = (plannedWorkout.review?.perceivedEffort ?? 6).toDouble();
    final goodController = TextEditingController(
      text: plannedWorkout.review?.whatWentWell ?? '',
    );
    final badController = TextEditingController(
      text: plannedWorkout.review?.whatDidntWork ?? '',
    );
    final lessonController = TextEditingController(
      text: plannedWorkout.review?.lessonsLearned ?? '',
    );

    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: plannedWorkout.title.trim().isNotEmpty
          ? plannedWorkout.title.trim()
          : 'Workout review'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => _coachSheetScaffold(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      plannedWorkout.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Log what actually happened so the coach can judge execution quality and adapt the next week more intelligently.'
                        .tr(),
                    style: TextStyle(color: Color(0xFF42626C), height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  _reviewSlider(
                    label: 'Actual duration',
                    suffix: 'min',
                    value: durationMinutes,
                    min: 0,
                    max: 240,
                    divisions: 48,
                    onChanged: (value) =>
                        setSheetState(() => durationMinutes = value),
                  ),
                  _reviewSlider(
                    label: 'Actual distance',
                    suffix: 'km',
                    value: distance,
                    min: 0,
                    max: 60,
                    divisions: 120,
                    onChanged: (value) => setSheetState(() => distance = value),
                  ),
                  _reviewSlider(
                    label: 'Perceived effort',
                    suffix: '/10',
                    value: effort,
                    min: 1,
                    max: 10,
                    divisions: 9,
                    onChanged: (value) => setSheetState(() => effort = value),
                  ),
                  _reviewField(
                    controller: goodController,
                    label: 'What went well',
                    hint: 'Pacing, control, technique, fueling, confidence...',
                  ),
                  _reviewField(
                    controller: badController,
                    label: 'What did not work',
                    hint:
                        'Too hot, poor sleep, skipped reps, bad legs, travel...',
                  ),
                  _reviewField(
                    controller: lessonController,
                    label: 'Coach takeaway',
                    hint: 'What should the next plan remember?'.tr(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            final navigator = Navigator.of(context);
                            await _planService.saveWorkoutReview(
                              planId: syncedWeek.id,
                              workoutId: plannedWorkout.id,
                              review: WorkoutReview(
                                actualDistance: distance > 0 ? distance : null,
                                actualDuration: durationMinutes > 0
                                    ? Duration(minutes: durationMinutes.round())
                                    : null,
                                whatWentWell: _nonEmpty(goodController.text),
                                whatDidntWork: _nonEmpty(badController.text),
                                lessonsLearned: _nonEmpty(
                                  lessonController.text,
                                ),
                                perceivedEffort: effort.round(),
                                completedAt: DateTime.now(),
                              ),
                            );
                            if (!mounted) return;
                            HapticService.success();
                            navigator.pop();
                            await _loadCoachWorkspace();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF06364D),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(
                            'Save review'.tr(),
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _checkInSlider({
    required String label,
    required double value,
    required String leading,
    required String trailing,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                value.round().toString(),
                style: const TextStyle(
                  color: AppTheme.accessibleCyan,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Semantics(
            label: 'Plan adjustment value',
            child: Slider(
              semanticFormatterCallback: (double v) => v == v.roundToDouble()
                  ? '${v.round()}'
                  : v.toStringAsFixed(1),
              value: value,
              min: 1,
              max: 5,
              divisions: 4,
              activeColor: const Color(0xFF00A7C2),
              inactiveColor: const Color(0xFFBDEAF5),
              onChanged: (val) {
                HapticService.selection();
                onChanged(val);
              },
            ),
          ),
          Row(
            children: [
              Text(
                leading,
                style: const TextStyle(color: Color(0xFF42626C), fontSize: 12),
              ),
              const Spacer(),
              Text(
                trailing,
                style: const TextStyle(color: Color(0xFF42626C), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reviewSlider({
    required String label,
    required String suffix,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                suffix == 'km'
                    ? UnitPreferencesService.instance.formatDistance(
                        value,
                        decimals: 1,
                      )
                    : '${value.toStringAsFixed(0)} $suffix',
                style: const TextStyle(
                  color: AppTheme.accessibleCyan,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Semantics(
            label: 'Plan metric slider',
            child: Slider(
              semanticFormatterCallback: (double v) => v == v.roundToDouble()
                  ? '${v.round()}'
                  : v.toStringAsFixed(1),
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              activeColor: const Color(0xFF00A7C2),
              inactiveColor: const Color(0xFFBDEAF5),
              onChanged: (val) {
                HapticService.selection();
                onChanged(val);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewField({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _coachSheetScaffold({required Widget child}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFEAFBFF), Color(0xFFFFF4DC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(color: const Color(0xFFBDEAF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF07111E).withValues(alpha: 0.32),
            blurRadius: 34,
            offset: const Offset(0, -10),
          ),
          BoxShadow(
            color: const Color(0xFF5AC8FA).withValues(alpha: 0.14),
            blurRadius: 28,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _CoachSurfacePainter(
                  accent: Color(0xFF00A7C2),
                  isDark: false,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  void _showUpgradeBucketSheet(CoachUpgradeBucket bucket, Color accent) {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: bucket.title.trim().isNotEmpty
          ? bucket.title.trim()
          : 'Upgrade details'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AccessibleDraggableSheet(
        expand: false,
        initialChildSize: 0.82,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        builder: (context, scrollController) => _coachSheetScaffold(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF5AC8FA), Color(0xFFFFD166)],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    bucket.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  bucket.subtitle,
                  style: const TextStyle(
                    color: Color(0xFF42626C),
                    height: 1.42,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '{n} roadmap capability|{n} roadmap capabilities|{n} roadmap capabilities'
                        .trPlural(bucket.upgrades.length),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: bucket.upgrades.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              bucket.upgrades[index],
                              style: const TextStyle(
                                color: Color(0xFF315866),
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSchedule(CoachWeek currentWeek) {
    final workoutCount = currentWeek.days.fold<int>(
      0,
      (total, day) => total + day.workouts.length,
    );
    final keySessionCount = currentWeek.days.fold<int>(
      0,
      (total, day) =>
          total + day.workouts.where((workout) => workout.isKeySession).length,
    );
    final restDays = currentWeek.days
        .where((day) => day.workouts.isEmpty)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Coach week'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        _surface(
          color: const Color(0xFF07111E),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF5AC8FA), Color(0xFFFFD166)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFF5AC8FA,
                          ).withValues(alpha: 0.30),
                          blurRadius: 18,
                          offset: const Offset(0, 9),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.view_week_outlined,
                      color: Color(0xFF07111E),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentWeek.theme,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '{phase} phase • {date}'.trWith({
                            'phase': currentWeek.phase.displayName,
                            'date': _TrainingPlanScreenState._dfDayMonth.format(
                              currentWeek.startDate,
                            ),
                          }),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.68),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _coachGlassBlock(
                    accent: const Color(0xFF5AC8FA),
                    width: 136,
                    padding: const EdgeInsets.all(12),
                    child: _scheduleSummaryText(
                      '$workoutCount',
                      'sessions',
                      dark: true,
                    ),
                  ),
                  _coachGlassBlock(
                    accent: const Color(0xFFFFD166),
                    width: 136,
                    padding: const EdgeInsets.all(12),
                    child: _scheduleSummaryText(
                      '$keySessionCount',
                      'key focus',
                      dark: true,
                    ),
                  ),
                  _coachGlassBlock(
                    accent: const Color(0xFFFF7A45),
                    width: 136,
                    padding: const EdgeInsets.all(12),
                    child: _scheduleSummaryText(
                      '$restDays',
                      'recovery days',
                      dark: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...currentWeek.days.map(
          (day) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              _strainColor(day.strain),
                              Color.alphaBlend(
                                _strainColor(
                                  day.strain,
                                ).withValues(alpha: 0.16),
                                Colors.white,
                              ),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: _strainColor(
                                day.strain,
                              ).withValues(alpha: 0.22),
                              blurRadius: 18,
                              offset: const Offset(0, 9),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _TrainingPlanScreenState._dfDayTwoDigit.format(
                                day.date,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              _TrainingPlanScreenState._dfWeekday.format(
                                day.date,
                              ),
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              day.title,
                              style: const TextStyle(
                                color: Color(0xFF061525),
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              day.subtitle,
                              style: const TextStyle(
                                color: Color(0xFF42626C),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _miniTag(day.strain.displayName),
                    ],
                  ),
                  if (day.workouts.isEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Complete rest. Keep the day psychologically easy too.'
                          .tr(),
                      style: const TextStyle(
                        color: Color(0xFF42626C),
                        height: 1.4,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    ...day.workouts.map(
                      (workout) => _buildWorkoutCard(day, workout),
                    ),
                  ],
                  if (day.checkpoints.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Execution checkpoints'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF06364D),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...day.checkpoints.map(
                      (checkpoint) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Icon(
                                Icons.check_circle_outline,
                                size: 16,
                                color: AppTheme.accessibleCyan,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                checkpoint.tr(),
                                style: const TextStyle(
                                  color: Color(0xFF315866),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkoutCard(CoachDayPlan dayPlan, CoachWorkout workout) {
    final color = _trainingColor(workout.type);
    final syncedWorkout = _findSyncedWorkout(dayPlan.date, workout);
    final targetRange = _workoutTargetRange(workout);
    final sections = _workoutStructureSections(workout);
    final slot = CoachWorkoutSlot(
      partOfDay:
          dayPlan.slots
              .where((item) => identical(item.workout, workout))
              .firstOrNull
              ?.partOfDay ??
          CoachDayPart.afternoon,
      workout: workout,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            Color.alphaBlend(
              color.withValues(alpha: 0.10),
              const Color(0xFFEAFBFF),
            ),
            const Color(0xFFFFF5DE),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.30)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.13),
            blurRadius: 22,
            offset: const Offset(0, 11),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.85),
            blurRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sessionHeaderPanel(slot: slot, color: color, compact: false),
          if (targetRange != null) ...[
            const SizedBox(height: 12),
            _targetRangeCard(
              label: 'Target range',
              value: targetRange,
              color: color,
            ),
          ],
          const SizedBox(height: 12),
          _sessionBreakdownCard(
            sections: sections,
            color: color,
            objective: workout.objective,
            cue: workout.executionCue,
            fueling: workout.fueling,
            fallback: workout.fallback,
            compact: false,
          ),
          if (syncedWorkout != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _statusTag(syncedWorkout),
                OutlinedButton.icon(
                  onPressed: () => _openWorkoutReview(
                    plannedWorkout: syncedWorkout,
                    defaultDuration: workout.duration,
                    defaultDistance: workout.distanceKm,
                  ),
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: Text(
                    syncedWorkout.review == null ? 'Log review' : 'Edit review',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF06364D),
                    backgroundColor: Colors.white.withValues(alpha: 0.78),
                    side: BorderSide(
                      color: AppTheme.accentBorderColor(
                        color,
                        surface: Colors.white,
                      ),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ).withFocusRingSide(),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _scheduleSummaryText(String value, String label, {bool dark = false}) {
    final valueColor = dark ? const Color(0xFF061525) : Colors.white;
    final labelColor = dark
        ? const Color(0xFF42626C)
        : Colors.white.withValues(alpha: 0.70);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value.tr(),
          style: TextStyle(
            color: valueColor,
            fontSize: 21,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label.tr(),
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildKnowledge(CoachPlanBlueprint coachPlan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Coach notes'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        ...coachPlan.knowledgeNotes.map(
          (note) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _surface(
              color: const Color(0xFFFFFBF3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    note.body,
                    style: const TextStyle(
                      color: Color(0xFF42626C),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCoachDebriefSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Coach debrief'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        ..._coachDebrief.map(
          (note) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _surface(
              color: const Color(0xFFFFFBF3),
              child: Text(
                note,
                style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRaceStrategySection() {
    final strategy = _raceStrategy;
    if (strategy == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Race strategy'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        _surface(
          color: const Color(0xFFFFFBF3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strategy.eventLabel,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  _miniTag('Race room'),
                ],
              ),
              if (strategy.eventMeta != null) ...[
                const SizedBox(height: 8),
                Text(
                  strategy.eventMeta!,
                  style: const TextStyle(
                    color: Color(0xFF6C6559),
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                strategy.pacingHeadline,
                style: const TextStyle(
                  color: Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strategy.outcomeBand,
                style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
              ),
              const SizedBox(height: 14),
              Text(
                'Split cues'.tr(),
                style: TextStyle(
                  color: Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ...strategy.splitCues.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    '• $item',
                    style: const TextStyle(
                      color: Color(0xFF315866),
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Checklist'.tr(),
                style: TextStyle(
                  color: Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ...strategy.checklist.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    '• $item',
                    style: const TextStyle(
                      color: Color(0xFF315866),
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              if (strategy.seasonContext.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Season context'.tr(),
                  style: TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                ...strategy.seasonContext.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text(
                      '• $item',
                      style: const TextStyle(
                        color: Color(0xFF315866),
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSeasonRoadmapSection() {
    final roadmap = _seasonRoadmap;
    if (roadmap == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Season roadmap'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        _surface(
          color: const Color(0xFFFFFBF3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                roadmap.headline,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),
              ...roadmap.seasonPrinciples.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    '• $item',
                    style: const TextStyle(
                      color: Color(0xFF315866),
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ...roadmap.items.map(
                (item) => Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE6E0D4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                color: Color(0xFF06364D),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          _miniTag(item.timing),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.subtitle,
                        style: const TextStyle(
                          color: Color(0xFF6C6559),
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.phaseIntent,
                        style: const TextStyle(
                          color: Color(0xFF315866),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMicroLessons() {
    if (_microLessons.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Coach lessons'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        ..._microLessons.map(
          (lesson) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _surface(
              color: const Color(0xFFFFFBF3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lesson.body,
                    style: const TextStyle(
                      color: Color(0xFF42626C),
                      height: 1.42,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _coachGlassBlock({
    required Widget child,
    Color accent = const Color(0xFF00A7C2),
    EdgeInsets padding = const EdgeInsets.all(14),
    double radius = 19,
    double? width,
  }) {
    return Container(
      width: width,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            Color.alphaBlend(
              accent.withValues(alpha: 0.08),
              const Color(0xFFEAFBFF),
            ),
            const Color(0xFFFFF5DE),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.13),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.85),
            blurRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _surface({required Widget child, Color color = Colors.white}) {
    final isDark =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark;
    final liftTint = isDark
        ? const Color(0xFF0B1224)
        : Color.alphaBlend(
            const Color(0xFF74F7FF).withValues(alpha: 0.045),
            color,
          );
    final accent = isDark ? const Color(0xFF67E8F9) : const Color(0xFF00A7C2);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            liftTint,
            Color.alphaBlend(
              const Color(0xFFFF7A45).withValues(alpha: isDark ? 0.08 : 0.045),
              color,
            ),
            if (!isDark)
              Color.alphaBlend(
                const Color(0xFF5AC8FA).withValues(alpha: 0.040),
                color,
              ),
          ],
          stops: isDark ? null : const [0, 0.58, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.22)
              : const Color(0xFF6EE7F9).withValues(alpha: 0.36),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5AC8FA).withValues(alpha: 0.13),
            blurRadius: 34,
            offset: const Offset(-10, -7),
          ),
          BoxShadow(
            color: const Color(0xFF13091F).withValues(alpha: 0.28),
            blurRadius: 44,
            offset: const Offset(0, 22),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: isDark ? 0.08 : 0.78),
            blurRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _CoachSurfacePainter(accent: accent, isDark: isDark),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: isDark
                ? child
                : Theme(
                    data: _lightCardTheme(context),
                    child: DefaultTextStyle(
                      style: const TextStyle(color: Color(0xFF07111E)),
                      child: child,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _connectedMetric(String label, String value, String detail) {
    return Theme(
      data: _lightCardTheme(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFEAFBFF), Color(0xFFFFF2D6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: Color(0xFFBCECF5)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0EA5E9).withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF42626C),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                color: Color(0xFF07111E),
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              style: const TextStyle(
                color: Color(0xFF42626C),
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: Color(0xFF06364D),
        ),
      ),
    );
  }

  Widget _stepperCard({
    required String title,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFE9FBFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Color(0xFFBDEAF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00A7C2).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF06364D),
            ),
          ),
          const SizedBox(height: 10),
          AccessibleStepperScope(
            label: title,
            valueText: '$value',
            decreasedValueText: value > min ? '${value - 1}' : null,
            increasedValueText: value < max ? '${value + 1}' : null,
            onDecrease: value > min ? () => onChanged(value - 1) : null,
            onIncrease: value < max ? () => onChanged(value + 1) : null,
            child: Row(
              children: [
                _stepperButton(
                  Icons.remove,
                  'Decrease {label}'.trWith({'label': title.tr()}),
                  value > min ? () => onChanged(value - 1) : null,
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      '$value',
                      style: const TextStyle(
                        color: Color(0xFF07111E),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                _stepperButton(
                  Icons.add,
                  'Increase {label}'.trWith({'label': title.tr()}),
                  value < max ? () => onChanged(value + 1) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepperButton(IconData icon, String label, VoidCallback? onTap) {
    return Semantics(
      container: true,
      button: true,
      // Null at the min/max bound, where the button renders greyed out.
      enabled: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticService.selection();
                onTap();
              },
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: onTap == null
                  ? [
                      Colors.white.withValues(alpha: 0.55),
                      const Color(0xFFE2E8F0),
                    ]
                  : const [Color(0xFFFFFFFF), Color(0xFFFFD166)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBDEAF5)),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFF06364D)),
        ),
      ),
    );
  }

  Widget _blueprintSection({
    required String title,
    required String subtitle,
    required Widget child,
    IconData? icon,
  }) {
    final bool isExpanded = _expandedBlueprintSections.contains(title);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.96),
            const Color(0xFFE9FBFF).withValues(alpha: 0.90),
            const Color(0xFFFFF2D6).withValues(alpha: 0.64),
          ],
          stops: const [0, 0.58, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFBDEAF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00A7C2).withValues(alpha: 0.10),
            blurRadius: 22,
            offset: const Offset(-5, -3),
          ),
          BoxShadow(
            color: const Color(0xFF2D123E).withValues(alpha: 0.10),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CyraFocusableTap(
            behavior: HitTestBehavior.opaque,
            expanded: isExpanded,
            onTap: () {
              HapticService.selection();
              _setPlanState(() {
                if (isExpanded) {
                  _expandedBlueprintSections.remove(title);
                } else {
                  _expandedBlueprintSections.add(title);
                }
              });
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF07111E), Color(0xFF5AC8FA)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFF5AC8FA,
                          ).withValues(alpha: 0.18),
                          blurRadius: 14,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFF07111E),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xFF46606A),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: const Color(0xFF06364D),
                  size: 26,
                ),
              ],
            ),
          ),
          if (isExpanded) ...[const SizedBox(height: 18), child],
        ],
      ),
    );
  }

  Widget _summaryPill(String label, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 7),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectionCard({
    required String label,
    required String subtitle,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return Theme(
      data: _lightCardTheme(context),
      child: CyraFocusableTap(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticService.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 156,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: selected
                  ? [
                      accent.withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.94),
                      const Color(0xFFFFF2D6).withValues(alpha: 0.62),
                    ]
                  : const [Color(0xFFFFFFFF), Color(0xFFE9FBFF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(21),
            border: Border.all(
              color: selected ? accent : const Color(0xFFBDEAF5),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: (selected ? accent : const Color(0xFF00A7C2)).withValues(
                  alpha: selected ? 0.18 : 0.08,
                ),
                blurRadius: selected ? 20 : 12,
                offset: Offset(0, selected ? 10 : 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: selected
                        ? [accent, const Color(0xFF07111E)]
                        : const [Color(0xFFFFFFFF), Color(0xFFE9FBFF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.16)),
                ),
                child: Icon(
                  icon ?? Icons.check_circle_outline,
                  color: selected ? Colors.white : accent,
                  size: 18,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF07111E)
                      : const Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF46606A),
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniSelectorGroup<T>({
    required String title,
    required T value,
    required List<T> values,
    required Color accent,
    required String Function(T item) labelBuilder,
    required ValueChanged<T> onSelected,
  }) {
    return Theme(
      data: _lightCardTheme(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFE9FBFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: Color(0xFFBDEAF5)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00A7C2).withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF06364D),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: values
                  .map(
                    (item) => ChoiceChip(
                      label: Text(labelBuilder(item)),
                      selected: value == item,
                      onSelected: (_) {
                        HapticService.selection();
                        onSelected(item);
                      },
                      selectedColor: accent,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: value == item ? accent : const Color(0xFFBDEAF5),
                      ),
                      labelStyle: TextStyle(
                        color: value == item
                            ? Colors.white
                            : const Color(0xFF06364D),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricSliderCard({
    required String title,
    required String valueLabel,
    String Function(double)? valueFormatter,
    required String helper,
    required double value,
    required double min,
    required double max,
    required Color accent,
    required ValueChanged<double> onChanged,
    ValueChanged<double>? onChangeEnd,
    bool compact = false,
  }) {
    return _ScopedMetricSliderCard(
      title: title,
      valueLabel: valueLabel,
      valueFormatter: valueFormatter,
      helper: helper,
      value: value,
      min: min,
      max: max,
      accent: accent,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
      compact: compact,
    );
  }

  Widget _capacityStat({
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      width: 108,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.14),
            Colors.white.withValues(alpha: 0.94),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF46606A),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _availabilityRow({
    required WeekDay day,
    required CoachDayAvailability availability,
    required ValueChanged<CoachDayPart> onToggle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: availability.sessionCount == 0
              ? const [Color(0xFFFFFFFF), Color(0xFFF1F5F9)]
              : [
                  const Color(0xFFFFFFFF),
                  const Color(0xFFE9FBFF),
                  const Color(0xFFFFF2D6).withValues(alpha: 0.80),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: availability.sessionCount == 0
              ? const Color(0xFFE2E8F0)
              : const Color(0xFFBDEAF5),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF00A7C2,
            ).withValues(alpha: availability.sessionCount == 0 ? 0.04 : 0.09),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: availability.sessionCount == 0
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFF5AC8FA).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  day.fullName.substring(0, 2).toUpperCase(),
                  style: TextStyle(
                    color: availability.sessionCount == 0
                        ? const Color(0xFF64748B)
                        : const Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      day.fullName,
                      style: const TextStyle(
                        color: Color(0xFF06364D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      availability.sessionCount == 0
                          ? 'Rest day or no workout'.tr(context)
                          : 'Coach can schedule {count} sessions here'.trWith({
                              'count': availability.sessionCount,
                            }, context),
                      style: const TextStyle(
                        color: Color(0xFF46606A),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFBDEAF5)),
                ),
                child: Text(
                  availability.sessionCount == 0
                      ? 'Rest day'.tr()
                      : '${availability.sessionCount} session${availability.sessionCount == 1 ? '' : 's'}',
                  style: const TextStyle(
                    color: Color(0xFF46606A),
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: CoachDayPart.values
                .map(
                  (part) => FilterChip(
                    label: Text(part.displayName),
                    selected: availability.parts.contains(part),
                    onSelected: (_) {
                      HapticService.selection();
                      onToggle(part);
                    },
                    selectedColor: const Color(0xFF06364D),
                    labelStyle: TextStyle(
                      color: availability.parts.contains(part)
                          ? Colors.white
                          : const Color(0xFF06364D),
                      fontWeight: FontWeight.w700,
                    ),
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: availability.parts.contains(part)
                          ? const Color(0xFF06364D)
                          : const Color(0xFFBDEAF5),
                    ),
                    avatar: Icon(
                      switch (part) {
                        CoachDayPart.morning => Icons.wb_sunny_outlined,
                        CoachDayPart.midday => Icons.light_mode_outlined,
                        CoachDayPart.afternoon => Icons.timelapse_outlined,
                        CoachDayPart.evening => Icons.nightlight_round,
                      },
                      size: 16,
                      color: availability.parts.contains(part)
                          ? Colors.white
                          : const Color(0xFF06364D),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  List<CoachTargetEvent> _sortedTargetEvents(CoachAthleteProfile profile) {
    final events = [...profile.targetEvents];
    events.sort((a, b) {
      if (a.isPriority != b.isPriority) {
        return a.isPriority ? -1 : 1;
      }
      if (a.tier != b.tier) {
        return a.tier.index.compareTo(b.tier.index);
      }
      return a.date.compareTo(b.date);
    });
    return events;
  }

  CoachTargetEvent? _primaryTargetEvent(CoachAthleteProfile profile) {
    final today = DateTime.now();
    final future = _sortedTargetEvents(profile).where(
      (event) => !DateTime(
        event.date.year,
        event.date.month,
        event.date.day,
      ).isBefore(DateTime(today.year, today.month, today.day)),
    );
    if (future.isNotEmpty) return future.first;
    final sorted = _sortedTargetEvents(profile);
    if (sorted.isNotEmpty) return sorted.first;
    if (profile.targetDate != null) {
      return CoachTargetEvent(
        name: profile.targetEventName ?? profile.goal.displayName,
        date: profile.targetDate!,
      );
    }
    return null;
  }

  void _saveTargetEvents(
    CoachAthleteProfile profile,
    List<CoachTargetEvent> events,
  ) {
    final sorted = [...events]
      ..sort((a, b) {
        if (a.isPriority != b.isPriority) return a.isPriority ? -1 : 1;
        return a.date.compareTo(b.date);
      });
    final primary = sorted.isEmpty ? null : sorted.first;
    _updateProfile(
      profile.copyWith(
        targetEvents: sorted,
        targetDate: primary?.date,
        targetEventName: primary?.name,
        clearTargetDate: primary == null,
        clearTargetEventName: primary == null,
      ),
    );
  }

  Future<void> _showTargetEventEditor(
    CoachAthleteProfile profile, {
    CoachTargetEvent? existing,
    int? index,
  }) async {
    final initialDate =
        existing?.date ??
        _primaryTargetEvent(profile)?.date ??
        DateTime.now().add(const Duration(days: 84));
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) return;

    final controller = TextEditingController(
      text: existing?.name ?? profile.goal.displayName,
    );
    final disciplineController = TextEditingController(
      text: existing?.disciplineLabel ?? profile.goal.displayName,
    );
    final notesController = TextEditingController(text: existing?.notes ?? '');
    var isPriority = existing?.isPriority ?? true;
    var tier = existing?.tier ?? CoachEventTier.a;
    var venue = existing?.venue ?? CoachEventVenue.outdoor;
    var surface = existing?.surface ?? CoachEventSurface.track;
    double travelDaysBefore = (existing?.travelDaysBefore ?? 0).toDouble();

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(
            existing == null
                ? 'Add target event'.tr()
                : 'Edit target event'.tr(),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  labelText: 'Event name'.tr(),
                  hintText: 'Prague 800 m'.tr(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: disciplineController,
                decoration: InputDecoration(
                  labelText: 'Discipline'.tr(),
                  hintText: '800 m / 1500 m / Half Marathon'.tr(),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: isPriority,
                title: Text('Priority race'.tr()),
                subtitle: Text(
                  'Coach uses priority to pick the main taper and race-week focus.'
                      .tr(context),
                ),
                onChanged: (value) {
                  HapticService.selection();
                  setDialogState(() => isPriority = value);
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: CoachEventTier.values.map((eventTier) {
                  final selected = tier == eventTier;
                  return ChoiceChip(
                    label: Text(eventTier.displayName),
                    selected: selected,
                    onSelected: (_) {
                      HapticService.selection();
                      setDialogState(() => tier = eventTier);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<CoachEventVenue>(
                      initialValue: venue,
                      decoration: InputDecoration(labelText: 'Venue'.tr()),
                      items: CoachEventVenue.values
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value.displayName),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        HapticService.selection();
                        setDialogState(() => venue = value);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<CoachEventSurface>(
                      initialValue: surface,
                      decoration: InputDecoration(labelText: 'Surface'.tr()),
                      items: CoachEventSurface.values
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value.displayName),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        HapticService.selection();
                        setDialogState(() => surface = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Travel days before race: {days}'.trWith({
                      'days': travelDaysBefore.round(),
                    }),
                    style: const TextStyle(
                      color: Color(0xFF06364D),
                      fontWeight: FontWeight.w700,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Semantics(
                    label: 'Travel days before race',
                    child: Slider(
                      semanticFormatterCallback: (double v) => '${v.round()} d',
                      value: travelDaysBefore,
                      min: 0,
                      max: 3,
                      divisions: 3,
                      onChanged: (value) {
                        HapticService.selection();
                        setDialogState(() => travelDaysBefore = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Coach note'.tr(),
                  hintText:
                      'Indoor track, tactical heat, rolling course, travel the day before...'
                          .tr(),
                ),
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogCtx) => AlertDialog(
                      scrollable: true,
                      title: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text('Delete race event?'.tr(dialogCtx)),
                      ),
                      content: Text(existing.name),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(false),
                          child: Text('Cancel'.tr(dialogCtx)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(true),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFFF3B30),
                          ),
                          child: Text('Delete'.tr(dialogCtx)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  HapticService.heavy();
                  final next = [...profile.targetEvents];
                  if (index != null && index >= 0 && index < next.length) {
                    next.removeAt(index);
                    _saveTargetEvents(profile, next);
                  }
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text('Delete'.tr()),
              ),
            TextButton(
              onPressed: () {
                HapticService.selection();
                Navigator.pop(context);
              },
              child: Text('Cancel'.tr()),
            ),
            FilledButton(
              onPressed: () {
                HapticService.success();
                final next = [...profile.targetEvents];
                final event = CoachTargetEvent(
                  name: controller.text.trim().isEmpty
                      ? profile.goal.displayName
                      : controller.text.trim(),
                  date: picked,
                  isPriority: isPriority,
                  tier: tier,
                  disciplineLabel: disciplineController.text.trim().isEmpty
                      ? profile.goal.displayName
                      : disciplineController.text.trim(),
                  notes: notesController.text.trim().isEmpty
                      ? null
                      : notesController.text.trim(),
                  venue: venue,
                  surface: surface,
                  travelDaysBefore: travelDaysBefore.round(),
                );
                if (index != null && index >= 0 && index < next.length) {
                  next[index] = event;
                } else {
                  next.add(event);
                }
                _saveTargetEvents(profile, next);
                Navigator.pop(context);
              },
              child: Text('Save'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleFocus(CoachAthleteProfile profile, CoachFocusArea focus) {
    final next = List<CoachFocusArea>.from(profile.focusAreas);
    if (next.contains(focus)) {
      if (next.length == 1) return;
      next.remove(focus);
    } else {
      next.add(focus);
    }
    _updateProfile(profile.copyWith(focusAreas: next));
  }

  int _weeklySessionTarget(CoachAthleteProfile profile) {
    return profile.weeklyAvailability.fold<int>(
      0,
      (sum, day) => sum + day.sessionCount,
    );
  }

  CoachDayAvailability _availabilityForProfile(
    CoachAthleteProfile profile,
    WeekDay day,
  ) {
    return profile.weeklyAvailability.firstWhere(
      (entry) => entry.day == day,
      orElse: () => CoachDayAvailability(day: day, parts: const []),
    );
  }

  void _toggleAvailabilityPart(
    CoachAthleteProfile profile,
    WeekDay day,
    CoachDayPart part,
  ) {
    final current = _availabilityForProfile(profile, day);
    final nextParts = List<CoachDayPart>.from(current.parts);
    if (nextParts.contains(part)) {
      nextParts.remove(part);
    } else {
      nextParts.add(part);
      nextParts.sort((a, b) => a.index.compareTo(b.index));
    }
    final nextAvailability = WeekDay.values
        .map(
          (weekDay) => weekDay == day
              ? current.copyWith(parts: nextParts)
              : _availabilityForProfile(profile, weekDay),
        )
        .toList();
    _updateProfile(profile.copyWith(weeklyAvailability: nextAvailability));
  }

  List<CoachGoal> _goalsFor(CoachDiscipline discipline) {
    switch (discipline) {
      case CoachDiscipline.running:
        return const [
          CoachGoal.consistency,
          CoachGoal.specialist400m,
          CoachGoal.specialist800m,
          CoachGoal.specialist1500m,
          CoachGoal.specialist3000m,
          CoachGoal.first5k,
          CoachGoal.faster5k,
          CoachGoal.faster10k,
          CoachGoal.halfMarathon,
          CoachGoal.marathon,
          CoachGoal.ultra,
          CoachGoal.returnToSport,
        ];
      case CoachDiscipline.cycling:
        return const [
          CoachGoal.consistency,
          CoachGoal.bikeBase,
          CoachGoal.granFondo,
          CoachGoal.climbingBlock,
          CoachGoal.returnToSport,
        ];
      case CoachDiscipline.hybrid:
        return const [
          CoachGoal.consistency,
          CoachGoal.halfMarathon,
          CoachGoal.marathon,
          CoachGoal.duathlon,
          CoachGoal.bikeBase,
          CoachGoal.returnToSport,
        ];
    }
  }

  Widget _miniTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFE9FBFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Color(0xFFC8EEF7)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00A7C2).withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF13363B),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  String? _workoutTargetRange(CoachWorkout workout) {
    final match = RegExp(
      r'Target roughly (.+?) when the session calls for (?:pace|power)\.',
      caseSensitive: false,
    ).firstMatch(workout.structure);
    return match?.group(1)?.trim();
  }

  String _workoutStructureWithoutTarget(CoachWorkout workout) {
    return workout.structure
        .replaceAll(
          RegExp(
            r'\s*Target roughly .+? when the session calls for (?:pace|power)\.',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }

  Widget _targetRangeCard({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.92),
            color.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withValues(alpha: 0.20), Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.tune_rounded, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF6B6558),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<MapEntry<String, String>> _workoutStructureSections(
    CoachWorkout workout,
  ) {
    final cleaned = _workoutStructureWithoutTarget(workout);
    final matches = RegExp(
      r'(Warm-up|Main set|Cool-down|Coach notes):\s*',
      caseSensitive: false,
    ).allMatches(cleaned).toList();
    if (matches.isEmpty) {
      return [MapEntry('Structure', cleaned)];
    }

    final sections = <MapEntry<String, String>>[];
    for (var i = 0; i < matches.length; i++) {
      final match = matches[i];
      final rawLabel = match.group(1) ?? 'Structure';
      final start = match.end;
      final end = i + 1 < matches.length
          ? matches[i + 1].start
          : cleaned.length;
      final body = cleaned.substring(start, end).trim();
      if (body.isEmpty) continue;
      final label = switch (rawLabel.toLowerCase()) {
        'warm-up' => 'Warm-up',
        'main set' => 'Main set',
        'cool-down' => 'Cool-down',
        'coach notes' => 'Coach notes',
        _ => 'Structure',
      };
      sections.add(MapEntry(label, body));
    }
    return sections.isEmpty ? [MapEntry('Structure', cleaned)] : sections;
  }

  Widget _sessionBreakdownCard({
    required List<MapEntry<String, String>> sections,
    required Color color,
    String? objective,
    String? cue,
    String? fueling,
    String? fallback,
    bool compact = false,
  }) {
    final detailItems = <Widget>[
      if (objective != null && objective.isNotEmpty)
        _sectionBadgeBlock(
          icon: Icons.flag_rounded,
          label: 'Main job',
          value: objective,
          accent: color,
          compact: compact,
        ),
      ...sections.map(
        (section) => _sectionBadgeBlock(
          icon: _sectionIcon(section.key),
          label: section.key,
          value: section.value,
          accent: color,
          compact: compact,
        ),
      ),
      if (cue != null && cue.isNotEmpty)
        _sectionBadgeBlock(
          icon: Icons.psychology_alt_rounded,
          label: 'Coach cue',
          value: cue,
          accent: color,
          compact: compact,
        ),
      if (fueling != null && fueling.isNotEmpty)
        _sectionBadgeBlock(
          icon: Icons.bolt_rounded,
          label: 'Fueling',
          value: fueling,
          accent: color,
          compact: compact,
        ),
      if (fallback != null && fallback.isNotEmpty)
        _sectionBadgeBlock(
          icon: Icons.alt_route_rounded,
          label: 'Fallback',
          value: fallback,
          accent: color,
          compact: compact,
        ),
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(compact ? 16 : 18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: compact ? 10 : 12,
            runSpacing: compact ? 10 : 12,
            children: detailItems,
          ),
        ],
      ),
    );
  }

  Widget _sessionHeaderPanel({
    required CoachWorkoutSlot slot,
    required Color color,
    required bool compact,
  }) {
    final workout = slot.workout;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 14 : 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: compact ? 0.18 : 0.22),
            Colors.white.withValues(alpha: compact ? 0.94 : 0.92),
            const Color(0xFFFFF4DA).withValues(alpha: 0.60),
          ],
          stops: const [0, 0.58, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(compact ? 18 : 22),
        border: Border.all(color: color.withValues(alpha: 0.20)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.10),
            blurRadius: compact ? 14 : 18,
            offset: Offset(0, compact ? 7 : 9),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: compact ? 42 : 48,
            height: compact ? 42 : 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.26),
                  Colors.white.withValues(alpha: 0.88),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(compact ? 14 : 16),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              _workoutTypeIcon(workout.type),
              color: color,
              size: compact ? 20 : 22,
            ),
          ),
          SizedBox(width: compact ? 10 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _headerPill(
                      slot.partOfDay.displayName,
                      bg: color,
                      fg: Colors.white,
                    ),
                    _headerPill(
                      workout.sport,
                      bg: Colors.white.withValues(alpha: 0.80),
                      fg: const Color(0xFF365046),
                    ),
                    if (workout.isKeySession)
                      _headerPill(
                        'Key session'.tr(),
                        bg: const Color(0xFFF4A261).withValues(alpha: 0.24),
                        fg: const Color(0xFF7C5535),
                      ),
                  ],
                ),
                SizedBox(height: compact ? 10 : 12),
                Text(
                  workout.title,
                  style: TextStyle(
                    color: const Color(0xFF06364D),
                    fontWeight: FontWeight.w900,
                    fontSize: compact ? 15.5 : 17,
                    letterSpacing: -0.35,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: compact ? 8 : 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _sessionStatChip(
                      icon: Icons.schedule_rounded,
                      label: _durationLabel(workout.duration),
                    ),
                    _sessionStatChip(
                      icon: Icons.speed_rounded,
                      label: workout.intensityLabel,
                    ),
                    if (workout.distanceKm != null)
                      _sessionStatChip(
                        icon: Icons.route_rounded,
                        label: UnitPreferencesService.instance.formatDistance(
                          workout.distanceKm!,
                          decimals: 1,
                        ),
                      ),
                    _sessionStatChip(
                      icon: Icons.stacked_line_chart_rounded,
                      label: workout.strain.displayName,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerPill(String label, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: bg.withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 11),
      ),
    );
  }

  Widget _sessionStatChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDDF6FA)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF365046)),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF06364D),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  IconData _workoutTypeIcon(TrainingType type) {
    switch (type) {
      case TrainingType.easyRun:
        return Icons.directions_run_rounded;
      case TrainingType.tempoRun:
        return Icons.timelapse_rounded;
      case TrainingType.intervals:
        return Icons.bolt_rounded;
      case TrainingType.longRun:
        return Icons.landscape_rounded;
      case TrainingType.recovery:
        return Icons.spa_rounded;
      case TrainingType.race:
        return Icons.emoji_events_rounded;
      case TrainingType.strength:
        return Icons.fitness_center_rounded;
      case TrainingType.crossTraining:
        return Icons.sync_alt_rounded;
      case TrainingType.rest:
        return Icons.bedtime_rounded;
    }
  }

  Widget _sectionBadgeBlock({
    required IconData icon,
    required String label,
    required String value,
    required Color accent,
    required bool compact,
  }) {
    return Container(
      constraints: BoxConstraints(
        minWidth: compact ? 180 : 220,
        maxWidth: compact ? 320 : 420,
      ),
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.88),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(compact ? 14 : 16),
        border: Border.all(color: accent.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: compact ? 14 : 16, color: accent),
              SizedBox(width: compact ? 6 : 8),
              Text(
                label,
                style: TextStyle(
                  color: const Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                  fontSize: compact ? 11.5 : 12,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 8),
          Text(
            value,
            style: TextStyle(
              color: const Color(0xFF315866),
              fontSize: compact ? 12.5 : 13,
              height: 1.42,
            ),
          ),
        ],
      ),
    );
  }

  IconData _sectionIcon(String label) {
    switch (label.toLowerCase()) {
      case 'warm-up':
        return Icons.local_fire_department_rounded;
      case 'main set':
        return Icons.playlist_play_rounded;
      case 'cool-down':
        return Icons.spa_rounded;
      case 'coach notes':
        return Icons.sticky_note_2_rounded;
      default:
        return Icons.notes_rounded;
    }
  }

  String _durationLabel(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours == 0) return '${duration.inMinutes} min';
    if (minutes == 0) return '${hours}h';
    return '${hours}h ${minutes}m';
  }

  String _formatPace(double seconds) {
    return UnitPreferencesService.instance.formatPaceSecondsPerKm(seconds);
  }

  Color _trainingColor(TrainingType type) {
    switch (type) {
      case TrainingType.rest:
      case TrainingType.recovery:
        return const Color(0xFF8D99AE);
      case TrainingType.easyRun:
        return const Color(0xFF2A9D8F);
      case TrainingType.tempoRun:
        return const Color(0xFFF4A261);
      case TrainingType.intervals:
        return const Color(0xFFE76F51);
      case TrainingType.longRun:
        return const Color(0xFF457B9D);
      case TrainingType.race:
        return const Color(0xFFD62828);
      case TrainingType.strength:
        return const Color(0xFF6D597A);
      case TrainingType.crossTraining:
        return const Color(0xFF264653);
    }
  }

  Color _bucketAccent(int index) {
    const palette = [
      Color(0xFF06364D),
      Color(0xFF7C5535),
      Color(0xFF00A7C2),
      Color(0xFFE76F51),
      Color(0xFF3D405B),
      Color(0xFF7A5C61),
      Color(0xFF4D6C8C),
      Color(0xFFFF7A45),
      Color(0xFF386641),
      Color(0xFF6D597A),
    ];
    return palette[index % palette.length];
  }

  Color _recommendationColor(CoachRecommendationAction action) {
    switch (action) {
      case CoachRecommendationAction.execute:
        return const Color(0xFF00A7C2);
      case CoachRecommendationAction.reduce:
        return const Color(0xFFFF7A45);
      case CoachRecommendationAction.swap:
        return const Color(0xFFE76F51);
      case CoachRecommendationAction.recover:
        return const Color(0xFF7A5C61);
    }
  }

  Color _riskColor(String severity) {
    switch (severity) {
      case 'High':
        return const Color(0xFFE76F51);
      case 'Medium':
        return const Color(0xFFFF7A45);
      case 'Low':
        return const Color(0xFF4D6C8C);
      default:
        return const Color(0xFF42626C);
    }
  }

  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String? _nonEmpty(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Color _strainColor(CoachStrain strain) {
    switch (strain) {
      case CoachStrain.off:
        return const Color(0xFF9C968A);
      case CoachStrain.low:
        return const Color(0xFF2A9D8F);
      case CoachStrain.moderate:
        return const Color(0xFFF4A261);
      case CoachStrain.high:
        return const Color(0xFFE76F51);
      case CoachStrain.peak:
        return const Color(0xFFD62828);
    }
  }

  Color _phaseColor(CoachPhase phase) {
    switch (phase) {
      case CoachPhase.reset:
        return const Color(0xFF6D6875);
      case CoachPhase.base:
        return const Color(0xFF2A9D8F);
      case CoachPhase.build:
        return const Color(0xFFF4A261);
      case CoachPhase.peak:
        return const Color(0xFFE76F51);
      case CoachPhase.taper:
        return const Color(0xFF457B9D);
      case CoachPhase.race:
        return const Color(0xFFD62828);
      case CoachPhase.transition:
        return const Color(0xFF8D99AE);
    }
  }
}

class _ScopedMetricSliderCard extends StatefulWidget {
  const _ScopedMetricSliderCard({
    required this.title,
    required this.valueLabel,
    this.valueFormatter,
    required this.helper,
    required this.value,
    required this.min,
    required this.max,
    required this.accent,
    required this.onChanged,
    this.onChangeEnd,
    this.compact = false,
  });

  final String title;
  final String valueLabel;
  final String Function(double)? valueFormatter;
  final String helper;
  final double value;
  final double min;
  final double max;
  final Color accent;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final bool compact;

  @override
  State<_ScopedMetricSliderCard> createState() =>
      _ScopedMetricSliderCardState();
}

class _ScopedMetricSliderCardState extends State<_ScopedMetricSliderCard> {
  double? _dragValue;

  @override
  void didUpdateWidget(covariant _ScopedMetricSliderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _dragValue = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentValue = (_dragValue ?? widget.value).clamp(
      widget.min,
      widget.max,
    );
    final label = _dragValue != null && widget.valueFormatter != null
        ? widget.valueFormatter!(currentValue)
        : widget.valueLabel;

    return Theme(
      data: _lightCardTheme(context),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(widget.compact ? 14 : 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.96),
              widget.accent.withValues(alpha: 0.08),
              const Color(0xFFE9FBFF).withValues(alpha: 0.82),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: widget.accent.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: widget.accent.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF07111E),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: widget.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: widget.accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              widget.helper,
              style: const TextStyle(
                color: Color(0xFF46606A),
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: widget.accent,
                thumbColor: widget.accent,
                inactiveTrackColor: widget.accent.withValues(alpha: 0.16),
                overlayColor: WidgetStateColor.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return AppTheme.focusRingColor.withValues(alpha: 0.24);
                  }
                  return widget.accent.withValues(alpha: 0.12);
                }),
                trackHeight: 4,
              ),
              child: Semantics(
                label: 'Training target slider',
                child: Slider(
                  semanticFormatterCallback: (double v) =>
                      v == v.roundToDouble()
                      ? '${v.round()}'
                      : v.toStringAsFixed(1),
                  value: currentValue,
                  min: widget.min,
                  max: widget.max,
                  onChanged: (val) {
                    HapticService.selection();
                    setState(() => _dragValue = val);
                    widget.onChanged(val);
                  },
                  onChangeEnd: (val) {
                    setState(() => _dragValue = null);
                    widget.onChangeEnd?.call(val);
                  },
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  widget.min.toStringAsFixed(widget.min % 1 == 0 ? 0 : 1),
                  style: const TextStyle(
                    color: Color(0xFF6B7F8A),
                    fontSize: 11.5,
                  ),
                ),
                const Spacer(),
                Text(
                  widget.max.toStringAsFixed(widget.max % 1 == 0 ? 0 : 1),
                  style: const TextStyle(
                    color: Color(0xFF6B7F8A),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

ThemeData _lightCardTheme(BuildContext context) {
  final ambient = Theme.of(context);
  return ambient.brightness == Brightness.light ? ambient : AppTheme.getTheme();
}
