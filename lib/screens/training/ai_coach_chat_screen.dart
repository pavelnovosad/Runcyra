import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../models/chat_models.dart';
import '../../models/user_profile.dart';
import '../../services/ai/ai_chat_service.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/api/api_client.dart';
import '../../services/coach/voice_coach_service.dart';
import '../../services/haptic_service.dart';
import '../../services/monetization/monetization_service.dart';
import '../profile/data_privacy_screen.dart';
import '../../widgets/cyra/cyra.dart';

class AiCoachChatScreen extends StatefulWidget {
  const AiCoachChatScreen({super.key});

  @override
  State<AiCoachChatScreen> createState() => _AiCoachChatScreenState();
}

class _AiCoachChatScreenState extends State<AiCoachChatScreen> {
  final AiChatService _chatService = AiChatService();
  final VoiceCoachService _voiceService = VoiceCoachService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isLoadingSessions = true;
  bool _isLoadingMessages = false;
  bool _isSending = false;

  List<ChatSession> _sessions = [];
  ChatSession? _currentSession;
  List<ChatMessage> _messages = [];

  // Custom suggestion chips (populated dynamically based on persona)
  final List<String> _suggestions = [];

  String _activePersona = 'DataNerd';
  String? _lastBlockedPrompt;
  bool? _isBackendConnected;
  String? _playingMessageId;
  String? _copiedMessageId;
  Timer? _copiedResetTimer;
  bool _showJumpToLatest = false;
  bool _hasInputText = false;

  final Map<String, Map<String, dynamic>> _personaDetails = {
    'DataNerd': {
      'name': 'Data Nerd',
      'icon': Icons.science_rounded,
      'gradient': const [Color(0xFF38BDF8), Color(0xFF0284C7)],
      'desc': 'Technical focus on physiological zones and ACWR.',
      'suggestions': [
        'What is my ACWR ratio?',
        'Explain Zone 2 training',
        'What are my weak spots?',
      ],
    },
    'Sergeant': {
      'name': 'Tough Love Sergeant',
      'icon': Icons.military_tech_rounded,
      'gradient': const [Color(0xFFFF453A), Color(0xFFBF5AF2)],
      'desc': 'Demanding, disciplined, push limits, strict splits.',
      'suggestions': [
        'Give me a tough challenge!',
        'How do I push through fatigue?',
        'Why run block starts?',
      ],
    },
    'Zen': {
      'name': 'Zen Master',
      'icon': Icons.spa_rounded,
      'gradient': const [Color(0xFF30D158), Color(0xFF059669)],
      'desc': 'Calm focus on recovery, breathing, and alignment.',
      'suggestions': [
        'How should I breathe today?',
        'How to calm my mind before a race?',
        'What to do for calf tightness?',
      ],
    },
    'Cheerleader': {
      'name': 'Cheerleader',
      'icon': Icons.emoji_events_rounded,
      'gradient': const [Color(0xFFFFD60A), Color(0xFFFF9F0A)],
      'desc': 'Super positive, high energy, celebrating every success.',
      'suggestions': [
        'I need encouragement!',
        "How to celebrate today's workout?",
        'Hydration recommendations',
      ],
    },
  };

  Future<void> _loadPersona() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _activePersona = prefs.getString('active_coach_persona') ?? 'DataNerd';
      _updateSuggestions();
    });
  }

  Future<void> _savePersona(String persona) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_coach_persona', persona);
    setState(() {
      _activePersona = persona;
      _updateSuggestions();
    });
  }

  void _updateSuggestions() {
    _suggestions.clear();
    final list =
        _personaDetails[_activePersona]?['suggestions'] as List<String>?;
    if (list != null) {
      _suggestions.addAll(list);
    }
  }

  Widget _buildPersonaSelector() {
    final appStrings = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            appStrings.text('Coach Persona'),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _personaDetails.entries.map((entry) {
                final key = entry.key;
                final details = entry.value;
                final isSelected = _activePersona == key;
                final gradient = details['gradient'] as List<Color>;
                final icon = details['icon'] as IconData;
                final name = appStrings.text(details['name'] as String);

                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    key: Key('persona_chip_$key'),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 14,
                          color: isSelected ? Colors.white : gradient[0],
                        ),
                        const SizedBox(width: 5),
                        Text(name),
                      ],
                    ),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        HapticService.selection();
                        _savePersona(key);
                      }
                    },
                    selectedColor: AppTheme.accessibleBlue,
                    backgroundColor: AppTheme.shellSurface,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : _textPrimary,
                      fontSize: 11.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: isSelected
                            ? Colors.transparent
                            : AppTheme.sliderTrackBorderColor,
                      ),
                    ),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  static const Color _cardBg = AppTheme.shellSurface;
  static const Color _textPrimary = AppTheme.shellText;
  static const Color _textMuted = AppTheme.shellMuted;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(_onComposerTextChanged);
    _scrollController.addListener(_onChatScroll);
    _loadPersona();
    _loadSessions();
  }

  void _onComposerTextChanged() {
    final hasText = _messageController.text.trim().isNotEmpty;
    if (hasText != _hasInputText && mounted) {
      setState(() => _hasInputText = hasText);
    }
  }

  void _onChatScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final awayFromBottom = (pos.maxScrollExtent - pos.pixels) > 140.0;
    if (awayFromBottom != _showJumpToLatest && mounted) {
      setState(() => _showJumpToLatest = awayFromBottom);
    }
  }

  Future<void> _copyMessage(ChatMessage msg) async {
    await Clipboard.setData(ClipboardData(text: msg.message));
    HapticService.selection();
    _copiedResetTimer?.cancel();
    if (!mounted) return;
    unawaited(
      AccessibilityAnnouncer.announce(
        context,
        'Message copied to clipboard'.tr(context),
      ),
    );
    setState(() => _copiedMessageId = msg.id);
    _copiedResetTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && _copiedMessageId == msg.id) {
        setState(() => _copiedMessageId = null);
      }
    });
  }

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _messageController.removeListener(_onComposerTextChanged);
    _scrollController.removeListener(_onChatScroll);
    _messageController.dispose();
    _scrollController.dispose();
    _voiceService.dispose();
    super.dispose();
  }

  /// Id the chat history is filed under.
  ///
  /// The signed-in account when there is one, otherwise a device-local id.
  /// It used to be a hard-coded 'demo-user-uuid-mocked', which meant every
  /// user pulled the same demo athlete's conversations off the backend.
  String? _userId;

  Future<String> _resolveUserId() async {
    final resolved = _userId ?? await AiChatService.resolveChatUserId();
    _userId ??= resolved;
    return resolved;
  }

  Future<void> _loadSessions() async {
    setState(() => _isLoadingSessions = true);
    try {
      final userId = await _resolveUserId();
      final sessions = await _chatService.getSessions(userId);
      setState(() {
        _sessions = sessions;
        _isLoadingSessions = false;
        if (sessions.isNotEmpty) {
          _currentSession = sessions.first;
        }
      });
      if (_currentSession != null) {
        _loadMessages(_currentSession!.id);
      }
    } on AiConsentRequiredException {
      if (!mounted) return;
      setState(() => _isLoadingSessions = false);
      _showAiConsentPrompt();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingSessions = false);
      _showError('${'Failed to load chats'.tr(context)}: $e');
    }
  }

  Future<void> _loadMessages(String sessionId) async {
    setState(() => _isLoadingMessages = true);
    try {
      final messages = await _chatService.getMessages(sessionId);
      setState(() {
        _messages = messages;
        _isLoadingMessages = false;
      });
      _scrollToBottom();
    } on AiConsentRequiredException {
      if (!mounted) return;
      setState(() => _isLoadingMessages = false);
      _showAiConsentPrompt();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMessages = false);
      _showError('${'Failed to load messages'.tr(context)}: $e');
    }
  }

  Future<void> _createNewSession(String firstMessageText) async {
    setState(() => _isSending = true);
    try {
      final userId = await _resolveUserId();

      final result = await _chatService.sendMessage(
        userId,
        firstMessageText,
        sessionId: 'new',
        persona: _activePersona,
      );

      final newSessionId = result['sessionId'] as String;
      final replyText = (result['response'] ?? '').toString();
      final now = DateTime.now();
      final newSession = ChatSession(
        id: newSessionId,
        userId: userId,
        title:
            firstMessageText.substring(
              0,
              firstMessageText.length > 30 ? 30 : firstMessageText.length,
            ) +
            (firstMessageText.length > 30 ? '...' : ''),
        createdAt: now,
        updatedAt: now,
      );

      setState(() {
        _sessions = [
          newSession,
          ..._sessions.where((s) => s.id != newSessionId),
        ];
        _currentSession = newSession;
        _messages = [
          ChatMessage(
            id: 'user_${now.millisecondsSinceEpoch}',
            sessionId: newSessionId,
            sender: 'user',
            message: firstMessageText,
            createdAt: now,
          ),
          ChatMessage(
            id: 'coach_${now.millisecondsSinceEpoch}',
            sessionId: newSessionId,
            sender: 'coach',
            message: replyText,
            createdAt: now.add(const Duration(milliseconds: 500)),
          ),
        ];
        _messageController.clear();
        _isSending = false;
        _isBackendConnected = result['isOffline'] != true;
      });
      _scrollToBottom(force: true);

      // Refresh session list in background without blocking the new thread UI.
      unawaited(
        _chatService
            .getSessions(userId)
            .then((sessions) {
              if (!mounted) return;
              setState(() {
                _sessions = sessions;
                final matched = sessions.where((s) => s.id == newSessionId);
                if (matched.isNotEmpty) {
                  _currentSession = matched.first;
                }
              });
            })
            .catchError((Object _) {}),
      );
    } on AiConsentRequiredException {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _isBackendConnected = false;
      });
      _showAiConsentPrompt();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _isBackendConnected = e.statusCode != 503;
      });
      _handleChatApiError(e, failedPrompt: firstMessageText);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _isBackendConnected = false;
      });
      _showError('${'Failed to start chat'.tr()}: $e');
    }
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    if (_currentSession == null) {
      await _createNewSession(text);
      return;
    }

    final sessionId = _currentSession!.id;

    // Optimistic User Message Update
    final tempUserMsg = ChatMessage(
      id: 'temp_user_${DateTime.now().millisecondsSinceEpoch}',
      sessionId: sessionId,
      sender: 'user',
      message: text,
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages.add(tempUserMsg);
      _isSending = true;
      _messageController.clear();
    });
    _scrollToBottom();

    try {
      final userId = await _resolveUserId();

      final result = await _chatService.sendMessage(
        userId,
        text,
        sessionId: sessionId,
        persona: _activePersona,
      );

      final replyText = result['response'] as String;
      final tempCoachMsg = ChatMessage(
        id: 'temp_coach_${DateTime.now().millisecondsSinceEpoch}',
        sessionId: sessionId,
        sender: 'coach',
        message: replyText,
        createdAt: DateTime.now().add(const Duration(milliseconds: 500)),
      );

      setState(() {
        _messages.add(tempCoachMsg);
        _isSending = false;
        _isBackendConnected = result['isOffline'] != true;
      });
      _scrollToBottom();
    } on AiConsentRequiredException {
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((m) => m.id == tempUserMsg.id);
        _isSending = false;
        _isBackendConnected = false;
      });
      _showAiConsentPrompt();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((m) => m.id == tempUserMsg.id);
        _isSending = false;
        _isBackendConnected = e.statusCode != 503;
      });
      _handleChatApiError(e, failedPrompt: text);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((m) => m.id == tempUserMsg.id);
        _isSending = false;
      });
      _showError('${'Failed to send message'.tr()}: $e');
    }
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final pos = _scrollController.position;
      if (!force && (pos.maxScrollExtent - pos.pixels) > 140.0) {
        return;
      }
      _scrollController.animateTo(
        pos.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  void _handleChatApiError(ApiException error, {String? failedPrompt}) {
    final code = error.statusCode;
    if (code == 402 || code == 403) {
      if (failedPrompt != null && failedPrompt.trim().isNotEmpty) {
        _lastBlockedPrompt = failedPrompt;
      }
      _showError(
        'AI Coach requires an active Pro subscription.'.tr(),
        actionLabel: 'Upgrade'.tr(),
        onAction: () {
          MonetizationService.instance.showPaywall(
            context,
            sourceFeature: 'ai_coach_chat',
            initialTier: SubscriptionTier.pro,
            onPurchased: () {
              final promptToRetry = _lastBlockedPrompt;
              _lastBlockedPrompt = null;
              if (mounted &&
                  promptToRetry != null &&
                  promptToRetry.isNotEmpty) {
                unawaited(_sendMessage(promptToRetry));
              }
            },
          );
        },
      );
      return;
    }
    if (code == 401) {
      _showError('Please sign in again to continue using AI Coach.'.tr());
      return;
    }
    if (code == 429) {
      _showError(
        'Too many AI Coach requests right now. Please wait a moment.'.tr(),
      );
      return;
    }
    if (code == 503) {
      _showError(
        'AI Coach service is temporarily unavailable. Please try again shortly.'
            .tr(),
      );
      return;
    }
    _showError('${'Failed to send message'.tr()}: ${error.message}');
  }

  void _showAiConsentPrompt() {
    _showError(
      'AI personalization consent is required in Privacy & Data.'.tr(context),
      actionLabel: 'Open Privacy'.tr(context),
      onAction: () {
        Navigator.of(context)
            .push(
              cyraPageRoute<void>(
                routeName: '/data_privacy_screen',
                title: 'Data Privacy',
                builder: (_) => const DataPrivacyScreen(),
              ),
            )
            .then((_) {
              if (mounted) {
                unawaited(_loadSessions());
              }
            });
      },
    );
  }

  void _showError(String msg, {String? actionLabel, VoidCallback? onAction}) {
    final hasAction = actionLabel != null && onAction != null;
    ScaffoldMessenger.of(context).showSnackBar(
      CyraSnackBar.build(
        message: msg,
        backgroundColor: const Color(0xFFFF453A),
        duration: hasAction
            ? const Duration(days: 1)
            : const Duration(seconds: 4),
        showCloseIcon: hasAction,
        action: hasAction
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: CyraFocusVisibilityScope(
          bottomObscuredHeight: 156.0,
          child: Column(
            children: [
              // Header Row
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Row(
                  children: [
                    CircularUtilityButton(
                      semanticLabel: 'Back'.tr(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new,
                        color: _textPrimary,
                        size: 16,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'AI Coach Chat'.tr(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 17,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isBackendConnected == false
                                  ? const Color(0xFFD97706)
                                  : (_isBackendConnected == true
                                        ? const Color(0xFF059669)
                                        : const Color(0xFF8E8E93)),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _isBackendConnected == false
                                  ? 'Offline'.tr(context)
                                  : (_isBackendConnected == true
                                        ? 'Online'.tr(context)
                                        : 'AI'),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CircularUtilityButton(
                      semanticLabel: 'New chat'.tr(),
                      icon: const Icon(
                        Icons.add_comment_rounded,
                        color: _textPrimary,
                        size: 18,
                      ),
                      onTap: () {
                        setState(() {
                          _currentSession = null;
                          _messages = [];
                        });
                      },
                    ),
                  ],
                ),
              ),

              // Persona Selector
              _buildPersonaSelector(),

              // Session Selector Dropdown (Top-lit obsidian)
              if (_sessions.isNotEmpty && !_isLoadingSessions)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 6.0,
                  ),
                  child: CyraCard(
                    elevation: CyraElevation.e1,
                    radius: 16,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    child: DropdownButtonHideUnderline(
                      child: Semantics(
                        label: 'Vyberte konverzaci...'.tr(),
                        child: DropdownButton<ChatSession>(
                          value: _currentSession,
                          dropdownColor: AppTheme.shellSurface,
                          isExpanded: true,
                          hint: Text(
                            'Vyberte konverzaci...'.tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 13,
                            ),
                          ),
                          icon: const Icon(
                            Icons.keyboard_arrow_down,
                            color: _textMuted,
                          ),
                          items: _sessions.map((session) {
                            return DropdownMenuItem<ChatSession>(
                              value: session,
                              child: Text(
                                session.title,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (session) {
                            if (session != null) {
                              HapticService.selection();
                              setState(() {
                                _currentSession = session;
                              });
                              _loadMessages(session.id);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),

              // Messages List View
              Expanded(
                child: Stack(
                  children: [
                    _isLoadingSessions || _isLoadingMessages
                        ? Center(
                            child: Semantics(
                              liveRegion: true,
                              label: 'Loading'.tr(context),
                              child: CircularProgressIndicator(
                                color: AppTheme.blueAccent,
                                semanticsLabel: 'Loading'.tr(context),
                              ),
                            ),
                          )
                        : _messages.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(
                              16.0,
                              16.0,
                              16.0,
                              28.0,
                            ),
                            itemCount: _messages.length,
                            itemBuilder: (context, index) {
                              final msg = _messages[index];
                              final isCoach = msg.sender == 'coach';
                              return _buildMessageBubble(msg, isCoach);
                            },
                          ),
                    if (_showJumpToLatest && _messages.isNotEmpty)
                      Positioned(
                        bottom: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: CyraFocusableTap(
                            onTap: () {
                              HapticService.selection();
                              _scrollToBottom(force: true);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.shellSurface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: AppTheme.shellBorder),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.arrow_downward_rounded,
                                    size: 14,
                                    color: _textPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Latest'.tr(context),
                                    style: const TextStyle(
                                      color: _textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 21st.dev-style Thinking Pill
              if (_isSending)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Semantics(
                    liveRegion: true,
                    container: true,
                    child: const Center(child: _CoachThinkingPill()),
                  ),
                ),

              // Suggestion Chips (only when chat is empty or fresh)
              if (_messages.isEmpty &&
                  !_isLoadingSessions &&
                  !_isLoadingMessages)
                _buildSuggestionsDeck(),

              // Floating Frosted Pill Composer
              _buildInputDock(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final prompts = [
      (
        index: '01',
        title: 'ACWR Analysis'.tr(context),
        subtitle: 'Acute to chronic workload ratio'.tr(context),
        query: 'What is my ACWR ratio?'.tr(context),
      ),
      (
        index: '02',
        title: "Today's Workout".tr(context),
        subtitle: 'Adjust based on current fatigue'.tr(context),
        query: 'How should I adjust today’s run based on fatigue?'.tr(context),
      ),
      (
        index: '03',
        title: 'Sleep & HRV'.tr(context),
        subtitle: 'Morning readiness for training'.tr(context),
        query: 'What do my HRV and sleep quality say?'.tr(context),
      ),
      (
        index: '04',
        title: 'Race Pace'.tr(context),
        subtitle: 'Pacing and effort distribution'.tr(context),
        query: 'Suggest an optimal pace for my next race'.tr(context),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0.0, constraints.maxHeight - 32),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'AI TRAINING COACH'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFFC93B1A),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  headingLevel: 1,
                  child: Text(
                    'Training Consultant'.tr(context),
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.9,
                      height: 1.08,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Physiology, training zones, and recovery in one place.'.tr(
                    context,
                  ),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(color: AppTheme.hairline, height: 1),
                for (final item in prompts) ...[
                  CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      HapticService.selection();
                      _sendMessage(item.query);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 32,
                            child: Text(
                              item.index,
                              style: const TextStyle(
                                color: Color(0xFFC93B1A),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.subtitle,
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: _textMuted,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(color: AppTheme.hairline, height: 1),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuggestionsDeck() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
        child: Row(
          children: [
            for (var index = 0; index < _suggestions.length; index++) ...[
              Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: CyraFocusableTap(
                  useMaterialInk: true,
                  onTap: () {
                    HapticService.selection();
                    _sendMessage(_suggestions[index].tr(context));
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppTheme.shellBorder,
                        width: 0.8,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _suggestions[index].tr(context),
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _togglePlayback(String messageId) {
    if (_playingMessageId == messageId) {
      setState(() {
        _playingMessageId = null;
      });
    } else {
      setState(() {
        _playingMessageId = messageId;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.of(context).text('Playing Coach Voice...')),
          duration: const Duration(seconds: 5),
          showCloseIcon: true,
        ),
      );
      // Auto-stop after 2 seconds
      Timer(const Duration(seconds: 2), () {
        if (mounted && _playingMessageId == messageId) {
          setState(() {
            _playingMessageId = null;
          });
        }
      });
    }
  }

  String _voiceLocaleForCode(String code) {
    return switch (code) {
      'cs' => 'cs_CZ',
      'de' => 'de_DE',
      'es' => 'es_ES',
      _ => 'en_US',
    };
  }

  void _startVoiceRecording() async {
    // Initialize voice service if needed
    await _voiceService.initialize();

    // Determine locale based on current app language
    final localeId = _voiceLocaleForCode(
      AppLocaleController.instance.currentCode,
    );

    final String simulatedTranscript = _activePersona == 'Sergeant'
        ? 'Give me a tough challenge for today!'.tr()
        : (_activePersona == 'Zen'
              ? 'What are my weak spots and what should I focus on?'.tr()
              : 'What is my ACWR ratio and what does it mean?'.tr());

    // Show the recording modal with live partial results
    if (!mounted) return;
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Voice coach'.tr(context),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return _LiveVoiceRecordingModal(
          voiceService: _voiceService,
          localeId: localeId,
          customSimulatedTranscript: simulatedTranscript,
          onComplete: (text) {
            _sendMessage(text);
          },
        );
      },
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, bool isCoach) {
    final icon =
        _personaDetails[_activePersona]?['icon'] as IconData? ??
        Icons.smart_toy_rounded;

    final isPlaying = _playingMessageId == msg.id;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: isCoach
            ? MainAxisAlignment.start
            : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCoach) ...[
            Container(
              margin: const EdgeInsets.only(right: 8),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.shellSurface,
                border: Border.all(color: AppTheme.shellBorder, width: 0.9),
              ),
              child: Icon(icon, color: AppTheme.blueAccent, size: 16),
            ),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isCoach ? _cardBg : AppTheme.accessibleBlue,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isCoach ? AppTheme.shellBorder : Colors.transparent,
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isCoach
                            ? _personaDetails[_activePersona]!['name']
                                  .toString()
                                  .toUpperCase()
                            : 'YOU'.tr(),
                        style: TextStyle(
                          color: isCoach ? _textMuted : Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                      if (isCoach)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isPlaying) ...[
                              const _PulsingSoundwave(
                                colors: [
                                  AppTheme.blueAccent,
                                  Color(0xFF0284C7),
                                ],
                              ),
                              const SizedBox(width: 8),
                            ],
                            Semantics(
                              toggled: isPlaying,
                              child: IconButton(
                                tooltip: isPlaying
                                    ? 'Stop voice playback'.tr()
                                    : 'Play voice message'.tr(),
                                key: Key('voice_playback_btn_${msg.id}'),
                                icon: Icon(
                                  isPlaying
                                      ? Icons.volume_up_rounded
                                      : Icons.volume_mute_rounded,
                                  color: _textMuted,
                                  size: 16,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                onPressed: () {
                                  HapticService.selection();
                                  _togglePlayback(msg.id);
                                },
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    msg.message,
                    style: TextStyle(
                      color: isCoach ? _textPrimary : Colors.white,
                      fontSize: 13.5,
                      height: 1.45,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  if (isCoach) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CyraFocusableTap(
                          useMaterialInk: true,
                          onTap: () => _copyMessage(msg),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.shellBackground,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppTheme.shellBorder),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Width-locked placeholder to prevent jitter
                                Opacity(
                                  opacity: 0,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.check_rounded, size: 12),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Copied'.tr(context),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _copiedMessageId == msg.id
                                          ? Icons.check_rounded
                                          : Icons.copy_rounded,
                                      size: 12,
                                      color: _copiedMessageId == msg.id
                                          ? AppTheme.accessibleGreen
                                          : _textMuted,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _copiedMessageId == msg.id
                                          ? 'Copied'.tr(context)
                                          : 'Copy'.tr(context),
                                      style: TextStyle(
                                        color: _copiedMessageId == msg.id
                                            ? AppTheme.accessibleGreen
                                            : _textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (!isCoach) ...[
            const SizedBox(width: 40),
          ] else ...[
            const SizedBox(width: 40),
          ],
        ],
      ),
    );
  }

  Widget _buildInputDock() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: TopLitSurface(
        borderRadius: 28,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        backgroundColor: AppTheme.shellSurface,
        shadows: const <BoxShadow>[],
        child: Row(
          children: [
            IconButton(
              key: const Key('mic_recording_toggle'),
              icon: const Icon(
                Icons.mic_none_rounded,
                color: _textMuted,
                size: 21,
              ),
              onPressed: () {
                HapticService.light();
                _startVoiceRecording();
              },
              tooltip: 'Voice Input'.tr(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: TextField(
                  controller: _messageController,
                  maxLines: null,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    labelText: 'Write a message...'.tr(),
                    hintText: 'Write a message...'.tr(),
                    hintStyle: const TextStyle(color: _textMuted, fontSize: 14),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            CyraFocusableTap(
              semanticLabel: 'Send'.tr(),
              liveStatusLabel: _isSending ? 'Sending'.tr(context) : null,
              useMaterialInk: true,
              exposeDisabledSemantics: true,
              enforceMinTargetSize: false,
              borderRadius: BorderRadius.circular(20),
              customBorder: const CircleBorder(),
              onTap: (_hasInputText && !_isSending)
                  ? () {
                      final text = _messageController.text;
                      if (text.trim().isNotEmpty) {
                        HapticService.selection();
                        _sendMessage(text);
                      }
                    }
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (_isSending || _hasInputText)
                      ? AppTheme.blueAccent
                      : AppTheme.shellSurfaceAlt,
                ),
                child: _isSending
                    ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                          semanticsLabel: 'Sending'.tr(context),
                        ),
                      )
                    : Icon(
                        Icons.arrow_upward_rounded,
                        color: _hasInputText ? Colors.white : _textMuted,
                        size: 19,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoachThinkingPill extends StatefulWidget {
  const _CoachThinkingPill();

  @override
  State<_CoachThinkingPill> createState() => _CoachThinkingPillState();
}

class _CoachThinkingPillState extends State<_CoachThinkingPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _pulseController.stop();
      _pulseController.value = 0.6;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final opacity = 0.35 + (0.65 * _pulseController.value);
              return Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.blueAccent.withValues(alpha: opacity),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          const Text(
            'Analyzuji tvou telemetrii...',
            style: TextStyle(
              color: AppTheme.shellText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PulsingSoundwave extends StatefulWidget {
  const _PulsingSoundwave({required this.colors});
  final List<Color> colors;

  @override
  State<_PulsingSoundwave> createState() => _PulsingSoundwaveState();
}

class _PulsingSoundwaveState extends State<_PulsingSoundwave>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
      _controller.value = 0.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        return _PulsingBar(
          controller: _controller,
          index: index,
          color: widget.colors[index % widget.colors.length],
        );
      }),
    );
  }
}

class _PulsingBar extends StatelessWidget {
  const _PulsingBar({
    required this.controller,
    required this.index,
    required this.color,
  });

  final AnimationController controller;
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double phaseOffset = index * 0.4;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final double value = math.sin(
          (controller.value * 2.0 * math.pi) + phaseOffset,
        );
        final double height = 4.0 + 12.0 * (0.5 + 0.5 * value);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          width: 3,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      },
    );
  }
}

class _LiveVoiceRecordingModal extends StatefulWidget {
  const _LiveVoiceRecordingModal({
    required this.voiceService,
    required this.localeId,
    this.customSimulatedTranscript,
    required this.onComplete,
  });

  final VoiceCoachService voiceService;
  final String localeId;
  final String? customSimulatedTranscript;
  final ValueChanged<String> onComplete;

  @override
  State<_LiveVoiceRecordingModal> createState() =>
      _LiveVoiceRecordingModalState();
}

class _LiveVoiceRecordingModalState extends State<_LiveVoiceRecordingModal>
    with SingleTickerProviderStateMixin {
  late AnimationController _waveController;
  StreamSubscription<String>? _partialSub;
  String _currentTranscript = '';
  bool _isListening = true;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    // Start listening
    _startListening();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _waveController.stop();
      _waveController.value = 0.0;
    } else if (!_waveController.isAnimating) {
      _waveController.repeat();
    }
  }

  Future<void> _startListening({bool isRetry = false}) async {
    final prevSub = _partialSub;
    _partialSub = null;
    if (prevSub != null) {
      unawaited(prevSub.cancel());
    }
    if (isRetry) {
      if (!mounted) return;
      setState(() {
        _currentTranscript = '';
        _isListening = true;
      });
    }

    // Subscribe to partial results for live transcript display
    _partialSub = widget.voiceService.partialResults.listen((partial) {
      if (mounted) {
        setState(() => _currentTranscript = partial);
      }
    });

    // Listen with no content-set timeout; user controls Stop/Cancel manually.
    final result = await widget.voiceService.listen(
      localeId: widget.localeId,
      customSimulatedTranscript: widget.customSimulatedTranscript,
    );

    final activeSub = _partialSub;
    _partialSub = null;
    if (activeSub != null) {
      unawaited(activeSub.cancel());
    }
    if (!mounted) return;

    setState(() {
      if (result != null && result.trim().isNotEmpty) {
        _currentTranscript = result.trim();
      }
      _isListening = false;
    });
  }

  @override
  void dispose() {
    _waveController.dispose();
    _partialSub?.cancel();
    widget.voiceService.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trimmedTranscript = _currentTranscript.trim();
    final statusText = _isListening
        ? 'Listening...'.tr(context)
        : (trimmedTranscript.isNotEmpty
              ? 'Review transcript'.tr(context)
              : 'No speech detected. Tap Retry to try again.'.tr(context));

    return CyraCard(
      elevation: CyraElevation.e3,

      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Semantics(
            header: true,
            headingLevel: 2,
            liveRegion: true,
            container: true,
            child: Text(
              statusText,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Animated Waveform
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(7, (index) {
              final double phaseOffset = index * 0.3;
              return AnimatedBuilder(
                animation: _waveController,
                builder: (context, child) {
                  final double value = math.sin(
                    (_waveController.value * 2.0 * math.pi) + phaseOffset,
                  );
                  final double height = _isListening
                      ? 10.0 + 40.0 * (0.5 + 0.5 * value)
                      : 10.0; // Collapse bars when done
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: 4,
                    height: height,
                    decoration: BoxDecoration(
                      color: AppTheme.blueAccent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                },
              );
            }),
          ),
          const SizedBox(height: 24),
          Semantics(
            liveRegion: true,
            container: true,
            child: Text(
              trimmedTranscript.isEmpty ? '...' : trimmedTranscript,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 14,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_isListening)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () {
                    HapticService.selection();
                    widget.voiceService.cancel();
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Cancel'.tr(context),
                    style: const TextStyle(color: AppTheme.shellMuted),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accessibleBlue,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    HapticService.selection();
                    widget.voiceService.stop();
                  },
                  child: Text('Stop'.tr(context)),
                ),
              ],
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () {
                    HapticService.selection();
                    widget.voiceService.cancel();
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Cancel'.tr(context),
                    style: const TextStyle(color: AppTheme.shellMuted),
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    HapticService.selection();
                    _startListening(isRetry: true);
                  },
                  child: Text('Retry'.tr(context)),
                ),
                if (trimmedTranscript.isNotEmpty)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accessibleBlue,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(context).pop();
                      widget.onComplete(trimmedTranscript);
                    },
                    child: Text('Send'.tr(context)),
                  ),
              ],
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
