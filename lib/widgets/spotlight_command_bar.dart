import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/screen_registry.dart';
import 'cyra/cyra_route_title.dart';
import '../models/user_profile.dart';
import '../localization/app_strings.dart';
import '../theme/app_theme.dart';
import 'cyra/cyra_focusable_tap.dart';

class SpotlightCommandBar extends StatefulWidget {
  final UserProfile? profile;
  final VoidCallback onClose;

  const SpotlightCommandBar({
    super.key,
    required this.profile,
    required this.onClose,
  });

  @override
  State<SpotlightCommandBar> createState() => _SpotlightCommandBarState();
}

class _SpotlightCommandBarState extends State<SpotlightCommandBar> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final FocusNode _keyboardFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  List<AppScreenItem> _allScreens = [];
  List<AppScreenItem> _filteredScreens = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _allScreens = getAppScreens();
    _filteredScreens = List.from(_allScreens);
    _inputFocusNode.requestFocus();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _inputFocusNode.dispose();
    _keyboardFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _normalize(String input) {
    const diacritics = 'áéěíóúůýžščřďťňÁÉĚÍÓÚŮÝŽŠČŘĎŤŇ';
    const nonDiacritics = 'aeeiouuyzscrdtnAEEIOUUYZSCRDTN';
    var output = input;
    for (int i = 0; i < diacritics.length; i++) {
      output = output.replaceAll(
        diacritics[i],
        nonDiacritics[i % nonDiacritics.length],
      );
    }
    return output.toLowerCase();
  }

  Widget _buildHighlightedText(
    String text,
    String query,
    TextStyle baseStyle,
    TextStyle highlightStyle, {
    int maxLines = 1,
  }) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final normText = _normalize(text);
    final normQuery = _normalize(trimmed);
    final matchIndex = normText.indexOf(normQuery);
    if (matchIndex < 0 || matchIndex + normQuery.length > text.length) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final end = matchIndex + normQuery.length;
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (matchIndex > 0) TextSpan(text: text.substring(0, matchIndex)),
          TextSpan(
            text: text.substring(matchIndex, end),
            style: highlightStyle,
          ),
          if (end < text.length) TextSpan(text: text.substring(end)),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildKeyHint(String keycap, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: AppTheme.shellBorder),
          ),
          child: Text(
            keycap,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  void _onSearchChanged(String query) {
    if (query.isEmpty) {
      setState(() {
        _filteredScreens = List.from(_allScreens);
        _selectedIndex = 0;
      });
      return;
    }

    final normalizedQuery = _normalize(query);
    final results = _allScreens.where((screen) {
      final titleMatch = _normalize(screen.title).contains(normalizedQuery);
      final subtitleMatch = _normalize(
        screen.subtitle,
      ).contains(normalizedQuery);
      final tagMatch = screen.searchTags.any(
        (tag) => _normalize(tag).contains(normalizedQuery),
      );
      return titleMatch || subtitleMatch || tagMatch;
    }).toList();

    setState(() {
      _filteredScreens = results;
      _selectedIndex = 0;
    });
  }

  void _navigateToItem(AppScreenItem item) {
    widget.onClose();
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/${item.onTapName}',
        title: item.title,
        builder: (context) => item.builder(context, widget.profile),
      ),
    );
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        if (_filteredScreens.isNotEmpty) {
          setState(() {
            _selectedIndex = (_selectedIndex + 1) % _filteredScreens.length;
          });
          _scrollToSelected();
        }
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        if (_filteredScreens.isNotEmpty) {
          setState(() {
            _selectedIndex =
                (_selectedIndex - 1 + _filteredScreens.length) %
                _filteredScreens.length;
          });
          _scrollToSelected();
        }
      } else if (event.logicalKey == LogicalKeyboardKey.enter) {
        if (_filteredScreens.isNotEmpty &&
            _selectedIndex < _filteredScreens.length) {
          _navigateToItem(_filteredScreens[_selectedIndex]);
        }
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        widget.onClose();
      }
    }
  }

  void _scrollToSelected() {
    if (_scrollController.hasClients) {
      final itemHeight = 64.0;
      final viewportHeight = 300.0;
      final targetOffset = _selectedIndex * itemHeight;
      final currentOffset = _scrollController.offset;

      if (targetOffset < currentOffset) {
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
        );
      } else if (targetOffset + itemHeight > currentOffset + viewportHeight) {
        _scrollController.animateTo(
          targetOffset + itemHeight - viewportHeight,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _keyboardFocusNode, // Managed keyboard listener focus node
      onKeyEvent: _handleKeyEvent,
      child: Stack(
        children: [
          // Blur backdrop
          Positioned.fill(
            child: CyraFocusableTap(
              semanticLabel: 'Close'.tr(context),
              excludeSemantics: true,
              onTap: widget.onClose,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(color: Colors.black.withValues(alpha: 0.6)),
              ),
            ),
          ),

          // Spotlight Dialog
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 100, left: 16, right: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppTheme.shellBorder,
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          blurRadius: 40,
                          offset: const Offset(0, 20),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Search Input Line
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.search_rounded,
                                color: AppTheme.cyanAccent,
                                size: 22,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  focusNode: _inputFocusNode,
                                  onChanged: _onSearchChanged,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'Search or trigger intent...'.tr(
                                      context,
                                    ),
                                    labelStyle: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                    hintText: 'Search or trigger intent...'.tr(
                                      context,
                                    ),
                                    hintStyle: const TextStyle(
                                      color: Colors.white38,
                                      fontSize: 17,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AppTheme.shellBorder,
                                  ),
                                ),
                                child: Semantics(
                                  liveRegion: true,
                                  label:
                                      '${_filteredScreens.length} ${'results'.tr(context)}',
                                  child: Text(
                                    '${_filteredScreens.length}',
                                    style: const TextStyle(
                                      color: AppTheme.shellMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_searchController.text.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: 'Clear'.tr(),
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    color: Colors.white54,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const Divider(color: Colors.white12, height: 1),

                        // Suggestion List
                        if (_filteredScreens.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 32,
                              horizontal: 20,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.05),
                                    border: Border.all(
                                      color: AppTheme.shellBorder,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.search_off_rounded,
                                    color: AppTheme.shellMuted,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    'No matching actions or screens found.'.tr(
                                      context,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                    _inputFocusNode.requestFocus();
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.cyanAccent,
                                  ),
                                  child: const Text(
                                    'Vymazat filtr',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          SizedBox(
                            height: (_filteredScreens.length * 68.0 + 16.0)
                                .clamp(0.0, 320.0),
                            child: Semantics(
                              role: SemanticsRole.radioGroup,
                              container: true,
                              explicitChildNodes: true,
                              child: ListView.builder(
                                controller: _scrollController,
                                itemExtent: 68,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                itemCount: _filteredScreens.length,
                                itemBuilder: (context, index) {
                                  final item = _filteredScreens[index];
                                  final isSelected = index == _selectedIndex;
                                  final titleText = item.title.tr(context);
                                  final subtitleText = item.subtitle.tr(
                                    context,
                                  );
                                  return CyraFocusableTap(
                                    selected: isSelected,
                                    inMutuallyExclusiveGroup: true,
                                    onTap: () => _navigateToItem(item),
                                    child: Container(
                                      height: 64,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? Colors.white.withValues(
                                                alpha: 0.08,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isSelected
                                              ? Colors.white.withValues(
                                                  alpha: 0.12,
                                                )
                                              : Colors.transparent,
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: item.accent.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              item.icon,
                                              color: item.accent,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                _buildHighlightedText(
                                                  titleText,
                                                  _searchController.text,
                                                  TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 15,
                                                    fontWeight: isSelected
                                                        ? FontWeight.w800
                                                        : FontWeight.w600,
                                                  ),
                                                  TextStyle(
                                                    color: AppTheme.cyanAccent,
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                _buildHighlightedText(
                                                  subtitleText,
                                                  _searchController.text,
                                                  TextStyle(
                                                    color: isSelected
                                                        ? Colors.white70
                                                        : Colors.white38,
                                                    fontSize: 12,
                                                  ),
                                                  const TextStyle(
                                                    color: AppTheme.cyanAccent,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (isSelected)
                                            const Icon(
                                              Icons.keyboard_return_rounded,
                                              color: AppTheme.cyanAccent,
                                              size: 16,
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        const Divider(color: Colors.white12, height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildKeyHint('↑↓', 'Navigace'),
                                  const SizedBox(width: 14),
                                  _buildKeyHint('↵', 'Otevřít'),
                                ],
                              ),
                              _buildKeyHint('Esc', 'Zavřít'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
