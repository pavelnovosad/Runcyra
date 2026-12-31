import 'dart:async';
import 'package:flutter/material.dart';

import '../../models/social/athlete_connection_models.dart';
import '../../services/haptic_service.dart';
import '../../services/social/athlete_connection_service.dart';
import 'athlete_qr_scanner_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../theme/app_theme.dart';

/// Minimalist Apple-inspired athlete discovery and search screen.
class AthleteSearchScreen extends StatefulWidget {
  final String currentUserId;

  const AthleteSearchScreen({super.key, required this.currentUserId});

  @override
  State<AthleteSearchScreen> createState() => _AthleteSearchScreenState();
}

class _AthleteSearchScreenState extends State<AthleteSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  String _searchQuery = '';
  List<AthleteProfileSummary> _results = [];

  @override
  void initState() {
    super.initState();
    _results = AthleteConnectionService.instance.searchAthletes('');
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = query;
        _results = AthleteConnectionService.instance.searchAthletes(query);
      });
    });
  }

  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _inkTertiary = Color(0xFF8E8E93);
  static const Color _trackOrange = Color(0xFFFF5E3A);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgGrouped,
      body: SafeArea(
        child: Column(
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              label: 'Search athletes'.tr(context),
              child: const SizedBox(width: 1, height: 1),
            ),
            // Top Bar with Search & Scanner action
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Tooltip(
                    message: 'Back'.tr(context),
                    excludeFromSemantics: true,
                    child: CyraFocusableTap(
                      semanticLabel: 'Back'.tr(context),
                      onTap: () {
                        HapticService.selection();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _cardSurface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.06),
                            width: 0.8,
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 16,
                          color: _inkPrimary,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Search Field
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      decoration: BoxDecoration(
                        color: _cardSurface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                          width: 0.8,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      alignment: Alignment.center,
                      child: TextField(
                        controller: _searchController,
                        autofillHints: const [AutofillHints.name],
                        onChanged: _onSearchChanged,
                        style: const TextStyle(
                          color: _inkPrimary,
                          fontSize: 14.5,
                        ),
                        cursorColor: _trackOrange,
                        decoration: InputDecoration(
                          labelText: 'Search name, handle, or club...'.tr(
                            context,
                          ),
                          hintText: 'Search name, handle, or club...'.tr(
                            context,
                          ),
                          hintStyle: const TextStyle(
                            color: _inkTertiary,
                            fontSize: 13.5,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          icon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: _inkSecondary,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? Tooltip(
                                  message: 'Clear search'.tr(context),
                                  excludeFromSemantics: true,
                                  child: CyraFocusableTap(
                                    semanticLabel: 'Clear search'.tr(context),
                                    onTap: () {
                                      _searchController.clear();
                                      _onSearchChanged('');
                                    },
                                    child: const SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Center(
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: _inkSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // QR Scanner button
                  Tooltip(
                    message: 'Scan athlete QR code'.tr(context),
                    excludeFromSemantics: true,
                    child: CyraFocusableTap(
                      semanticLabel: 'Scan athlete QR code'.tr(context),
                      onTap: () {
                        HapticService.selection();
                        Navigator.of(context).push(
                          cyraPageRoute(
                            routeName: '/athlete_qr_scanner_screen',
                            title: 'Athlete QR Scanner',
                            builder: (_) => AthleteQrScannerScreen(
                              currentUserId: widget.currentUserId,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _trackOrange.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _trackOrange.withValues(alpha: 0.30),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 20,
                          color: _trackOrange,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Results count / category title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        (_searchQuery.isEmpty
                                ? 'Suggested athletes'
                                : 'Search results')
                            .tr(context),
                        style: const TextStyle(
                          color: _inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    Text(
                      '${_results.length}',
                      style: const TextStyle(
                        color: _inkTertiary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Results list
            Expanded(
              child: _results.isEmpty
                  ? _buildEmptyState()
                  : ListenableBuilder(
                      listenable: AthleteConnectionService.instance,
                      builder: (context, _) {
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          physics: const BouncingScrollPhysics(),
                          itemCount: _results.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final athlete = _results[index];
                            return _AthleteRow(
                              athlete: athlete,
                              currentUserId: widget.currentUserId,
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_search_rounded,
              size: 48,
              color: _inkTertiary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              'No athlete found'.tr(context),
              style: const TextStyle(
                color: _inkPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try searching by club name (e.g. Dukla, Olymp)'.tr(context),
              style: const TextStyle(color: _inkSecondary, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _AthleteRow extends StatelessWidget {
  final AthleteProfileSummary athlete;
  final String currentUserId;

  const _AthleteRow({required this.athlete, required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFE5E5EA),
            child: Text(
              _getInitials(athlete.name),
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Name, handle, club
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  athlete.name,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  athlete.club != null
                      ? '${athlete.handle} • ${athlete.club}'
                      : athlete.handle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Follow Action Button
          _FollowButton(athlete: athlete, currentUserId: currentUserId),
        ],
      ),
    );
  }

  static String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}

class _FollowButton extends StatelessWidget {
  final AthleteProfileSummary athlete;
  final String currentUserId;

  const _FollowButton({required this.athlete, required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    final status = athlete.connectionStatus;
    final isFollowing = status == AthleteConnectionStatus.accepted;
    final isPending = status == AthleteConnectionStatus.pending;

    if (isFollowing) {
      return OutlinedButton(
        onPressed: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dlgCtx) => AlertDialog(
              scrollable: true,
              title: Text('Unfollow?'.tr(dlgCtx)),
              content: Text(
                'Are you sure you want to unfollow {name}?'
                    .tr(dlgCtx)
                    .replaceAll('{name}', athlete.name),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx, false),
                  child: Text('Cancel'.tr(dlgCtx)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx, true),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFB91C1C),
                  ),
                  child: Text('Unfollow'.tr(dlgCtx)),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
          await AthleteConnectionService.instance.unfollowAthlete(
            currentUserId,
            athlete.userId,
          );
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF248A3D),
          side: const BorderSide(color: Color(0xFF248A3D), width: 1.0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ).withFocusRingSide(),
        child: Text(
          'Following ✓'.tr(context),
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      );
    } else if (isPending) {
      return OutlinedButton(
        onPressed: null,
        style:
            OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF8E8E93),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ).copyWith(
              side: AppTheme.focusableBorderSide(
                AppTheme.outlinedButtonBorderColor,
              ),
            ),
        child: Text(
          'Pending approval'.tr(context),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        ),
      );
    } else {
      return ElevatedButton(
        onPressed: () {
          AthleteConnectionService.instance.followAthlete(
            currentUserId,
            athlete.userId,
          );
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFF5E3A),
          foregroundColor: AppTheme.onSurfaceForBackground(
            const Color(0xFFFF5E3A),
          ),
          iconColor: AppTheme.onSurfaceForBackground(const Color(0xFFFF5E3A)),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ).withDualContrastFocus(),
        child: const Text(
          '+ Sledovat',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
      );
    }
  }
}
