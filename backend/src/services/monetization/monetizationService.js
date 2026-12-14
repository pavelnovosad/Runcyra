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
   * Generate Stripe checkout session data
   * @param {Object} params - Subscription parameters
   * @returns {Object} Stripe-ready data
   */
  static generateCheckoutData(params) {
    const { tierId, billingCycle, userId, successUrl, cancelUrl } = params;
    const price = this.getPrice(tierId, billingCycle);
    const tier = this.getTier(tierId);

    return {
      mode: 'subscription',
      customerId: null, // Would be set from Stripe
      clientReferenceId: userId,
      lineItems: [
        {
          price_data: {
            currency: 'usd',
            recurring: {
              interval: billingCycle === 'annual' ? 'year' : 'month',
            },
            product_data: {
              name: `${tier.name} Plan`,
              description: tier.features.slice(0, 3).join(', '),
            },
            unit_amount: Math.round(price.totalBilled * 100),
          },
          quantity: 1,
        },
      ],
      success_url: successUrl || 'https://app.example.com/success',
      cancel_url: cancelUrl || 'https://app.example.com/cancel',
      metadata: {
        tier: tierId,
        billingCycle,
        userId,
      },
    };
  }

  /**
   * Calculate prorated refund for early cancellation
   * @param {Date} startDate - Subscription start date
   * @param {Date} cancelDate - Cancellation date
   * @param {number} priceMonthly - Monthly price
   * @returns {Object} Refund calculation
   */
  static calculateProration(startDate, cancelDate, priceMonthly) {
    const daysUsed = Math.floor(
      (cancelDate.getTime() - startDate.getTime()) / (1000 * 60 * 60 * 24)
    );
    const daysInPeriod = 30;
    const percentUsed = daysUsed / daysInPeriod;

    const amountCharged = priceMonthly;
    const refundAmount = priceMonthly * (1 - percentUsed);

    return {
      daysUsed,
      percentUsed: Math.round(percentUsed * 100),
      amountCharged: amountCharged.toFixed(2),
      refundAmount: refundAmount.toFixed(2),
      nextBillingDate: null,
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

  /**
   * Track feature usage for billing
   * @param {Object} usageData - Usage metrics
   * @returns {Object} Usage summary
   */
  static trackUsage(usageData) {
    const { userId, tierId, featuresUsed } = usageData;

    return {
      userId,
      tierId,
      period: 'current_month',
      tracked: new Date().toISOString(),
      featureUsage: featuresUsed.map((f) => ({
        feature: f,
        count: 1,
        lastUsed: new Date().toISOString(),
      })),
      billingEligible: tierId === 'elite',
      quotaUsed: this.calculateQuotaUsage(featuresUsed, tierId),
    };
  }

  static calculateQuotaUsage(featuresUsed, tierId) {
    // Simple tracking - in production would be more detailed
    return {
      activities: featuresUsed.includes('activity') ? 1 : 0,
      predictions: featuresUsed.includes('prediction') ? 1 : 0,
      aiInsights: featuresUsed.includes('ai_coach') ? 1 : 0,
    };
  }
}

module.exports = MonetizationService;
