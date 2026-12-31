import 'package:flutter/material.dart';
import '../../../localization/app_strings.dart';
import 'package:flutter/semantics.dart';

import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import '../../../models/shop_browsing.dart';
import '../../../theme/app_motion.dart';
import 'shop_cards.dart';
import '../../cyra/cyra_focusable_tap.dart';
import '../../cyra/cyra_selector_group.dart';
import '../../../theme/app_theme.dart';

// ── Pulty obchodu ────────────────────────────────────────────────────────────
class SectionRail extends StatelessWidget {
  const SectionRail({
    super.key,
    required this.activeIndex,
    required this.onSelect,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      label: 'Section navigation',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              for (var i = 0; i < kShopSections.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                CyraFocusableTap(
                  semanticLabel: kShopSections[i].label,
                  selected: i == activeIndex,
                  excludeSemantics: true,
                  onTap: () => onSelect(i),
                  child: AnimatedContainer(
                    duration: AppMotion.fast,
                    curve: AppMotion.standard,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: i == activeIndex
                          ? LinearGradient(
                              colors: [
                                ShopTokens.cyan.withValues(alpha: 0.28),
                                ShopTokens.cyan.withValues(alpha: 0.08),
                              ],
                            )
                          : null,
                      color: i == activeIndex
                          ? null
                          : Colors.white.withValues(alpha: 0.04),
                      border: Border.all(
                        color: i == activeIndex
                            ? ShopTokens.cyan
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          kShopSections[i].icon,
                          size: 15,
                          color: i == activeIndex
                              ? ShopTokens.cyan
                              : ShopTokens.sub,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          kShopSections[i].label,
                          style: TextStyle(
                            color: i == activeIndex
                                ? ShopTokens.cyan
                                : ShopTokens.sub,
                            fontSize: 12.5,
                            fontWeight: i == activeIndex
                                ? FontWeight.w800
                                : FontWeight.w600,
                            letterSpacing: 0.3,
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
    );
  }
}

// ── Hledání, řazení, rychlé filtry ───────────────────────────────────────────
class ShopToolbar extends StatelessWidget {
  const ShopToolbar({
    super.key,
    required this.controller,
    required this.sort,
    required this.onSortChanged,
    required this.onlyAffordable,
    required this.onAffordableToggled,
    required this.onlyOwned,
    required this.onOwnedToggled,
    required this.onlyWishlist,
    required this.onWishlistToggled,
    required this.categories,
    required this.activeCategory,
    required this.onCategorySelected,
    required this.resultCount,
  });

  final TextEditingController controller;
  final ShopSort sort;
  final ValueChanged<ShopSort> onSortChanged;
  final bool onlyAffordable, onlyOwned, onlyWishlist;
  final ValueChanged<bool> onAffordableToggled,
      onOwnedToggled,
      onWishlistToggled;
  final List<String> categories;
  final String? activeCategory;
  final ValueChanged<String?> onCategorySelected;
  final int resultCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: TextField(
                    controller: controller,
                    style: const TextStyle(
                      color: ShopTokens.text,
                      fontSize: 13,
                    ),
                    cursorColor: ShopTokens.cyan,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: 'Search in {count}'
                          .tr(context)
                          .replaceAll('{count}', piecesLocative(resultCount)),
                      labelStyle: const TextStyle(
                        color: ShopTokens.sub,
                        fontSize: 12,
                      ),
                      hintText: 'Search in {count}…'
                          .tr(context)
                          .replaceAll('{count}', piecesLocative(resultCount)),
                      hintStyle: const TextStyle(
                        color: ShopTokens.sub,
                        fontSize: 13,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: ShopTokens.sub,
                        size: 18,
                      ),
                      suffixIcon: controller.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search'.tr(context),
                              icon: const Icon(
                                Icons.close,
                                color: ShopTokens.sub,
                                size: 16,
                              ),
                              onPressed: () => controller.clear(),
                            ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppTheme.controlBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppTheme.controlBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: ShopTokens.cyan),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SortButton(sort: sort, onChanged: onSortChanged),
            ],
          ),
        ),
        Semantics(
          liveRegion: true,
          container: true,
          label: '{n} item|{n} items|{n} items'.trPlural(resultCount, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              _Chip(
                label: 'Affordable'.tr(context),
                icon: Icons.savings_outlined,
                active: onlyAffordable,
                isBooleanToggle: true,
                onTap: () => onAffordableToggled(!onlyAffordable),
              ),
              const SizedBox(width: 8),
              _Chip(
                label: 'Owned'.tr(context),
                icon: Icons.inventory_2_outlined,
                active: onlyOwned,
                isBooleanToggle: true,
                onTap: () => onOwnedToggled(!onlyOwned),
              ),
              const SizedBox(width: 8),
              _Chip(
                label: 'Watching'.tr(context),
                icon: Icons.bookmark_border,
                active: onlyWishlist,
                isBooleanToggle: true,
                onTap: () => onWishlistToggled(!onlyWishlist),
              ),
              if (categories.length > 1) ...[
                const SizedBox(width: 8),
                _VerticalDivider(),
                const SizedBox(width: 8),
                CyraSelectorGroup.radio(
                  semanticLabel: 'Equipment category'.tr(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Chip(
                        label: 'All'.tr(context),
                        active: activeCategory == null,
                        onTap: () => onCategorySelected(null),
                      ),
                      for (final category in categories) ...[
                        const SizedBox(width: 8),
                        _Chip(
                          label: categoryLabel(category),
                          active: activeCategory == category,
                          onTap: () => onCategorySelected(category),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    margin: const EdgeInsets.symmetric(vertical: 7),
    color: Colors.white.withValues(alpha: 0.09),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.isBooleanToggle = false,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;
  final bool isBooleanToggle;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      semanticLabel: label,
      selected: isBooleanToggle ? null : active,
      toggled: isBooleanToggle ? active : null,
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.micro,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          color: active
              ? ShopTokens.cyan.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.04),
          border: Border.all(
            color: active
                ? ShopTokens.cyan.withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 12,
                color: active ? ShopTokens.cyan : ShopTokens.sub,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: active ? ShopTokens.cyan : ShopTokens.sub,
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onChanged});

  final ShopSort sort;
  final ValueChanged<ShopSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ShopSort>(
      onSelected: onChanged,
      color: const Color(0xFF0D1420),
      tooltip: 'Sort'.tr(context),
      itemBuilder: (context) => [
        for (final entry in kSortLabel.entries)
          PopupMenuItem(
            value: entry.key,
            child: Row(
              children: [
                Icon(
                  entry.key == sort
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 15,
                  color: entry.key == sort ? ShopTokens.cyan : ShopTokens.sub,
                ),
                const SizedBox(width: 10),
                Text(
                  entry.value,
                  style: TextStyle(
                    color: entry.key == sort
                        ? ShopTokens.cyan
                        : ShopTokens.text,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.white.withValues(alpha: 0.05),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            const Icon(Icons.swap_vert, size: 16, color: ShopTokens.cyan),
            const SizedBox(width: 6),
            Text(
              kSortLabel[sort]!,
              style: const TextStyle(
                color: ShopTokens.text,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Nadpis sekce v gridu ─────────────────────────────────────────────────────
class ShopSectionHeading extends StatelessWidget {
  const ShopSectionHeading({
    super.key,
    required this.title,
    this.caption,
    this.accent,
  });

  final String title;
  final String? caption;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final colour = accent ?? ShopTokens.cyan;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(width: 3, height: 22, color: colour),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ShopTokens.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: ShopTokens.sub, fontSize: 11),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Prázdný výsledek ─────────────────────────────────────────────────────────
class ShopEmptyState extends StatelessWidget {
  const ShopEmptyState({super.key, required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          const Icon(Icons.search_off, size: 42, color: ShopTokens.grey),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nothing matches this filter'.tr(context),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: ShopTokens.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Try another section, clear filters, or search differently.'
                      .tr(context),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: ShopTokens.sub,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.refresh, size: 16, color: ShopTokens.cyan),
            label: Text(
              'Clear filters'.tr(context),
              style: const TextStyle(color: ShopTokens.cyan),
            ),
          ),
        ],
      ),
    );
  }
}
