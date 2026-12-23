import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';

class RosterMember {
  final String id;
  final String name;
  final String avatar;
  final int level;
  final String role;
  final bool isRunningLive;
  final int currentHeartRate;
  final String lastActivityTitle;
  int kudosReceived;

  RosterMember({
    required this.id,
    required this.name,
    required this.avatar,
    required this.level,
    required this.role,
    required this.isRunningLive,
    this.currentHeartRate = 0,
    required this.lastActivityTitle,
    this.kudosReceived = 0,
  });
}

class ChatMessage {
  final String senderName;
  final String senderRole;
  final String senderAvatar;
  final String messageText;
  final DateTime timestamp;
  final bool isSystemLog;
  final String? activityType;

  ChatMessage({
    required this.senderName,
    required this.senderRole,
    required this.senderAvatar,
    required this.messageText,
    required this.timestamp,
    this.isSystemLog = false,
    this.activityType,
  });
}

class KudosParticle {
  double x;
  double y;
  double vx;
  double vy;
  Color color;
  double size;
  double alpha;

  KudosParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.size,
    required this.alpha,
  });
}

class TeamRosterScreen extends StatefulWidget {
  const TeamRosterScreen({
    super.key,
    this.initialMembers = const <RosterMember>[],
    this.initialMessages = const <ChatMessage>[],
  });

  final List<RosterMember> initialMembers;
  final List<ChatMessage> initialMessages;

  @override
  State<TeamRosterScreen> createState() => _TeamRosterScreenState();
}

class _TeamRosterScreenState extends State<TeamRosterScreen>
    with TickerProviderStateMixin {
  // EKG pulsing controller (pauses automatically when obscured)
  final ValueNotifier<double> _pulseCycleNotifier = ValueNotifier<double>(0.0);
  AnimationController? _ekgController;

  // Active Kudos particles
  final List<KudosParticle> _particles = <KudosParticle>[];
  final ValueNotifier<int> _particleTickNotifier = ValueNotifier<int>(0);
  AnimationController? _particleController;

  late final List<RosterMember> _members;

  // Chat Room state
  late final List<ChatMessage> _messages;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isTyping = false;
  String _typingName = '';

  @override
  void initState() {
    super.initState();
    _members = List<RosterMember>.from(widget.initialMembers);
    _messages = List<ChatMessage>.from(widget.initialMessages);

    // Ticker-backed EKG pulse (zero root rebuilds, pauses when obscured)
    if (_members.any((m) => m.isRunningLive)) {
      _ekgController =
          AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 5000),
          )..addListener(() {
            _pulseCycleNotifier.value =
                (_ekgController?.value ?? 0.0) * math.pi * 2;
          });
    }

    // Ticker-backed particle loop (only runs while particles exist)
    _particleController =
        AnimationController(vsync: this, duration: const Duration(seconds: 1))
          ..addListener(() {
            if (_particles.isEmpty) {
              _particleController?.stop();
              return;
            }
            for (final p in _particles) {
              p.x += p.vx;
              p.y += p.vy;
              p.vy += 0.12; // gravity
              p.alpha -= 0.024;
              if (p.alpha < 0.0) p.alpha = 0.0;
            }
            _particles.removeWhere((p) => p.alpha <= 0.0);
            _particleTickNotifier.value++;
            if (_particles.isEmpty) {
              _particleController?.stop();
            }
          });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ekgController?.stop();
    } else if (_ekgController != null && !_ekgController!.isAnimating) {
      _ekgController!.repeat();
    }
  }

  @override
  void dispose() {
    _ekgController?.dispose();
    _particleController?.dispose();
    _pulseCycleNotifier.dispose();
    _particleTickNotifier.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _spawnKudosExplosion(Offset globalPosition, RosterMember member) {
    if (_particleController != null &&
        !_particleController!.isAnimating &&
        !MediaQuery.disableAnimationsOf(context)) {
      _particleController!.repeat();
    }
    _particleTickNotifier.value++;
    setState(() {
      member.kudosReceived++;
      _messages.add(
        ChatMessage(
          senderName: 'Vy',
          senderRole: 'Vyzyvatel',
          senderAvatar: 'V',
          messageText: '${'You sent Kudos to'.tr()} ${member.name}!',
          timestamp: DateTime.now(),
          isSystemLog: true,
          activityType: 'running',
        ),
      );
    });

    _scrollToBottom();
    HapticService.success();

    // Spawn 16 colorful particles at local tapping location
    final random = math.Random();
    final colors = [
      const Color(0xFF38BDF8),
      const Color(0xFFEF4444),
      const Color(0xFFFFB703),
      const Color(0xFF10B981),
      const Color(0xFFA855F7),
    ];

    for (int i = 0; i < 16; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final speed = 2.0 + random.nextDouble() * 5.0;
      _particles.add(
        KudosParticle(
          x: globalPosition.dx,
          y: globalPosition.dy,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed - 2.0, // slight upward velocity bias
          color: colors[random.nextInt(colors.length)],
          size: 4.0 + random.nextDouble() * 8.0,
          alpha: 1.0,
        ),
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendUserMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final userMsg = ChatMessage(
      senderName: 'Vy',
      senderRole: 'Atlet',
      senderAvatar: 'V',
      messageText: text,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMsg);
      _messageController.clear();
      _isTyping = true;
      _typingName = 'Lucie K.';
    });

    _scrollToBottom();
    HapticService.success();

    // Trigger typing response simulation
    Timer(const Duration(seconds: 2), () {
      if (!mounted) return;

      final replyMsg = ChatMessage(
        senderName: 'Lucie K.',
        senderRole: 'Ultra Runner',
        senderAvatar: 'L',
        messageText: 'Super running! 👍'.tr(),
        timestamp: DateTime.now(),
      );

      setState(() {
        _messages.add(replyMsg);
        _isTyping = false;
      });
      _scrollToBottom();
    });
  }

  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _inkTertiary = Color(0xFF8E8E93);
  static const Color _accentGreen = Color(0xFF248A3D);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bgGrouped,
        body: Stack(
          children: [
            Positioned.fill(
              child: Column(
                children: [
                  _buildHeader(),
                  _buildTabBar(),
                  Expanded(
                    child: TabBarView(
                      children: [_buildRosterList(), _buildChatAndLogsView()],
                    ),
                  ),
                ],
              ),
            ),
            // Kudos particles rendering overlay
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<int>(
                  valueListenable: _particleTickNotifier,
                  builder: (context, _, _) {
                    if (_particles.isEmpty) return const SizedBox.shrink();
                    return RepaintBoundary(
                      child: CustomPaint(
                        painter: _KudosParticlePainter(particles: _particles),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E5EA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TabBar(
        onTap: (_) => HapticService.selection(),
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: _inkPrimary,
        unselectedLabelColor: _inkSecondary,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        indicator: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: _cardSurface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        tabs: [
          Tab(text: 'Squad Live'.tr()),
          Tab(text: 'Club Chat & Logs'.tr()),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final liveCount = _members.where((m) => m.isRunningLive).length;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Back'.tr(),
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _inkPrimary,
              ),
              onPressed: () {
                HapticService.selection();
                Navigator.of(context).pop();
              },
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: const Text(
                  'TÝMOVÝ SQUAD ROSTER',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _inkPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: _cardSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: liveCount > 0 ? _accentGreen : _inkTertiary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$liveCount LIVE',
                    style: const TextStyle(
                      color: _inkPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRosterList() {
    if (_members.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.groups_outlined,
                size: 64,
                color: _inkTertiary.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 16),
              const Text(
                'Žádní členové týmu',
                style: TextStyle(
                  color: _inkPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sdílejte svůj QR kód nebo profil a propojte se s reálními atlety.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _inkSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _members.length,
      itemBuilder: (context, idx) {
        final member = _members[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: member.isRunningLive
                  ? _accentGreen.withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: 0.06),
              width: member.isRunningLive ? 1.4 : 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Avatar + Live Pulse Ring
              _buildAvatarWidget(member),
              const SizedBox(width: 14),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            member.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _inkPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _bgGrouped,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Lvl {level}'.trWith({'level': member.level}),
                            style: const TextStyle(
                              color: _inkSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      member.isRunningLive ? 'PRÁVĚ BĚŽÍ' : 'Naposledy aktivní',
                      style: TextStyle(
                        color: member.isRunningLive
                            ? _accentGreen
                            : _inkTertiary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      member.lastActivityTitle,
                      style: const TextStyle(
                        color: _inkSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Kudos interaction or Biometrics
              _buildActionWidget(member),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvatarWidget(RosterMember member) {
    if (!member.isRunningLive) {
      return Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _bgGrouped,
          border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        ),
        child: Center(
          child: Text(
            member.avatar,
            style: const TextStyle(
              color: _inkPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        ValueListenableBuilder<double>(
          valueListenable: _pulseCycleNotifier,
          builder: (context, pulseCycle, child) => Transform.scale(
            scale: 1.0 + (math.sin(pulseCycle) * 0.15),
            child: child,
          ),
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _accentGreen.withValues(alpha: 0.12),
              border: Border.all(
                color: _accentGreen.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
          ),
        ),
        Container(
          width: 52,
          height: 52,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _accentGreen,
          ),
          child: Center(
            child: Text(
              member.avatar,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionWidget(RosterMember member) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (member.isRunningLive) ...[
          Row(
            children: [
              const Icon(
                Icons.favorite_rounded,
                color: Color(0xFFFF2D55),
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                '${member.currentHeartRate} BPM',
                style: const TextStyle(
                  color: _inkPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 60,
            height: 18,
            child: RepaintBoundary(
              child: ValueListenableBuilder<double>(
                valueListenable: _pulseCycleNotifier,
                builder: (context, pulseCycle, _) =>
                    CustomPaint(painter: _EKGWavePainter(cycle: pulseCycle)),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        Builder(
          builder: (context) {
            return ElevatedButton.icon(
              onPressed: () {
                final renderBox = context.findRenderObject() as RenderBox?;
                if (renderBox != null) {
                  final localCenter = Offset(
                    renderBox.size.width / 2,
                    renderBox.size.height / 2,
                  );
                  final globalPos = renderBox.localToGlobal(localCenter);
                  _spawnKudosExplosion(globalPos, member);
                }
              },
              icon: const Icon(Icons.thumb_up_rounded, size: 12),
              label: Text(
                '${member.kudosReceived}',
                style: const TextStyle(
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: member.isRunningLive
                    ? _accentGreen.withValues(alpha: 0.14)
                    : _bgGrouped,
                foregroundColor: member.isRunningLive
                    ? _accentGreen
                    : _inkPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: member.isRunningLive
                        ? _accentGreen.withValues(alpha: 0.3)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildChatAndLogsView() {
    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 40,
                          color: _inkTertiary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Žádné týmové zprávy',
                          style: TextStyle(
                            color: _inkPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Napište první zprávu svým týmovým parťákům níže.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _inkSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount: _messages.length,
                  itemBuilder: (context, idx) {
                    final message = _messages[idx];
                    return _buildChatMessageItem(message);
                  },
                ),
        ),
        if (_isTyping)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(_accentGreen),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$_typingName ${'is typing...'.tr()}',
                  style: const TextStyle(
                    color: _inkSecondary,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        _buildChatInputRow(),
      ],
    );
  }

  Widget _buildChatMessageItem(ChatMessage message) {
    if (message.isSystemLog) {
      final isRun = message.activityType == 'running';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Icon(
                isRun
                    ? Icons.directions_run_rounded
                    : Icons.directions_bike_rounded,
                color: isRun ? const Color(0xFFFF5E3A) : _accentGreen,
                size: 16,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message.messageText,
                  style: const TextStyle(
                    color: _inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isUser = message.senderName == 'Vy' || message.senderName == 'You';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: _accentGreen,
              ),
              child: Center(
                child: Text(
                  message.senderAvatar,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (!isUser)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      '${message.senderName} (${message.senderRole.tr()})',
                      style: const TextStyle(
                        color: _inkSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? _accentGreen : _cardSurface,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isUser ? 16 : 4),
                      bottomRight: Radius.circular(isUser ? 4 : 16),
                    ),
                    border: Border.all(
                      color: isUser
                          ? _accentGreen
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Text(
                    message.messageText.tr(),
                    style: TextStyle(
                      color: isUser ? Colors.white : _inkPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _cardSurface,
                border: Border.all(color: Colors.black.withValues(alpha: 0.1)),
              ),
              child: Center(
                child: Text(
                  message.senderAvatar,
                  style: const TextStyle(
                    color: _inkPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChatInputRow() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      decoration: BoxDecoration(
        color: _cardSurface,
        border: Border(
          top: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: _bgGrouped,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
              ),
              child: TextField(
                controller: _messageController,
                style: const TextStyle(color: _inkPrimary, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Write a message...'.tr(),
                  hintStyle: const TextStyle(color: _inkTertiary, fontSize: 13),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _sendUserMessage(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Send'.tr(),
            onPressed: _sendUserMessage,
            icon: const Icon(Icons.send_rounded),
            color: Colors.white,
            style: IconButton.styleFrom(
              backgroundColor: _accentGreen,
              shape: const CircleBorder(),
              padding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }
}

class _EKGWavePainter extends CustomPainter {
  final double cycle;

  _EKGWavePainter({required this.cycle});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF10B981)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    final path = Path();
    path.moveTo(0, size.height / 2);

    for (double x = 0; x <= size.width; x += 1.0) {
      final relativeX = x / size.width;
      double y = size.height / 2;

      final pos = (relativeX * math.pi * 3 - cycle) % (math.pi * 2);
      if (pos >= 0.0 && pos <= 0.8) {
        y -= math.sin(pos * (math.pi / 0.8)) * (size.height * 0.65);
      } else if (pos > 0.8 && pos <= 1.4) {
        y += math.sin((pos - 0.8) * (math.pi / 0.6)) * (size.height * 0.4);
      }

      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EKGWavePainter oldDelegate) =>
      oldDelegate.cycle != cycle;
}

class _KudosParticlePainter extends CustomPainter {
  final List<KudosParticle> particles;

  _KudosParticlePainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final p in particles) {
      paint.color = p.color.withValues(alpha: p.alpha * 0.18);
      canvas.drawCircle(Offset(p.x, p.y), p.size * 1.75, paint);

      paint.color = p.color.withValues(alpha: p.alpha * 0.30);
      canvas.drawCircle(Offset(p.x, p.y), p.size * 1.35, paint);

      paint.color = p.color.withValues(alpha: p.alpha);
      canvas.drawCircle(Offset(p.x, p.y), p.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _KudosParticlePainter oldDelegate) =>
      particles.isNotEmpty || oldDelegate.particles.isNotEmpty;
}
