/**
 * SaaS Monetization System
 *
 * Subscription tiers, billing, usage tracking, Stripe-ready structure
 */

class MonetizationService {
  // Subscription tier definitions
  static tiers = {
    free: {
      id: 'free',
      name: 'Free',
      price: 0,
      interval: 'monthly',
      features: [
        'Basic activity tracking',
        'Limited analytics (7-day history)',
        'Single sport type',
        'Basic leaderboard',
        'Standard Strava sync',
      ],
      limits: {
        activitiesPerMonth: 20,
        historyDays: 30,
        racesPerYear: 2,
        trainingPlans: 1,
        aiInsights: false,
        advancedAnalytics: false,
        webhookSync: false,
      },
    },
    pro: {
      id: 'pro',
      name: 'Pro',
      price: 9.99,
      interval: 'monthly',
      annualPrice: 79.99,
      features: [
        'Unlimited activity tracking',
        'Full analytics history',
        'All sport types',
        'AI coaching insights',
        'Performance predictions',
        'Training plan generator',
        'Advanced leaderboard',
        'Priority Strava sync',
      ],
      limits: {
        activitiesPerMonth: -1, // unlimited
        historyDays: -1,
        racesPerYear: 10,
        trainingPlans: 5,
        aiInsights: true,
        advancedAnalytics: true,
        webhookSync: true,
      },
    },
    elite: {
      id: 'elite',
      name: 'Elite',
      price: 19.99,
      interval: 'monthly',
      annualPrice: 159.99,
      features: [
        'Everything in Pro',
        'Injury risk AI',
        'Race planning suite',
        'Advanced personalization',
        'Global benchmarking',
        'Social competition',
        'Priority support',
        'Early feature access',
      ],
      limits: {
        activitiesPerMonth: -1,
        historyDays: -1,
        racesPerYear: -1,
        trainingPlans: -1,
        aiInsights: true,
        advancedAnalytics: true,
        webhookSync: true,
        injuryPrediction: true,
        raceStrategy: true,
        globalRankings: true,
      },
    },
  };

  /**
   * Get tier by ID
   * @param {string} tierId - Tier identifier
   * @returns {Object} Tier details
   */
  static getTier(tierId) {
    return this.tiers[tierId] || this.tiers.free;
  }

  /**
   * Check if user has access to feature
   * @param {string} tierId - User's subscription tier
   * @param {string} feature - Feature to check
   * @returns {Object} Access info
   */
  static checkFeatureAccess(tierId, feature) {
    const tier = this.getTier(tierId);

    const featureMap = {
      ai_coaching: ['pro', 'elite'],
      advanced_analytics: ['pro', 'elite'],
      injury_prediction: ['elite'],
      race_strategy: ['elite'],
      unlimited_activities: ['pro', 'elite'],
      global_rankings: ['elite'],
      training_plans: ['pro', 'elite'],
      custom_plans: ['elite'],
    };

    const allowedTiers = featureMap[feature] || ['free', 'pro', 'elite'];
    const hasAccess = allowedTiers.includes(tierId);

    return {
      hasAccess,
      currentTier: tierId,
      requiredTier: allowedTiers[0],
      upgradeRequired: !hasAccess,
      featureName: this.formatFeatureName(feature),
    };
  }

  static formatFeatureName(feature) {
    return feature
      .split('_')
      .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
      .join(' ');
  }

  /**
   * Check usage limits
   * @param {Object} usage - Current usage
   * @param {string} tierId - User's tier
   * @returns {Object} Usage status
   */
  static checkUsageLimits(usage, tierId) {
    const tier = this.getTier(tierId);
    const limits = tier.limits;
    const status = [];

    if (limits.activitiesPerMonth > 0 && usage.activitiesThisMonth > limits.activitiesPerMonth) {
      status.push({
        limit: 'activities_per_month',
        used: usage.activitiesThisMonth,
        limit_value: limits.activitiesPerMonth,
        exceeded: true,
        resetDate: this.getNextMonthReset(),
      });
    }

    return {
      withinLimits: status.filter((s) => s.exceeded).length === 0,
      exceededLimits: status.filter((s) => s.exceeded),
      warningLimits: status.filter((s) => !s.exceeded && s.used > s.limit_value * 0.8),
      tier: tierId,
      upgradeMessage: status.some((s) => s.exceeded)
        ? `Upgrade to ${tierId === 'free' ? 'Pro' : 'Elite'} for unlimited access`
        : null,
    };
  }

  static getNextMonthReset() {
    const now = new Date();
    const nextMonth = new Date(now.getFullYear(), now.getMonth() + 1, 1);
    return nextMonth.toISOString();
  }

  /**
   * Calculate subscription price with billing cycle
   * @param {string} tierId - Tier ID
   * @param {string} billingCycle - 'monthly' or 'annual'
   * @returns {Object} Price details
   */
  static getPrice(tierId, billingCycle = 'monthly') {
    const tier = this.getTier(tierId);

    if (billingCycle === 'annual' && tier.annualPrice) {
      const monthlyEquivalent = tier.annualPrice / 12;
      return {
        tier: tierId,
        billingCycle,
        pricePerMonth: monthlyEquivalent.toFixed(2),
        totalBilled: tier.annualPrice,
        savings: (tier.price * 12 - tier.annualPrice).toFixed(2),
        savingsPercent: Math.round(
          ((tier.price * 12 - tier.annualPrice) / (tier.price * 12)) * 100
        ),
      };
    }

    return {
      tier: tierId,
      billingCycle,
      pricePerMonth: tier.price,
      totalBilled: tier.price,
      savings: null,
      savingsPercent: null,
    };
  }

  /**
   * Get available upgrades from current tier
   * @param {string} currentTierId - Current tier
   * @returns {Array} Available upgrades
   */
  static getAvailableUpgrades(currentTierId) {
    const order = ['free', 'pro', 'elite'];
    const currentIndex = order.indexOf(currentTierId);

    return order.slice(currentIndex + 1).map((tierId) => {
      const tier = this.getTier(tierId);
      return {
        tierId,
        name: tier.name,
        monthlyPrice: tier.price,
        annualPrice: tier.annualPrice,
        featuresGained: this.getNewFeatures(currentTierId, tierId),
        priceDifference: tier.price,
      };
    });
  }

  static getNewFeatures(fromTierId, toTierId) {
    const fromTier = this.getTier(fromTierId);
    const toTier = this.getTier(toTierId);

    return toTier.features.filter((f) => !fromTier.features.includes(f));
  }
}

module.exports = MonetizationService;
