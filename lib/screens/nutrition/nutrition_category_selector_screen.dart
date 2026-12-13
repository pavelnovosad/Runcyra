import 'package:flutter/material.dart';

import '../../models/nutrition_models.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import 'add_food_screen.dart';
import 'barcode_scanner_screen.dart';
import 'custom_food_screen.dart';
import 'recipe_builder_screen.dart';
import 'recipe_hub_screen.dart';

class NutritionCategorySelectorScreen extends StatelessWidget {
  final DateTime selectedDate;
  final MealType? preSelectedMeal;

  const NutritionCategorySelectorScreen({
    super.key,
    required this.selectedDate,
    this.preSelectedMeal,
  });

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      variant: AppBackgroundVariant.nutrition,
      hueShift: 0.12,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Záznam výživy',
            eyebrow: 'VÝBĚR KATEGORIE & NÁSTROJE',
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  tooltip: 'Zavřít',
                  icon: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              40 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildQuickToolsRow(context),
                const SizedBox(height: 24),
                CyraSectionHeader(
                  title: 'HLAVNÍ KATEGORIE',
                  trailing: CyraBadge(
                    label: '${NutritionCategory.values.length}',
                    variant: CyraBadgeVariant.subtle,
                  ),
                ),
                const SizedBox(height: 12),
                ...NutritionCategory.values.indexed.map(
                  (entry) => AppStaggeredEntrance(
                    index: entry.$1,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildCategoryCard(context, entry.$2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                CyraSectionHeader(title: 'RECEPTY & KUCHAŘKA'),
                const SizedBox(height: 12),
                _buildCookbookCard(context),
                const SizedBox(height: 12),
                _buildRecipeBuilderCard(context),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickToolsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildToolItem(
            icon: Icons.qr_code_scanner_rounded,
            label: 'Čtečka kódů',
            accent: const Color(0xFF34D399),
            onTap: () async {
              final food = await Navigator.push<Food?>(
                context,
                MaterialPageRoute(
                  builder: (_) => const BarcodeScannerScreen(
                    category: NutritionCategory.meal,
                  ),
                ),
              );
              if (food == null || !context.mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddFoodScreen(
                    initialFood: food,
                    initialMealType: preSelectedMeal,
                    selectedDate: selectedDate,
                    category: food.category,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildToolItem(
            icon: Icons.add_circle_outline_rounded,
            label: 'Vlastní položka',
            accent: const Color(0xFF38BDF8),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CustomFoodScreen(
                    category: preSelectedMeal == null
                        ? NutritionCategory.meal
                        : NutritionCategory.meal,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildToolItem(
            icon: Icons.menu_book_rounded,
            label: 'Kuchařka',
            accent: const Color(0xFFFF9F0A),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RecipeHubScreen(selectedDate: selectedDate),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildToolItem({
    required IconData icon,
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF131722).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.7,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(BuildContext context, NutritionCategory category) {
    final gradient = category.gradient;
    final accent = gradient.first;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => AddFoodScreen(
                selectedDate: selectedDate,
                initialMealType: preSelectedMeal ?? MealType.breakfast,
                category: category,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131722).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: accent.withValues(alpha: 0.14),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.30),
                    width: 0.8,
                  ),
                ),
                child: Icon(category.icon, color: accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      category == NutritionCategory.meal
                          ? 'Snídaně, obědy, večeře, svačiny & kompletní jídla'
                          : category == NutritionCategory.drink
                          ? 'Voda, izotonické nápoje, koktejly & hydratace'
                          : 'Proteiny, kreatin, vitamíny & elektrolyty',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.35),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCookbookCard(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => RecipeHubScreen(selectedDate: selectedDate),
            ),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131722).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFFF9F0A).withValues(alpha: 0.20),
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
                  border: Border.all(
                    color: const Color(0xFFFF9F0A).withValues(alpha: 0.30),
                    width: 0.8,
                  ),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Color(0xFFFF9F0A),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fitness Kuchařka',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Prozkoumej hotové recepty s makry a bleskovým zápisem.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.35),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecipeBuilderCard(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  const RecipeBuilderScreen(category: NutritionCategory.meal),
            ),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF131722).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.14),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.30),
                    width: 0.8,
                  ),
                ),
                child: const Icon(
                  Icons.blender_rounded,
                  color: Color(0xFF38BDF8),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sestavit vlastní recept',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Kombinuj suroviny a vytvoř si vlastní nutriční šablonu.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.35),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
