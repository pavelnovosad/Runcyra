part of 'gym_anatomy_atlas_screen.dart';

extension _GymAnatomyAcademyPart on _GymAnatomyAtlasScreenState {
  // ══════════════════════════════════════════════════════════════════════════════
  // 📚 MYGROWTH ACADEMY WIDGETS (app.mygrowth.one Inspiration)
  // ══════════════════════════════════════════════════════════════════════════════

  Widget _buildMyGrowthAcademyPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // MyGrowth Header Banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF5AC8FA).withValues(alpha: 0.12),
                const Color(0xFFBD00FF).withValues(alpha: 0.12),
                Colors.black45,
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF5AC8FA).withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF5AC8FA).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF5AC8FA)),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Color(0xFF5AC8FA),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'MYGROWTH AKADEMIE'.tr(),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'MICROLEARNING'.tr(),
                          style: const TextStyle(
                            color: Color(0xFFFFD700),
                            fontSize: 7,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '2minutové interaktivní mini-lekce, vědecká fakta a gamifikované kvízy.',
                      style: TextStyle(color: _textMuted, fontSize: 8.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Sub-tabs for MyGrowth: 0 = Lekce, 1 = Kvíz, 2 = Fakta
        Row(
          children: [
            _buildMyGrowthSubTab(0, '📚 MINI-LEKCE (5)'),
            const SizedBox(width: 6),
            _buildMyGrowthSubTab(1, '🧠 KVÍZ (5)'),
            const SizedBox(width: 6),
            _buildMyGrowthSubTab(2, '🔬 FAKTA'),
          ],
        ),
        const SizedBox(height: 14),

        // View router
        if (_myGrowthTab == 0)
          _buildMyGrowthLessonView()
        else if (_myGrowthTab == 1)
          _buildMyGrowthQuizView()
        else
          _buildFunFactsView(),
      ],
    );
  }

  Widget _buildMyGrowthSubTab(int tabIndex, String label) {
    final bool active = _myGrowthTab == tabIndex;
    return Expanded(
      child: CyraFocusableTap(
        useMaterialInk: true,
        expand: true,
        semanticRole: SemanticsRole.tab,
        selected: active,
        borderRadius: BorderRadius.circular(8),
        onTap: () => _setAtlasState(() => _myGrowthTab = tabIndex),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF5AC8FA).withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? const Color(0xFF5AC8FA) : Colors.white10,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : _textMuted,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMyGrowthLessonView() {
    final lesson = _myGrowthLessons[_activeLessonIndex];
    final slides = lesson['slides'] as List<dynamic>;
    final currentSlide = slides[_activeLessonStep];
    final Color accent = lesson['accent'] as Color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Horizontal Lesson Selector
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(_myGrowthLessons.length, (idx) {
              final item = _myGrowthLessons[idx];
              final isSel = _activeLessonIndex == idx;
              final Color col = item['accent'] as Color;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: CyraFocusableTap(
                  useMaterialInk: true,
                  selected: isSel,
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    _setAtlasState(() {
                      _activeLessonIndex = idx;
                      _activeLessonStep = 0;
                      _selectedMuscleKey = item['targetMuscle'] as String;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSel
                          ? col.withValues(alpha: 0.18)
                          : Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isSel ? col : Colors.white10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item['icon'] as IconData,
                          color: isSel ? col : _textMuted,
                          size: 12,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Lekce ${idx + 1}',
                          style: TextStyle(
                            color: isSel ? Colors.white : _textMuted,
                            fontSize: 8.5,
                            fontWeight: isSel
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 12),

        // Active Lesson Card (MyGrowth Style Card)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Badge & Step Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: accent.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      currentSlide['badge']!,
                      style: TextStyle(
                        color: accent,
                        fontSize: 7,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        color: _textMuted,
                        size: 10,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        lesson['duration'] as String,
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 7.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Progress Dots
              Row(
                children: List.generate(slides.length, (sIdx) {
                  final isDone = sIdx <= _activeLessonStep;
                  return Expanded(
                    child: Container(
                      height: 3,
                      margin: EdgeInsets.only(
                        right: sIdx < slides.length - 1 ? 4 : 0,
                      ),
                      decoration: BoxDecoration(
                        color: isDone ? accent : Colors.white12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),

              // Title
              Text(
                currentSlide['heading']!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),

              // Body text
              Text(
                currentSlide['body']!,
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 10.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),

              // Key Takeaway Box (app.mygrowth.one pattern)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('💡', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'KLÍČOVÝ POZNATEK:',
                            style: TextStyle(
                              color: accent,
                              fontSize: 7,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currentSlide['highlight']!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Navigation & 3D Focus Action
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Previous button
                  if (_activeLessonStep > 0)
                    CyraFocusableTap(
                      useMaterialInk: true,
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        _setAtlasState(() => _activeLessonStep--);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.arrow_back_ios_rounded,
                              color: Colors.white70,
                              size: 9,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'ZPĚT',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const SizedBox.shrink(),

                  Row(
                    children: [
                      // Focus 3D Model button
                      CyraFocusableTap(
                        useMaterialInk: true,
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          _setAtlasState(() {
                            _selectedMuscleKey =
                                lesson['targetMuscle'] as String;
                            _isIsolateMode = true;
                            _explodeFactor = 0.35;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '🎯 Zaostřeno na sval: ${_muscleDatabase[_selectedMuscleKey]!['name']}',
                              ),
                              backgroundColor: accent,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: accent),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.visibility_rounded,
                                color: accent,
                                size: 10,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'UKÁZAT V 3D',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Next / Finish button
                      CyraFocusableTap(
                        useMaterialInk: true,
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          _setAtlasState(() {
                            if (_activeLessonStep < slides.length - 1) {
                              _activeLessonStep++;
                            } else {
                              // Finished lesson!
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    '🎉 Lekce dokončena! Získáváte +50 XP a akademický odznak anatomie.',
                                  ),
                                  backgroundColor: Color(0xFF39FF14),
                                ),
                              );
                              _activeLessonStep = 0;
                              if (_activeLessonIndex <
                                  _myGrowthLessons.length - 1) {
                                _activeLessonIndex++;
                              }
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [accent, accent.withValues(alpha: 0.8)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.3),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _activeLessonStep < slides.length - 1
                                    ? 'DALŠÍ KROK'
                                    : 'DOKONČIT (+50 XP)',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward_ios_rounded,
                                color: Colors.black,
                                size: 9,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMyGrowthQuizView() {
    final question = _myGrowthQuiz[_quizQuestionIndex];
    final options = question['options'] as List<dynamic>;
    final int correctIdx = question['correctIndex'] as int;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF5AC8FA).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Question Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'OTÁZKA ${_quizQuestionIndex + 1} Z ${_myGrowthQuiz.length}',
                style: const TextStyle(
                  color: Color(0xFF5AC8FA),
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFFFFD700)),
                ),
                child: Text(
                  'SKÓRE: $_quizScore SPRÁVNĚ',
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 7,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Question Text
          Text(
            question['question'] as String,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),

          // Options List
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Column(
              children: List.generate(options.length, (optIdx) {
                final optText = options[optIdx] as String;
                final isSelected = _quizSelectedOption == optIdx;
                final isCorrect = optIdx == correctIdx;

                Color btnBg = Colors.white.withValues(alpha: 0.02);
                Color btnBorder = Colors.white10;
                Color textColor = _textWhite;

                if (_quizAnswerSubmitted) {
                  if (isCorrect) {
                    btnBg = const Color(0xFF39FF14).withValues(alpha: 0.2);
                    btnBorder = const Color(0xFF39FF14);
                    textColor = const Color(0xFF39FF14);
                  } else if (isSelected && !isCorrect) {
                    btnBg = const Color(0xFFFF2A85).withValues(alpha: 0.2);
                    btnBorder = const Color(0xFFFF2A85);
                    textColor = const Color(0xFFFF2A85);
                  }
                } else if (isSelected) {
                  btnBg = const Color(0xFF5AC8FA).withValues(alpha: 0.15);
                  btnBorder = const Color(0xFF5AC8FA);
                  textColor = const Color(0xFF5AC8FA);
                }

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Semantics(
                    checked: isSelected,
                    selected: isSelected,
                    inMutuallyExclusiveGroup: true,
                    enabled: !_quizAnswerSubmitted,
                    child: InkWell(
                      onTap: _quizAnswerSubmitted
                          ? null
                          : () {
                              _setAtlasState(() {
                                _quizSelectedOption = optIdx;
                                _quizAnswerSubmitted = true;
                                if (optIdx == correctIdx) {
                                  _quizScore++;
                                }
                                // Highlight tested muscle on 3D canvas
                                _selectedMuscleKey =
                                    question['targetMuscle'] as String;
                              });
                            },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: btnBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: btnBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: btnBorder.withValues(alpha: 0.2),
                                border: Border.all(color: btnBorder),
                              ),
                              child: Text(
                                String.fromCharCode(65 + optIdx),
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                optText,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (_quizAnswerSubmitted && isCorrect)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: Color(0xFF39FF14),
                                size: 14,
                              ),
                            if (_quizAnswerSubmitted &&
                                isSelected &&
                                !isCorrect)
                              const Icon(
                                Icons.cancel_rounded,
                                color: Color(0xFFFF2A85),
                                size: 14,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Explanation & Next Button
          if (_quizAnswerSubmitted) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF5AC8FA).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF5AC8FA).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFF5AC8FA),
                        size: 12,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'VĚDECKÉ VYSVĚTLENÍ:',
                        style: TextStyle(
                          color: Color(0xFF5AC8FA),
                          fontSize: 7,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    question['explanation'] as String,
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 9,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Highlight in 3D
                CyraFocusableTap(
                  useMaterialInk: true,
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    _setAtlasState(() {
                      _selectedMuscleKey = question['targetMuscle'] as String;
                      _isIsolateMode = true;
                      _explodeFactor = 0.35;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.threed_rotation_rounded,
                          color: Color(0xFF5AC8FA),
                          size: 11,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'UKÁZAT SVAL V 3D',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Next question or restart
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5AC8FA),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () {
                    _setAtlasState(() {
                      if (_quizQuestionIndex < _myGrowthQuiz.length - 1) {
                        _quizQuestionIndex++;
                        _quizSelectedOption = null;
                        _quizAnswerSubmitted = false;
                      } else {
                        // Reset quiz
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '🏆 Kvíz dokončen! Výsledek: $_quizScore z ${_myGrowthQuiz.length} správně.',
                            ),
                            backgroundColor: const Color(0xFF5AC8FA),
                          ),
                        );
                        _quizQuestionIndex = 0;
                        _quizScore = 0;
                        _quizSelectedOption = null;
                        _quizAnswerSubmitted = false;
                      }
                    });
                  },
                  child: Text(
                    _quizQuestionIndex < _myGrowthQuiz.length - 1
                        ? 'DALŠÍ OTÁZKA'
                        : 'DOKONČIT KVÍZ',
                    style: const TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFunFactsView() {
    return Column(
      children: _dailyFunFacts.map((f) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFFFD700).withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      f['tag']!,
                      style: const TextStyle(
                        color: Color(0xFFFFD700),
                        fontSize: 7,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '🧬 BIOMECHANIKA'.tr(),
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 7,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                f['title']!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                f['fact']!,
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 9.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _showExerciseSimulatorModal(Map<String, dynamic> ex) {
    _setAtlasState(() {
      _activeExerciseAnimationKey = ex['target'] as String;
      _exerciseRepPhase = 0.0;
      _exerciseAutoPlay = true;
      _gaitAutoPlay = false; // pause gait
      _explodeFactor = 0.0; // reset explode
    });

    final targetMuscleCz = _muscleDatabase[ex['target'] as String]!['name']!
        .split(' (')
        .first;
    final String exerciseName = ex['name'] as String;

    showCyraModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                final double repPercent = _exerciseRepPhase * 100.0;

                // Generate clinical details based on exercise
                String respiratoryPattern =
                    'NÁDECH při klesání • VÝDECH při záběru';
                String clinicalRisk =
                    'Riziko zranění spodních zad při ohýbání bederní páteře.';
                List<String> checklist = [
                  'Hlava v prodloužení páteře: AKTIVNÍ',
                  'Držení plochých zad: AKTIVNÍ (OK)',
                  'Střed těla zpevněný: AKTIVNÍ',
                ];

                if (exerciseName.toLowerCase().contains('klik') ||
                    exerciseName.toLowerCase().contains('pushup')) {
                  respiratoryPattern = 'NÁDECH dolů • VÝDECH při tlaku nahoru';
                  clinicalRisk =
                      'Riziko přetížení ramen a beder při propadu pánve.';
                  checklist = [
                    'Tělo v jedné přímce: AKTIVNÍ (OK)',
                    'Lokty pod úhlem 45°: AKTIVNÍ',
                    'Zpevněné jádro (core): AKTIVNÍ',
                  ];
                } else if (exerciseName.toLowerCase().contains('shyb') ||
                    exerciseName.toLowerCase().contains('pullup')) {
                  respiratoryPattern =
                      'NÁDECH dole • VÝDECH při přítahu nahoru';
                  clinicalRisk =
                      'Riziko namožení trapézů při vytahování ramen k uším.';
                  checklist = [
                    'Aktivace lopatek (deprese): AKTIVNÍ (OK)',
                    'Lokty směřují dolů: AKTIVNÍ',
                    'Bez švihu tělem: AKTIVNÍ',
                  ];
                } else if (exerciseName.toLowerCase().contains('plank')) {
                  respiratoryPattern =
                      'KONTROLOVANÉ HLUBOKÉ DÝCHÁNÍ (brániční)';
                  clinicalRisk =
                      'Riziko bolesti beder při povolení břišních svalů.';
                  checklist = [
                    'Lokty kolmo pod rameny: AKTIVNÍ (OK)',
                    'Pánev v neutrální pozici: AKTIVNÍ',
                    'Hlava zatažená (brada vzad): AKTIVNÍ',
                  ];
                }

                return Container(
                  height: MediaQuery.of(context).size.height * 0.85,
                  decoration: const BoxDecoration(
                    color: Color(0xFF0B0F19),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                    border: Border(
                      top: BorderSide(color: _neonCyan, width: 2.0),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top Drag Handle & Title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  headingLevel: 3,
                                  child: Text(
                                    '3D DIAGNOSTIKA: ${exerciseName.toUpperCase()}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Primární zatížení: $targetMuscleCz',
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close'.tr(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: _textMuted,
                              size: 20,
                            ),
                            onPressed: () {
                              _setAtlasState(() {
                                _activeExerciseAnimationKey = null;
                              });
                              Navigator.pop(context);
                            },
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white10, height: 16),

                      // Large 3D Kinematic Canvas (interactive rotation)
                      Expanded(
                        child: Stack(
                          children: [
                            // Border Outline
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white10),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: GestureDetector(
                                    onScaleStart: _supportsEmbeddedModels
                                        ? null
                                        : (details) {
                                            _baseScale = _cameraScale;
                                          },
                                    onScaleUpdate: _supportsEmbeddedModels
                                        ? null
                                        : (details) {
                                            _setAtlasState(() {
                                              if (details.pointerCount == 1) {
                                                _rotationAngle +=
                                                    details.focalPointDelta.dx *
                                                    0.012;
                                                _rotationAngleX +=
                                                    details.focalPointDelta.dy *
                                                    0.012;
                                                _rotationAngleX =
                                                    _rotationAngleX.clamp(
                                                      -math.pi / 2.5,
                                                      math.pi / 2.5,
                                                    );
                                              } else if (details.pointerCount ==
                                                  2) {
                                                _cameraScale =
                                                    (_baseScale * details.scale)
                                                        .clamp(0.5, 2.2);
                                              }
                                            });
                                            setModalState(
                                              () {},
                                            ); // update modal state
                                          },
                                    child: _buildModelViewer(height: 500),
                                  ),
                                ),
                              ),
                            ),

                            // Floating presets
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _buildPresetButton('ZEPŘEDU', 0.0, 0.0),
                                  const SizedBox(height: 6),
                                  _buildPresetButton('ZEZADU', math.pi, 0.0),
                                  const SizedBox(height: 6),
                                  _buildPresetButton(
                                    'Z BOKU',
                                    math.pi / 2,
                                    0.0,
                                  ),
                                ],
                              ),
                            ),

                            // Single-pointer camera orbit and zoom controls
                            if (!_supportsEmbeddedModels)
                              Positioned(
                                bottom: 10,
                                right: 10,
                                child: SinglePointerOrbitControls(
                                  visualSize: 28,
                                  minTargetSize: 44,
                                  onRotateLeft: () {
                                    _setAtlasState(
                                      () => _rotationAngle -= 0.28,
                                    );
                                    setModalState(() {});
                                  },
                                  onRotateRight: () {
                                    _setAtlasState(
                                      () => _rotationAngle += 0.28,
                                    );
                                    setModalState(() {});
                                  },
                                  onTiltUp: () {
                                    _setAtlasState(
                                      () => _rotationAngleX =
                                          (_rotationAngleX - 0.20).clamp(
                                            -math.pi / 2.5,
                                            math.pi / 2.5,
                                          ),
                                    );
                                    setModalState(() {});
                                  },
                                  onTiltDown: () {
                                    _setAtlasState(
                                      () => _rotationAngleX =
                                          (_rotationAngleX + 0.20).clamp(
                                            -math.pi / 2.5,
                                            math.pi / 2.5,
                                          ),
                                    );
                                    setModalState(() {});
                                  },
                                  onZoomIn: () {
                                    _setAtlasState(
                                      () => _cameraScale = (_cameraScale + 0.2)
                                          .clamp(0.5, 2.2),
                                    );
                                    setModalState(() {});
                                  },
                                  onZoomOut: () {
                                    _setAtlasState(
                                      () => _cameraScale = (_cameraScale - 0.2)
                                          .clamp(0.5, 2.2),
                                    );
                                    setModalState(() {});
                                  },
                                  onReset: () {
                                    _setAtlasState(() {
                                      _rotationAngle = 0.0;
                                      _rotationAngleX = 0.0;
                                      _cameraScale = 1.0;
                                    });
                                    setModalState(() {});
                                  },
                                ),
                              ),

                            // Camera instructions overlay
                            const Positioned(
                              bottom: 10,
                              left: 10,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.pinch_rounded,
                                    color: _neonCyan,
                                    size: 12,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'TAŽENÍM OTÁČEJTE 3D ORBITU',
                                    style: TextStyle(
                                      color: _textMuted,
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Repetition Scrubber & Play/Pause controls
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.02),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Semantics(
                                  toggled: _exerciseAutoPlay,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _exerciseAutoPlay
                                          ? _neonCyan.withValues(alpha: 0.2)
                                          : Colors.transparent,
                                      foregroundColor: _exerciseAutoPlay
                                          ? Colors.white
                                          : _textMuted,
                                      side: BorderSide(
                                        color: _exerciseAutoPlay
                                            ? _neonCyan
                                            : Colors.white24,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                    onPressed: () {
                                      _setAtlasState(() {
                                        _exerciseAutoPlay = !_exerciseAutoPlay;
                                      });
                                      setModalState(() {});
                                    },
                                    icon: Icon(
                                      _exerciseAutoPlay
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 12,
                                      color: _exerciseAutoPlay
                                          ? _neonCyan
                                          : _textMuted,
                                    ),
                                    label: Text(
                                      _exerciseAutoPlay
                                          ? 'PAUSE AUTO-LOOP'
                                          : 'SPUSTIT OPKOVÁNÍ',
                                      style: const TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  'PRŮBĚH POHYBU: ${repPercent.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  'START'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 7,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderThemeData(
                                      activeTrackColor: _neonCyan,
                                      inactiveTrackColor: Colors.white10,
                                      thumbColor: _neonCyan,
                                      trackHeight: 2.0,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 5,
                                      ),
                                    ),
                                    child: Semantics(
                                      label: 'Exercise repetition phase',
                                      child: Slider(
                                        semanticFormatterCallback: (double v) =>
                                            v <= 1.0
                                            ? '${(v * 100).round()}%'
                                            : '${v.round()}%',
                                        value: _exerciseRepPhase,
                                        min: 0.0,
                                        max: 1.0,
                                        onChanged: (val) {
                                          _exerciseRepPhase = val;
                                          _exerciseAutoPlay =
                                              false; // pause on scrub
                                          _anatomyParamsNotifier.value++;
                                          setModalState(() {});
                                        },
                                        onChangeEnd: (_) {
                                          if (mounted) _setAtlasState(() {});
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  'KONEC'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 7,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Clinical Analytics Card (stacked below)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.01),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ANALÝZA KLINICKÉHO PROVEDENÍ:',
                              style: TextStyle(
                                color: _neonCyan,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Left side: Breathing & Risk
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'DOPORUČENÉ DÝCHÁNÍ:',
                                        style: TextStyle(
                                          color: _textMuted,
                                          fontSize: 7,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        respiratoryPattern,
                                        style: const TextStyle(
                                          color: _textWhite,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'RIZIKA ŠPATNÉ FORMY:',
                                        style: TextStyle(
                                          color: Color(0xFFFF2A85),
                                          fontSize: 7,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        clinicalRisk,
                                        style: const TextStyle(
                                          color: _textWhite,
                                          fontSize: 9.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Right side: Checklist
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'BEZPEČNOSTNÍ SEZNAM (FORM CHECK):',
                                        style: TextStyle(
                                          color: _neonGreen,
                                          fontSize: 7,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ...checklist.map((chk) {
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 2.0,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons
                                                    .check_circle_outline_rounded,
                                                color: _neonGreen,
                                                size: 10,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  chk,
                                                  style: const TextStyle(
                                                    color: _textWhite,
                                                    fontSize: 8.5,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    ).then((_) {
      _setAtlasState(() {
        _activeExerciseAnimationKey = null; // deactivate animation on dismiss
      });
    });
  }

  Widget _buildInfoSubsection(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          content,
          style: const TextStyle(color: _textWhite, fontSize: 11, height: 1.45),
        ),
      ],
    );
  }

  // ignore: unused_element
  Widget _buildExercisesCatalogCard() {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: _neonGold.withValues(alpha: 0.12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.fitness_center_rounded,
                    color: _neonGold,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'DATABÁZE CVIKŮ & VLIV NA SVALY',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              CyraFocusableTap(
                onTap: _showCustomExerciseSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _neonGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _neonGold),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.add_rounded, color: _neonGold, size: 10),
                      SizedBox(width: 4),
                      Text(
                        '+ VLASTNÍ CVIK',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: [
              for (int index = 0; index < _exercises.length; index++) ...[
                if (index > 0) const Divider(color: Colors.white10, height: 16),
                Builder(
                  builder: (context) {
                    final ex = _exercises[index];
                    final targetMuscleKey = ex['target'] as String;
                    final targetMuscleCz =
                        _muscleDatabase[targetMuscleKey]!['name']!
                            .split(' (')
                            .first;

                    return ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      iconColor: _neonGold,
                      collapsedIconColor: _textMuted,
                      title: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _neonPurple.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              ex['category'] as String,
                              style: const TextStyle(
                                color: _neonPurple,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ex['name'] as String,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'Primární cíl: $targetMuscleCz',
                          style: const TextStyle(color: _neonCyan, fontSize: 9),
                        ),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Influence badges
                              const Text(
                                'Zapojené svaly (heatmap):',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildInfluenceRow(
                                ex['influence'] as Map<String, double>,
                              ),
                              const SizedBox(height: 10),

                              // Dynamic Ortopedický Mini-Animátor
                              const Text(
                                'BIOMECHANICKÁ ANATOMIE CVIKU (ANIMACE):',
                                style: TextStyle(
                                  color: _neonCyan,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ExerciseAnimatorWidget(exercise: ex),
                              const SizedBox(height: 8),

                              // Button to launch Fullscreen clinical simulator
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _neonCyan.withValues(
                                    alpha: 0.12,
                                  ),
                                  foregroundColor: _neonCyan,
                                  side: const BorderSide(
                                    color: _neonCyan,
                                    width: 0.8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  minimumSize: const Size.fromHeight(30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () =>
                                    _showExerciseSimulatorModal(ex),
                                icon: const Icon(
                                  Icons.psychology_rounded,
                                  size: 13,
                                ),
                                label: const Text(
                                  'SPUSTIT 3D ANATOMICKÝ SCANNER CVIKU',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Guide text
                              const Text(
                                'Správné provedení cviku:',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ex['guide'] as String,
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 10,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Running benefit
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: _neonGold.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _neonGold.withValues(alpha: 0.15),
                                  ),
                                ),
                                child: Text(
                                  '🏃‍♂️ Běžecký benefit: ${ex['runningBenefit']}',
                                  style: const TextStyle(
                                    color: _textWhite,
                                    fontSize: 9.5,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Button to add to planner
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _neonGreen.withValues(
                                    alpha: 0.12,
                                  ),
                                  foregroundColor: _neonGreen,
                                  side: const BorderSide(
                                    color: _neonGreen,
                                    width: 1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  minimumSize: const Size.fromHeight(36),
                                ),
                                onPressed: () => _addExerciseToSession(ex),
                                icon: const Icon(Icons.add_rounded, size: 14),
                                label: const Text(
                                  'Přidat do dnešního tréninku',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _showCustomExerciseSheet() {
    final nameController = TextEditingController();
    final benefitController = TextEditingController();
    final guideController = TextEditingController();
    final nameFocus = FocusNode();
    String? nameError;
    String selectedCategory = 'NOHY';
    String primaryMuscle = 'quadriceps';
    final List<String> secondaryMuscles = [];

    showCyraModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                top: 24,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: AppTheme.primaryLightGray,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(top: BorderSide(color: _neonGold, width: 1.5)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.build_rounded,
                              color: _neonGold,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              header: true,
                              headingLevel: 3,
                              child: const Text(
                                'TVŮRCE VLASTNÍHO CVIKU',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          tooltip: 'Close'.tr(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: _textMuted,
                            size: 18,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Left side inputs and Right side Live Heatmap Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Název cviku
                              const Text(
                                'NÁZEV CVIKU:',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: nameController,
                                focusNode: nameFocus,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                                onChanged: (_) {
                                  if (nameError != null) {
                                    setSheetState(() => nameError = null);
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Název cviku',
                                  errorText: nameError,
                                  errorMaxLines: 2,
                                  errorStyle: const TextStyle(
                                    color: Color(0xFFFCA5A5),
                                    fontSize: 10,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white.withValues(
                                    alpha: 0.03,
                                  ),
                                  hintText:
                                      'např. Rumunský mrtvý tah s jednoručkami',
                                  hintStyle: const TextStyle(
                                    color: Colors.white24,
                                    fontSize: 11,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: Colors.white10,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: _neonGold,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Kategorie cviku
                              Text(
                                'KATEGORIE CVIKU:'.tr(),
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children:
                                      [
                                        'NOHY',
                                        'TLAKOVÉ',
                                        'TAHOVÉ',
                                        'JÁDRO',
                                      ].map((cat) {
                                        final active = selectedCategory == cat;
                                        return CyraFocusableTap(
                                          useMaterialInk: true,
                                          selected: active,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: () => setSheetState(
                                            () => selectedCategory = cat,
                                          ),
                                          child: Container(
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 3,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? _neonPurple.withValues(
                                                      alpha: 0.15,
                                                    )
                                                  : Colors.white.withValues(
                                                      alpha: 0.02,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: active
                                                    ? _neonPurple
                                                    : Colors.white10,
                                              ),
                                            ),
                                            child: Text(
                                              cat,
                                              style: TextStyle(
                                                color: active
                                                    ? Colors.white
                                                    : _textMuted,
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Right side: Live Heatmap Preview panel
                        Expanded(
                          flex: 2,
                          child: Container(
                            height: 120,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Semantics(
                                    image: true,
                                    label:
                                        'Muscle heatmap diagram highlighting $primaryMuscle',
                                    child: ExcludeSemantics(
                                      child: CustomPaint(
                                        painter: _MiniBodyPainter(
                                          primaryMuscle: primaryMuscle,
                                          secondaryMuscles: secondaryMuscles,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _neonGold.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'LIVE HEATMAP'.tr(),
                                      style: const TextStyle(
                                        color: _neonGold,
                                        fontSize: 6,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Primární sval
                    const Text(
                      'PRIMÁRNÍ ZAPOJENÝ SVAL:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Semantics(
                        label: 'Primární zapojený sval',
                        child: DropdownButton<String>(
                          value: primaryMuscle,
                          dropdownColor: AppTheme.primaryLightGray,
                          iconEnabledColor: _neonGold,
                          underline: const SizedBox(),
                          isExpanded: true,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                          items: _muscleDatabase.keys.map((key) {
                            final label = _muscleDatabase[key]!['name']!;
                            return DropdownMenuItem<String>(
                              value: key,
                              child: Text(label),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setSheetState(() => primaryMuscle = val);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Sekundární svaly
                    const Text(
                      'SEKUNDÁRNÍ ZAPOJENÉ SVALY:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _muscleDatabase.keys.map((key) {
                        if (key == primaryMuscle) return const SizedBox();
                        final name = _muscleDatabase[key]!['name']!
                            .split(' (')
                            .first;
                        final isSelected = secondaryMuscles.contains(key);
                        return ChoiceChip(
                          label: Text(
                            name,
                            style: TextStyle(
                              color: isSelected ? Colors.black : Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: _neonCyan,
                          backgroundColor: Colors.white.withValues(alpha: 0.03),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          onSelected: (selected) {
                            setSheetState(() {
                              if (selected) {
                                secondaryMuscles.add(key);
                              } else {
                                secondaryMuscles.remove(key);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Návod
                    const Text(
                      'INSTRUKCE K PROVEDENÍ CVIKU:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: guideController,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Postup provedení',
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.03),
                        hintText:
                            'např. 1. Uchopte jednoručky...\n2. Pomalu se předkloňte...',
                        hintStyle: const TextStyle(
                          color: Colors.white24,
                          fontSize: 10,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.white10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _neonGold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Běžecký benefit
                    const Text(
                      'BĚŽECKÝ BENEFIT:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: benefitController,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                      decoration: InputDecoration(
                        labelText: 'Hlavní přínos cviku',
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.03),
                        hintText:
                            'např. Zvyšuje elasticitu svalů zadní strany stehen a předchází zranění.',
                        hintStyle: const TextStyle(
                          color: Colors.white24,
                          fontSize: 10,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Colors.white10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _neonGold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Uložit Button
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _neonGold,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        if (nameController.text.trim().isEmpty) {
                          setSheetState(() {
                            nameError =
                                'Enter an exercise name (e.g., Romanian deadlift).'
                                    .tr(context);
                          });
                          nameFocus.requestFocus();
                          return;
                        }

                        final Map<String, double> influence = {
                          primaryMuscle: 1.0,
                        };
                        for (final sec in secondaryMuscles) {
                          influence[sec] = 0.5;
                        }

                        final newEx = {
                          'name': nameController.text.trim(),
                          'category': selectedCategory,
                          'target': primaryMuscle,
                          'influence': influence,
                          'guide': guideController.text.isNotEmpty
                              ? guideController.text.trim()
                              : '1. Zaujměte správný postoj.\n2. Cvičte kontrolovaně v plném rozsahu pohybu.',
                          'runningBenefit': benefitController.text.isNotEmpty
                              ? benefitController.text.trim()
                              : 'Posiluje stabilitu a ekonomiku běžeckého kroku.',
                        };

                        _setAtlasState(() {
                          _exercises.add(newEx);
                        });
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '🎉 Cvik "${newEx['name']}" byl úspěšně vytvořen a přidán do databáze!',
                            ),
                            backgroundColor: const Color(0xFF34C759),
                          ),
                        );
                      },
                      child: const Text(
                        'ULOŽIT A INTEGROVAT DO ATLASU',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInfluenceRow(Map<String, double> influence) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: influence.entries.map((entry) {
        final muscleName = _muscleDatabase[entry.key]!['name']!
            .split(' (')
            .first;
        final val = entry.value;
        Color badgeColor;
        String priority;
        if (val >= 0.9) {
          badgeColor = _neonGold;
          priority = 'Primární';
        } else if (val >= 0.6) {
          badgeColor = _neonPink;
          priority = 'Sekundární';
        } else {
          badgeColor = _neonCyan;
          priority = 'Terciární';
        }

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
          ),
          child: Text(
            '$muscleName ($priority)',
            style: TextStyle(
              color: badgeColor,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPlannerTabButton(int index, String label) {
    final active = _aiPlannerTab == index;
    return Expanded(
      child: CyraFocusableTap(
        useMaterialInk: true,
        expand: true,
        semanticRole: SemanticsRole.tab,
        selected: active,
        borderRadius: BorderRadius.circular(8),
        onTap: () => _setAtlasState(() => _aiPlannerTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? _neonCyan.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: active ? _neonCyan : Colors.white10),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildAiFatiguePlannerCard(double totalLoad, bool isSessionBalanced) {
    // Determine recovery time (max fatigue among muscles)
    double maxFatigue = 0.0;
    _muscleFatigue.forEach((k, v) {
      if (v > maxFatigue) maxFatigue = v;
    });
    // Scale fatigue % to recovery hours (up to 48 hours)
    final int recoveryHours = (maxFatigue * 0.48).round();

    // Bio indicators
    final double atpLevel = (100.0 - (totalLoad * 0.65)).clamp(35.0, 100.0);
    final double lactateRisk = (totalLoad * 0.95).clamp(5.0, 95.0);

    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: _neonCyan.withValues(alpha: 0.12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.analytics_rounded, color: _neonCyan, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'AI TRENAŽÉR SVALOVÉ ZÁTĚŽE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              if (_sessionWorkouts.isNotEmpty)
                TextButton(
                  onPressed: _clearSession,
                  child: Text(
                    'VYMAZAT'.tr(),
                    style: TextStyle(
                      color: _neonPink,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_sessionWorkouts.isEmpty) ...[
            const Text(
              'Plánovač je prázdný. Přidejte cviky z databáze výše, čímž nasimulujete tréninkovou zátěž na 3D modelu. Systém automaticky spočítá míru únavy, doporučenou dobu regenerace svalů a cechovní RPG synergii.',
              style: TextStyle(color: _textMuted, fontSize: 11, height: 1.45),
            ),
          ] else ...[
            Row(
              children: [
                _buildPlannerTabButton(0, 'TELEMETRIE'),
                const SizedBox(width: 8),
                _buildPlannerTabButton(1, 'BIOCHEMIE'),
              ],
            ),
            const SizedBox(height: 14),

            if (_aiPlannerTab == 0) ...[
              Text(
                'Přidáno cviků: ${_sessionWorkouts.length}. Simulace svalového přetížení kvadricepsů, lýtek a středu těla.',
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 10.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: _buildTelemetryGauge(
                      'CELKOVÝ STRES',
                      '${totalLoad.toStringAsFixed(0)}%',
                      totalLoad > 70
                          ? _neonPink
                          : (totalLoad > 35 ? _neonGold : _neonGreen),
                      'Kumulativní svalová práce',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTelemetryGauge(
                      'REGENERACE',
                      '$recoveryHours hod',
                      _neonCyan,
                      'Čas do plné regenerace',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildTelemetryGauge(
                      'ATP REZERVY',
                      '${atpLevel.toStringAsFixed(0)}%',
                      atpLevel < 50.0 ? _neonPink : _neonGreen,
                      'Buněčný glykogen / ATP',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTelemetryGauge(
                      'RIZIKO LAKTÁTU',
                      '${lactateRisk.toStringAsFixed(0)}%',
                      lactateRisk > 70.0 ? _neonPink : _neonGold,
                      'Nahromadění kyseliny',
                    ),
                  ),
                ],
              ),
            ] else ...[
              const Text(
                'AKTIVNÍ BUNĚČNÝ METABOLISMUS (TAŽENÍM SCRUBBUJTE):',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),

              ValueListenableBuilder<int>(
                valueListenable: _anatomyParamsNotifier,
                builder: (context, _, _) => Column(
                  children: [
                    Container(
                      height: 110,
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: Semantics(
                        image: true,
                        label:
                            'Biochemical recovery curve at ${_biochemScrubMinutes.round()} minutes',
                        child: ExcludeSemantics(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _BiochemicalChartPainter(
                                scrubMinutes: _biochemScrubMinutes,
                                totalLoad: totalLoad,
                                animationValue: _animationController.value,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          '0 min'.tr(),
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 7,
                            fontFamily: 'monospace',
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderThemeData(
                              activeTrackColor: _neonCyan,
                              inactiveTrackColor: Colors.white10,
                              thumbColor: _neonCyan,
                              overlayColor: _neonCyan.withValues(alpha: 0.12),
                              trackHeight: 2.0,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 5,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10,
                              ),
                            ),
                            child: Semantics(
                              label: 'Biochemistry scrub minutes',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${v.round()} min',
                                value: _biochemScrubMinutes,
                                min: 0.0,
                                max: 90.0,
                                onChanged: (val) {
                                  _biochemScrubMinutes = val;
                                  _anatomyParamsNotifier.value++;
                                },
                              ),
                            ),
                          ),
                        ),
                        Text(
                          '90 min'.tr(),
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 7,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: _buildTelemetryGauge(
                      'MINUTA TRÉNINKU',
                      '${_biochemScrubMinutes.toStringAsFixed(0)} min',
                      Colors.white70,
                      'Simulovaný čas',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTelemetryGauge(
                      'BUNĚČNÉ ATP',
                      '${(100 - (100 - 32) * (1.0 - math.exp(-_biochemScrubMinutes * 0.015 * (1.0 + totalLoad / 40.0)))).clamp(32.0, 100.0).toStringAsFixed(1)}%',
                      _neonGreen,
                      'Svalové ATP rezervy',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildTelemetryGauge(
                      'LAKTÁT V KRVI',
                      '${(1.1 + (totalLoad * 0.12) * (1.0 - math.exp(-_biochemScrubMinutes * 0.045))).toStringAsFixed(2)} mmol/L',
                      (1.1 +
                                  (totalLoad * 0.12) *
                                      (1.0 -
                                          math.exp(
                                            -_biochemScrubMinutes * 0.045,
                                          ))) >
                              4.0
                          ? _neonPink
                          : _neonGold,
                      'Anaerobní práh: 4.0',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTelemetryGauge(
                      'OXYGENACE SmO2',
                      '${(94.0 - (totalLoad * 0.52) * (1.0 - math.exp(-_biochemScrubMinutes * 0.03)) + 4.5 * math.sin(_biochemScrubMinutes * 0.35 + _animationController.value * 4.0)).clamp(38.0, 95.0).toStringAsFixed(1)}%',
                      _neonCyan,
                      'Svalová saturace O2',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildAiCoachingCardForTime(_biochemScrubMinutes, totalLoad),
            ],

            const Divider(color: Colors.white10, height: 28),

            // Trio of claimable RPG Guild Boosts
            _buildRpgBoostsDeck(isSessionBalanced),
          ],
        ],
      ),
    );
  }

  Widget _buildAiCoachingCardForTime(double minutes, double totalLoad) {
    String title =
        'FYZIOLOGICKÁ TELEMETRIE (${minutes.toStringAsFixed(0)} min):';
    String tip = 'Stabilní stav buněčného metabolismu.';
    Color tipColor = _neonGreen;

    if (totalLoad > 70.0) {
      if (minutes < 20.0) {
        tip =
            '⚠️ Extrémní počáteční zátěž! Rychlý start při vysokém tréninkovém stresu způsobuje předčasné vyčerpání ATP rezerv a strmé nahromadění laktátu.';
        tipColor = _neonPink;
      } else if (minutes < 50.0) {
        tip =
            '⚠️ Kritické zatížení v aerobním pásmu. Kyslíková saturace svalů (SmO2) klesá pod kritickou mez. Zpomalte tempo, abyste předešli svalovému poškození.';
        tipColor = _neonPink;
      } else {
        tip =
            '🚨 Svalové vyčerpání! Laktát překonal anaerobní práh a ATP rezervy jsou kriticky nízko. Hrozí riziko křečí a mikrotrhlin ve svalových vláknech.';
        tipColor = _neonPink;
      }
    } else {
      if (minutes < 15.0) {
        tip =
            '🔋 Aktivace a zahřátí. Aerobní metabolismus se plně startuje, svaly čerpají primárně z fosfagenového systému (ATP-CP). Postoj je stabilní.';
        tipColor = _neonCyan;
      } else if (minutes < 40.0) {
        tip =
            '🏃 Stabilní aerobní zóna (Steady State). Kyslík ve svalech je vyvážený, tukový a sacharidový metabolismus běží v dokonalé rovnováze. Ideální pro vytrvalostní tempo.';
        tipColor = _neonGreen;
      } else if (minutes < 65.0) {
        tip =
            '⚡ Glykogenová deplece. Zásoby ATP a svalového glykogenu postupně klesají. Tělo začíná více akumulovat laktát. Udržujte kadenci a doplňte ionty.';
        tipColor = _neonGold;
      } else {
        tip =
            '⚠️ Hluboká únava. Laktát se blíží k anaerobnímu prahu 4.0 mmol/L. Dbejte na uvolněná ramena a eliminujte kmitání pánve pro úsporu zbytkové energie.';
        tipColor = _neonGold;
      }
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tipColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tipColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.psychology_alt_rounded, color: tipColor, size: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 7.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tip,
                  style: const TextStyle(
                    color: _textWhite,
                    fontSize: 9.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryGauge(
    String title,
    String value,
    Color color,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(color: _textMuted, fontSize: 7.5),
          ),
        ],
      ),
    );
  }

  Widget _buildRpgBoostsDeck(bool isBalanced) {
    // Check custom activation criteria for each booster
    final bool shieldActive =
        (_muscleFatigue['core'] ?? 0.0) >= 20.0 &&
        (_muscleFatigue['glutes'] ?? 0.0) >= 20.0;

    // Count active muscles (> 0 fatigue)
    int activeMuscleCount = 0;
    _muscleFatigue.forEach((k, v) {
      if (v > 0.0) activeMuscleCount++;
    });
    final bool resonanceActive = activeMuscleCount >= 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CECHOVNÍ GYM RPG BOOSTY:',
          style: TextStyle(
            color: _textMuted,
            fontSize: 8,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        _buildIndividualRpgBoostItem(
          'overload',
          'SYNERGIE PŘETÍŽENÍ',
          '+10% síla & zkrácení celkové regenerace o 4 hodiny',
          isBalanced,
          _neonGold,
          'dodeca',
          'Přidejte aspoň 3 cviky a dosáhněte 40% stresu',
        ),
        const SizedBox(height: 8),
        _buildIndividualRpgBoostItem(
          'shield',
          'KINETICKÝ ŠTÍT',
          '+15% stabilita beder & tlumení otřesů kolenních kloubů',
          shieldActive,
          _neonGreen,
          'tetra',
          'Zatižte střed těla (Core) a hýždě aspoň na 20%',
        ),
        const SizedBox(height: 8),
        _buildIndividualRpgBoostItem(
          'resonance',
          'MITOCHONDRIÁLNÍ REZONANCE',
          '+12% aerobní kapacita & zrychlená obnova svalového ATP',
          resonanceActive,
          _neonCyan,
          'octa',
          'Zapojte do dnešního tréninku aspoň 4 různé svaly',
        ),
      ],
    );
  }

  Widget _buildIndividualRpgBoostItem(
    String id,
    String title,
    String benefit,
    bool active,
    Color color,
    String shapeType,
    String lockedReason,
  ) {
    final bool claimed = _rpgBoostsClaimed[id] ?? false;
    final Color activeColor = active ? color : _textMuted;

    return CyraCard(
      radius: 16,
      glow: active ? activeColor.withValues(alpha: 0.2) : null,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, child) {
                    return CustomPaint(
                      painter: _CelestialGemPainter(
                        animationValue: _animationController.value,
                        isBalanced: active,
                        shapeType: shapeType,
                        gemColor: color,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: active ? Colors.white : _textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  active ? 'AKTIVNÍ: $benefit' : 'ZABLOKOVÁNO: $lockedReason',
                  style: TextStyle(
                    color: activeColor,
                    fontSize: 8.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (active && !claimed)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: color,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              onPressed: () {
                _setAtlasState(() {
                  _rpgBoostsClaimed[id] = true;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '⚡ RPG Boost "$title" aktivován! $benefit • Získali jste Ochranný Krystal (Streak Shield)!',
                    ),
                    backgroundColor: color,
                    duration: const Duration(seconds: 3),
                  ),
                );
              },
              child: const Text(
                'ZÍSKAT',
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
              ),
            )
          else if (claimed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    color: color,
                    size: 10,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'AKTIVOVÁNO',
                    style: TextStyle(
                      color: color,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Map<String, double> _getActiveExerciseInfluence() {
    if (_sessionWorkouts.isEmpty) return {};
    return _sessionWorkouts.last['influence'] as Map<String, double>;
  }
}
