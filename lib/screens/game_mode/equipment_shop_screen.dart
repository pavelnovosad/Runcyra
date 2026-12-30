import 'dart:async';
import '../../widgets/cyra/accessible_draggable_sheet.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../theme/app_theme.dart';
import '../../localization/czech_plurals.dart';
import '../../models/equipment_catalog.dart';
import '../../models/shop_browsing.dart';
import '../../services/haptic_service.dart';
import '../../services/game_mode/shop_controller.dart';
import '../../services/game_mode/shop_preferences.dart';
import '../../theme/app_motion.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/common/feedback_history_sheet.dart';
import '../../widgets/game_mode/shop/shop_cards.dart';
import '../../widgets/game_mode/shop/shop_header.dart';
import '../../widgets/game_mode/shop/shop_loadout_sheet.dart';
import '../../widgets/game_mode/shop/shop_navigation.dart';
import '../../widgets/game_mode/shop/shop_panels.dart';
import '../../widgets/game_mode/shop/shop_reveal.dart';
import 'shop_dialogs.dart';
import 'shop_featured_section.dart';

/// Obchod a arzenál atleta.
///
/// Herní stav drží [ShopController]; obrazovka řeší jen to, co je vidět —
/// který pult je otevřený, jak je nabídka srovnaná a co se právě ukazuje.
/// Katalog i šatník žijí v [kEquipmentCatalog]; šatníková část se generuje
/// z `blender_athlete/kit_catalog.py`.
class EquipmentShopScreen extends StatefulWidget {
  const EquipmentShopScreen({
    super.key,
    this.initialCoins = 0,
    this.initialPrestige = 0,
    this.equippedIds = const {},
  });

  final int initialCoins;
  final int initialPrestige;
  final Set<String> equippedIds;

  @override
  State<EquipmentShopScreen> createState() => _EquipmentShopScreenState();
}

class _EquipmentShopScreenState extends State<EquipmentShopScreen>
    with SingleTickerProviderStateMixin {
  static const double _wideBreakpoint = 900;

  late final ShopController _shop;

  // ── Stav pohledu (co vidí oko, ne co má atlet) ─────────────────────────────
  int _sectionIndex = 0;
  String? _categoryFilter;
  ShopSort _sort = ShopSort.recommended;
  bool _onlyAffordable = false;
  bool _onlyOwned = false;
  bool _onlyWishlist = false;
  String? _selectedItemId;

  /// Hráč už si sám vybral pult nebo řazení — načtené hodnoty ho pak nesmí
  /// přehodit zpátky, až doběhne čtení preferencí.
  bool _userChoseView = false;

  final TextEditingController _search = TextEditingController();
  Timer? _searchDebounceTimer;
  String _debouncedQuery = '';
  List<EquipItem>? _cachedFilteredItems;
  late final AnimationController _sheenCtrl;
  OverlayEntry? _revealEntry;

  @override
  void initState() {
    super.initState();
    _shop = ShopController(
      coins: widget.initialCoins,
      prestige: widget.initialPrestige,
      equippedIds: widget.equippedIds,
    )..start();
    _shop.addListener(_invalidateFilterCache);
    _shop.bridgeError.addListener(_onBridgeError);
    _sheenCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    _search.addListener(_onSearchChanged);
    unawaited(_restoreViewPreferences());
  }

  void _invalidateFilterCache() {
    _cachedFilteredItems = null;
  }

  void _onSearchChanged() {
    _searchDebounceTimer?.cancel();
    final trimmed = _search.text.trim();
    if (trimmed.isEmpty) {
      if (_debouncedQuery.isEmpty) return;
      setState(() {
        _debouncedQuery = '';
        _cachedFilteredItems = null;
      });
      return;
    }
    _searchDebounceTimer = Timer(const Duration(milliseconds: 160), () {
      if (!mounted || _debouncedQuery == trimmed) return;
      setState(() {
        _debouncedQuery = trimmed;
        _cachedFilteredItems = null;
      });
    });
  }

  bool _sheenPlayed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Odlesk vzácných kusů je čistá ozdoba — proběhne jen jednou (<=5 s,
    // WCAG 2.2 G11) a ustálí se na hodnotě 0.35.
    if (AppMotion.shouldPauseContinuous(context)) {
      _sheenCtrl.stop(canceled: false);
      _sheenCtrl.value = 0.35;
      _sheenPlayed = true;
    } else if (!_sheenPlayed && !_sheenCtrl.isAnimating) {
      _sheenPlayed = true;
      _sheenCtrl.forward(from: 0.0).then((_) {
        if (mounted && !_sheenCtrl.isAnimating) {
          _sheenCtrl.value = 0.35;
        }
      });
    }
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _search.removeListener(_onSearchChanged);
    _shop.removeListener(_invalidateFilterCache);
    _shop.bridgeError.removeListener(_onBridgeError);
    _shop.dispose();
    _revealEntry
      ?..remove()
      ..dispose();
    _sheenCtrl.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onBridgeError() {
    final error = _shop.bridgeError.value;
    if (error == null || error.isEmpty) return;
    _toast(error, isError: true);
    _shop.bridgeError.value = null;
  }

  /// Poslední pult a řazení přežijí zavření obchodu.
  Future<void> _restoreViewPreferences() async {
    final sectionFuture = ShopPreferences.loadSection();
    final sortFuture = ShopPreferences.loadSort();
    final section = await sectionFuture;
    final sortName = await sortFuture;
    if (!mounted || _userChoseView) return;
    setState(() {
      if (section >= 0 && section < kShopSections.length) {
        _sectionIndex = section;
      }
      _sort = ShopSort.values.firstWhere(
        (s) => s.name == sortName,
        orElse: () => _sort,
      );
      _cachedFilteredItems = null;
    });
  }

  // ── Nabídka ────────────────────────────────────────────────────────────────
  List<String> get _sectionCategories =>
      kShopSections[_sectionIndex].categories;

  List<EquipItem> get _filtered {
    final cached = _cachedFilteredItems;
    if (cached != null) return cached;

    final items = filterCatalog(
      categories: _categoryFilter != null
          ? <String>[_categoryFilter!]
          : _sectionCategories,
      foldedQuery: foldForSearch(_debouncedQuery),
      matchesToggles: (item) {
        if (_onlyOwned && !_shop.isOwned(item)) return false;
        if (_onlyWishlist && !_shop.isWishlisted(item)) return false;
        if (_onlyAffordable) {
          final state = _shop.stateOf(item);
          if (state == ItemState.locked || state == ItemState.unaffordable) {
            return false;
          }
        }
        return true;
      },
    );

    final sorted = sortCatalog(
      items,
      sort: _sort,
      focus: _shop.focus,
      priceOf: _shop.finalCost,
      stateOf: _shop.stateOf,
      upgradeDelta: _shop.upgradeDelta,
      isDeal: _shop.isDeal,
    );
    _cachedFilteredItems = sorted;
    return sorted;
  }

  /// Prestiž se v češtině skloňuje jinak než mince: 1 prestiž, 3 prestiže,
  /// 5 prestiží.
  static String _prestigeWord(int count) {
    if (count == 1) return 'prestiž';
    if (count >= 2 && count <= 4) return 'prestiže';
    return 'prestiží';
  }

  // ── Akce ───────────────────────────────────────────────────────────────────
  /// Jediné místo, kde se výsledek akce překlápí do toho, co hráč uvidí.
  void _handle(ShopOutcome outcome, {HapticKind haptic = HapticKind.light}) {
    switch (haptic) {
      case HapticKind.light:
        HapticService.light();
      case HapticKind.medium:
        HapticService.medium();
      case HapticKind.heavy:
        HapticService.heavy();
      case HapticKind.selection:
        HapticService.selection();
      case HapticKind.none:
        break;
    }

    final revealed = outcome.revealed;
    if (revealed != null) {
      _playReveal(
        revealed,
        title: outcome.revealTitle,
        mannequinIds: outcome.revealTitle == null
            ? null
            : Set<String>.of(_shop.equippedIds),
      );
    }
    final message = outcome.message;
    if (message != null) _toast(message, isError: outcome.failed);
  }

  Future<void> _confirmPurchase(EquipItem item) async {
    final cost = _shop.finalCost(item);
    if (_shop.coins < cost) return;

    final confirmed = await confirmPurchaseDialog(
      context,
      item: item,
      finalCost: cost,
      coins: _shop.coins,
      isDeal: _shop.isDeal(item),
      dealDiscount: _shop.dailyDealDiscount,
    );
    if (confirmed != true || !mounted) return;
    _handle(_shop.purchase(item), haptic: HapticKind.medium);
  }

  Future<void> _confirmBundle(SetBundle bundle) async {
    if (_shop.coins < bundle.bundlePrice) {
      _toast(
        'Missing {coins} for bundle {name}'.trWith({
          'coins': coinsWord(bundle.bundlePrice - _shop.coins),
          'name': bundle.set.name,
        }),
      );
      return;
    }

    final confirmed = await confirmBundleDialog(context, bundle: bundle);
    if (confirmed != true || !mounted) return;
    _handle(_shop.purchaseBundle(bundle), haptic: HapticKind.heavy);
  }

  void _playReveal(EquipItem item, {String? title, Set<String>? mannequinIds}) {
    // Oslava je vizuální; čtečka obrazovky by o nákupu jinak nevěděla.
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Purchased and equipped: {item}'.trWith({'item': title ?? item.name}),
      Directionality.of(context),
    );
    if (AppMotion.reduced(context)) {
      _toast(
        'Purchased and equipped: {item}'.trWith({'item': title ?? item.name}),
      );
      return;
    }
    _revealEntry
      ?..remove()
      ..dispose();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => PurchaseRevealOverlay(
        item: item,
        title: title,
        mannequinIds: mannequinIds,
        onFinished: () {
          // Odstraňujeme právě tuhle vrstvu — mezitím už mohl přijít
          // další nákup s vlastní vrstvou.
          if (!identical(_revealEntry, entry)) return;
          entry.remove();
          entry.dispose();
          _revealEntry = null;
        },
      ),
    );
    _revealEntry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? const Color(0xFF2A1220)
            : AppTheme.primaryLightGray,
        content: Text(
          message,
          style: TextStyle(color: isError ? ShopTokens.deal : ShopTokens.text),
        ),
        duration: isError
            ? const Duration(days: 1)
            : const Duration(seconds: 5),
        showCloseIcon: true,
        closeIconColor: isError ? ShopTokens.deal : ShopTokens.text,
      ),
    );
  }

  void _resetFilters() {
    _searchDebounceTimer?.cancel();
    setState(() {
      _categoryFilter = null;
      _onlyAffordable = false;
      _onlyOwned = false;
      _onlyWishlist = false;
      _debouncedQuery = '';
      _cachedFilteredItems = null;
      _search.clear();
    });
    final restoredCount = _filtered.length;
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'Filters cleared: {count} shown'.trWith({
          'count': '{n} item|{n} items|{n} items'.trPlural(
            restoredCount,
            context,
          ),
        }, context),
      ),
    );
  }

  void _toggleWishlist(EquipItem item) {
    _shop.toggleWishlist(item);
    HapticService.selection();
    final added = _shop.isWishlisted(item);
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        (added ? '{item} added to wishlist' : '{item} removed from wishlist')
            .trWith({'item': item.name}, context),
      ),
    );
  }

  // ── Detail ─────────────────────────────────────────────────────────────────
  void _openItem(EquipItem item) {
    setState(() => _selectedItemId = item.id);
    if (MediaQuery.sizeOf(context).width >= _wideBreakpoint) return;
    _showDetailSheet(item);
  }

  Future<void> _showDetailSheet(EquipItem item) {
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: item.name.trim().isNotEmpty
          ? item.name.trim()
          : 'Item details'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => AccessibleDraggableSheet(
        showCloseButton: false,
        expand: false,
        initialChildSize: 0.82,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        // Sheet žije mimo strom obrazovky, proto poslouchá controller sám.
        builder: (context, controller) => ListenableBuilder(
          listenable: _shop,
          builder: (context, _) =>
              _detailPanel(item, scrollController: controller, sheet: true),
        ),
      ),
    );
  }

  Widget _detailPanel(
    EquipItem item, {
    ScrollController? scrollController,
    bool sheet = false,
  }) {
    return ItemDetailPanel(
      item: item,
      state: _shop.stateOf(item),
      finalCost: _shop.finalCost(item),
      coins: _shop.coins,
      equippedRival: _shop.rivalFor(item),
      equippedIds: _shop.equippedIds,
      isDeal: _shop.isDeal(item),
      scrollController: scrollController,
      // Paprsky a odlesk kreslí jen vzácnější kusy — u běžných by animace
      // překreslovala plátno šedesátkrát za vteřinu pro nic.
      sheenAnimation: (kRarityTier[item.rarity] ?? 0) >= 2 ? _sheenCtrl : null,
      wishlisted: _shop.isWishlisted(item),
      onWishlistToggle: () => _toggleWishlist(item),
      focus: _shop.focus,
      onClose: sheet ? () => Navigator.of(context).maybePop() : null,
      onBuy: () => _confirmPurchase(item),
      onEquip: () => _handle(_shop.equip(item)),
      onUnequip: () => _handle(_shop.unequip(item)),
    );
  }

  void _showLoadout() {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Loadout'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: ListenableBuilder(
          listenable: _shop,
          builder: (context, _) => LoadoutSheet(
            equippedIds: _shop.equippedIds,
            totals: _shop.totals,
            autoEquipGain: _shop.autoEquipGain,
            onAutoEquip: () =>
                _handle(_shop.autoEquipBest(), haptic: HapticKind.medium),
            presets: _shop.presets,
            onApplyPreset: (index) =>
                _handle(_shop.applyPreset(index), haptic: HapticKind.medium),
            onSavePreset: (index) => _handle(
              _shop.savePreset(
                index,
                name: '${_shop.focus.label} ${index + 1}',
              ),
              haptic: HapticKind.selection,
            ),
            focus: _shop.focus,
            ownedCount: _shop.ownedCount,
            onSelect: (item) {
              Navigator.of(context).pop();
              _openItem(item);
            },
          ),
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _shop,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
        final selected = _selectedItemId == null
            ? null
            : kEquipmentById[_selectedItemId!];

        return AppSectionScaffold(
          title: Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              'ARSENAL'.tr(),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w900,
                fontSize: 16,
                letterSpacing: 2,
              ),
            ),
          ),
          actions: [
            const FeedbackHistoryButton(
              iconColor: AppTheme.shellText,
              compact: true,
            ),
            IconButton(
              tooltip: 'Equipped gear'.tr(),
              onPressed: () {
                HapticService.selection();
                _showLoadout();
              },
              icon: const Icon(
                Icons.checkroom,
                color: AppTheme.shellText,
                size: 20,
              ),
            ),
            const SizedBox(width: 4),
          ],
          body: SafeArea(
            child: Row(
              children: [
                Expanded(child: _buildCatalog()),
                if (wide && selected != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 14, 14),
                    child: SizedBox(width: 360, child: _detailPanel(selected)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCatalog() {
    final featured = kShopSections[_sectionIndex].id == 'featured';
    final items = featured ? const <EquipItem>[] : _filtered;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: LoadoutHeader(
              coins: _shop.coins,
              prestige: _shop.prestige,
              totals: _shop.totals,
              onShowLoadout: _showLoadout,
              focus: _shop.focus,
              onFocusChanged: _shop.setFocus,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SectionRail(
            activeIndex: _sectionIndex,
            onSelect: (i) {
              HapticService.selection();
              setState(() {
                _sectionIndex = i;
                _categoryFilter = null;
                _userChoseView = true;
                _cachedFilteredItems = null;
              });
              unawaited(ShopPreferences.saveSection(i));
              unawaited(
                AccessibilityAnnouncer.announce(
                  context,
                  'Section {section} selected'.trWith({
                    'section': kShopSections[i].label,
                  }, context),
                ),
              );
            },
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        if (!featured)
          SliverToBoxAdapter(
            child: ShopToolbar(
              controller: _search,
              sort: _sort,
              onSortChanged: (sort) {
                HapticService.selection();
                setState(() {
                  _sort = sort;
                  _userChoseView = true;
                  _cachedFilteredItems = null;
                });
                unawaited(ShopPreferences.saveSort(sort.name));
                unawaited(
                  AccessibilityAnnouncer.announce(
                    context,
                    'Sorted by {sort}'.trWith({
                      'sort': kSortLabel[sort] ?? sort.name,
                    }, context),
                  ),
                );
              },
              onlyAffordable: _onlyAffordable,
              onAffordableToggled: (v) => setState(() {
                _onlyAffordable = v;
                _cachedFilteredItems = null;
              }),
              onlyOwned: _onlyOwned,
              onOwnedToggled: (v) => setState(() {
                _onlyOwned = v;
                _cachedFilteredItems = null;
              }),
              onlyWishlist: _onlyWishlist,
              onWishlistToggled: (v) => setState(() {
                _onlyWishlist = v;
                _cachedFilteredItems = null;
              }),
              categories: _sectionCategories,
              activeCategory: _categoryFilter,
              onCategorySelected: (c) => setState(() {
                _categoryFilter = c;
                _cachedFilteredItems = null;
              }),
              resultCount: items.length,
            ),
          ),
        SliverToBoxAdapter(
          child: Semantics(
            header: true,
            headingLevel: 2,
            label: kShopSections[_sectionIndex].label,
            child: const SizedBox.shrink(),
          ),
        ),
        if (featured) ..._featuredSlivers() else ..._catalogSlivers(items),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  List<Widget> _catalogSlivers(List<EquipItem> items) {
    if (items.isEmpty) {
      return [
        SliverToBoxAdapter(child: ShopEmptyState(onReset: _resetFilters)),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        sliver: _grid(items),
      ),
    ];
  }

  List<Widget> _featuredSlivers() {
    final deal = _shop.dailyDeal;

    final upgrades = featuredUpgrades(
      isAvailable: (item) {
        final state = _shop.stateOf(item);
        return state == ItemState.buyable || state == ItemState.owned;
      },
      upgradeDelta: _shop.upgradeDelta,
    );
    final unlockedNow = freshlyUnlocked(
      prestige: _shop.prestige,
      isOwned: _shop.isOwned,
    );
    final almostThere = nearlyUnlocked(
      prestige: _shop.prestige,
      focus: _shop.focus,
    );
    final showcase = showcaseItems(
      prestige: _shop.prestige,
      isOwned: _shop.isOwned,
    );
    final bundles = _shop.bundles.take(2).toList();

    final watched =
        _shop.wishlist
            .map((id) => kEquipmentById[id])
            .whereType<EquipItem>()
            .where((item) => !_shop.isOwned(item))
            .toList()
          ..sort((a, b) => _shop.finalCost(a).compareTo(_shop.finalCost(b)));
    // Blok sledovaných je upoutávka, ne archiv — víc než pár řádků by
    // odsunulo zbytek pultu pod okraj.
    final watchedShown = watched.take(4).toList();

    return buildFeaturedSlivers(
      deal: deal,
      dealDiscount: _shop.dailyDealDiscount,
      dealFinalCost: deal == null ? 0 : _shop.finalCost(deal),
      dealOwned: deal != null && _shop.isOwned(deal),
      coins: _shop.coins,
      prestige: _shop.prestige,
      equippedIds: _shop.equippedIds,
      watchedShown: watchedShown,
      bundles: bundles,
      upgrades: upgrades,
      unlockedNow: unlockedNow,
      almostThere: almostThere,
      showcase: showcase,
      sheen: _sheenCtrl,
      priceOf: _shop.finalCost,
      onOpenItem: _openItem,
      onToggleWishlist: _toggleWishlist,
      onOpenBundle: _confirmBundle,
      prestigeWord: _prestigeWord,
      grid: _grid,
    );
  }

  Widget _grid(List<EquipItem> items) {
    // Dlaždice musí povyrůst se systémovým písmem, jinak z nich text vyleze.
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return SliverSemantics(
      role: SemanticsRole.radioGroup,
      container: true,
      explicitChildNodes: true,
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          childAspectRatio: 0.74 / textScale,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        delegate: SliverChildBuilderDelegate((context, i) {
          final item = items[i];
          // Odlesk běží jen u nejvzácnějších kusů a jen v plátně artworku,
          // takže mřížka se kvůli animaci nepřestavuje.
          final showcase = (kRarityTier[item.rarity] ?? 0) >= 4;
          return ShopItemCard(
            item: item,
            state: _shop.stateOf(item),
            finalCost: _shop.finalCost(item),
            coins: _shop.coins,
            isDeal: _shop.isDeal(item),
            upgradeDelta: _shop.upgradeDelta(item),
            selected: _selectedItemId == item.id,
            sheenAnimation: showcase ? _sheenCtrl : null,
            wishlisted: _shop.isWishlisted(item),
            onTap: () => _openItem(item),
          );
        }, childCount: items.length),
      ),
    );
  }
}

/// Jakou odezvu má akce dát pod prstem.
enum HapticKind { none, light, medium, heavy, selection }
