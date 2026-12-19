/**
 * Nutrition Repository
 */

const BaseRepository = require('../../core/database/BaseRepository');

class NutritionRepository extends BaseRepository {
  constructor() {
    super('nutrition_logs');
  }

  async logNutrition(userId, data) {
    const { date, mealType, calories, carbs, protein, fat, fiber, sodium, hydration, mealTime } =
      data;
    const sql = `
      INSERT INTO nutrition_logs (user_id, date, meal_type, calories, carbs, protein, fat, fiber, sodium, hydration, meal_time)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
      ON CONFLICT (user_id, date, meal_type)
      DO UPDATE SET
        calories = EXCLUDED.calories,
        carbs = EXCLUDED.carbs,
        protein = EXCLUDED.protein,
        fat = EXCLUDED.fat,
        fiber = EXCLUDED.fiber,
        sodium = EXCLUDED.sodium,
        hydration = EXCLUDED.hydration,
        meal_time = EXCLUDED.meal_time,
        updated_at = NOW()
      RETURNING id, user_id, date, meal_type, calories, carbs, protein, fat, fiber, sodium, hydration, meal_time, created_at, updated_at
    `;
    const result = await this.query('LogNutritionEntry', sql, [
      userId,
      date,
      mealType,
      calories,
      carbs,
      protein,
      fat,
      fiber,
      sodium,
      hydration,
      mealTime,
    ]);
    return result.rows[0];
  }

  async getDailySummary(userId, date) {
    const sql = `
      SELECT
        COALESCE(SUM(calories), 0) as total_calories,
        COALESCE(SUM(carbs), 0) as total_carbs,
        COALESCE(SUM(protein), 0) as total_protein,
        COALESCE(SUM(fat), 0) as total_fat,
        COALESCE(SUM(hydration), 0) as total_hydration,
        COUNT(*) as meal_count
      FROM nutrition_logs
      WHERE user_id = $1 AND date = $2
    `;
    const result = await this.query('GetDailyNutritionSummary', sql, [userId, date]);
    return (
      result.rows[0] || {
        total_calories: 0,
        total_carbs: 0,
        total_protein: 0,
        total_fat: 0,
        total_hydration: 0,
        meal_count: 0,
      }
    );
  }

  async insertAnalysis(userId, date, analysis) {
    const sql = `
      INSERT INTO nutrition_analysis (
        user_id, date, calorie_balance, calorie_needs, calorie_deficit,
        macro_balance, hydration_status, nutrition_score,
        under_fueling_risk, feedback, recommendations, warnings
      )
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
      ON CONFLICT (user_id, date)
      DO UPDATE SET
        calorie_balance = EXCLUDED.calorie_balance,
        calorie_needs = EXCLUDED.calorie_needs,
        calorie_deficit = EXCLUDED.calorie_deficit,
        macro_balance = EXCLUDED.macro_balance,
        hydration_status = EXCLUDED.hydration_status,
        nutrition_score = EXCLUDED.nutrition_score,
        under_fueling_risk = EXCLUDED.under_fueling_risk,
        feedback = EXCLUDED.feedback,
        recommendations = EXCLUDED.recommendations,
        warnings = EXCLUDED.warnings
      RETURNING id, user_id, date, calorie_balance, calorie_needs, calorie_deficit,
                macro_balance, hydration_status, nutrition_score, under_fueling_risk,
                feedback, recommendations, warnings, created_at
    `;
    const result = await this.query('InsertNutritionAnalysis', sql, [
      userId,
      date,
      analysis.calorieBalance.deficit,
      analysis.calorieBalance.needs,
      analysis.calorieBalance.deficit,
      analysis.macroAnalysis.overallStatus,
      analysis.hydrationAnalysis.status,
      analysis.feedback.overallScore,
      analysis.underFuelingIndicators.riskLevel,
      JSON.stringify(analysis.feedback.feedback),
      JSON.stringify(analysis.recommendations),
      JSON.stringify(analysis.warnings),
    ]);
    return result.rows[0];
  }

  async getNutritionHistory(userId, days) {
    const safeDays = Math.min(Math.max(parseInt(days, 10) || 14, 1), 365);
    // Parameterized interval multiplier logic avoiding unescaped string interpolation
    const sql = `
      SELECT id, user_id, date, calorie_balance, calorie_needs, calorie_deficit,
             macro_balance, hydration_status, nutrition_score, under_fueling_risk,
             feedback, recommendations, warnings, created_at
      FROM nutrition_analysis
      WHERE user_id = $1 AND date >= NOW() - INTERVAL '1 day' * $2
      ORDER BY date DESC
      LIMIT 365
    `;
    const result = await this.query('GetNutritionHistory', sql, [userId, safeDays]);
    return result.rows;
  }
}

module.exports = new NutritionRepository();
