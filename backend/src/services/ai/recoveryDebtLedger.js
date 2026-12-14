/**
 * Recovery Debt Ledger Service
 *
 * Tracks cumulative training stress relative to recovery capacity.
 * Renders an active ledger of deficit points and suggests intervention repayments.
 */

class RecoveryDebtLedger {
  /**
   * Calculate cumulative recovery debt
   * @param {Object} data - Input metrics
   * @returns {Object} Recovery debt analysis
   */
  static calculateDebt(data = {}) {
    const {
      recentAcuteLoad = 350, // Chronic Training Load (ATL)
      chronicLoad = 280, // Chronic Training Load (CTL)
      averageSleepQuality = 75,
      completedInterventions = [],
      missedSleepMinutes = 0,
    } = data;

    // 1. Compute training strain ratio (ACWR - Acute to Chronic Workload Ratio)
    const acwr = chronicLoad > 0 ? recentAcuteLoad / chronicLoad : 1.0;

    // 2. Base strain debt from ACWR
    let strainDebt = 0;
    if (acwr > 1.5) {
      strainDebt = (acwr - 1.5) * 80; // Severe overload
    } else if (acwr > 1.3) {
      strainDebt = (acwr - 1.3) * 40; // Moderate overloading zone
    }

    // 3. Sleep Debt (1 point per 15 mins of missed sleep target of 8 hours)
    const sleepDebt = Math.max(0, missedSleepMinutes / 15);

    // 4. Cumulative Gross Debt
    let grossDebt = strainDebt + sleepDebt;

    // 5. Repayments (from completed interventions)
    let totalRepaid = 0;
    const repaymentLog = [];

    completedInterventions.forEach((item) => {
      let value = 0;
      switch (item.type) {
        case 'sauna':
          value = 8;
          break;
        case 'breathing_session':
          value = 5;
          break;
        case 'dynamic_mobility':
          value = 6;
          break;
        case 'sleep_extension':
          value = 12;
          break;
        case 'active_recovery_run':
          value = 10;
          break;
        default:
          value = 2;
      }
      totalRepaid += value;
      repaymentLog.push({ intervention: item.type, repaidPoints: value });
    });

    const netDebt = Math.max(0, grossDebt - totalRepaid);

    // 6. Formulate prioritized intervention queue to repay the remaining debt
    const interventionQueue = [];
    if (netDebt > 0) {
      if (sleepDebt > 5) {
        interventionQueue.push({
          type: 'sleep_extension',
          priority: 'high',
          impact: 12,
          description:
            'Sleep extension: Add 60-90 minutes of sleep tonight to offset autonomic deficit.',
        });
      }
      if (strainDebt > 10) {
        interventionQueue.push({
          type: 'active_recovery_run',
          priority: 'high',
          impact: 10,
          description:
            'Active recovery run: Perform a 30-min Zone 1 run to flush lactate and promote capillary flow.',
        });
        interventionQueue.push({
          type: 'sauna',
          priority: 'medium',
          impact: 8,
          description:
            'Sauna therapy: 15-20 mins moderate heat to stimulate heat shock proteins and plasma volume.',
        });
      }

      // Fallback defaults
      if (interventionQueue.length < 2) {
        interventionQueue.push({
          type: 'dynamic_mobility',
          priority: 'low',
          impact: 6,
          description: 'Dynamic mobility: 15 mins targeting hip flexors and thoracic spine.',
        });
        interventionQueue.push({
          type: 'breathing_session',
          priority: 'low',
          impact: 5,
          description:
            'Coherent breathing: 10 mins box breathing at 5.5s cycles to activate parasympathetic system.',
        });
      }
    }

    return {
      acwr: Math.round(acwr * 100) / 100,
      debtMetrics: {
        strainDebt: Math.round(strainDebt),
        sleepDebt: Math.round(sleepDebt),
        grossDebt: Math.round(grossDebt),
        totalRepaid: Math.round(totalRepaid),
        netDebt: Math.round(netDebt),
      },
      status: netDebt > 30 ? 'CRITICAL_DEFICIT' : netDebt > 15 ? 'DEBT_ACCUMULATED' : 'BALANCED',
      repaymentLog,
      interventionQueue,
    };
  }
}

module.exports = RecoveryDebtLedger;
