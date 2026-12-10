import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';

import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/app_feedback.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../view_models/quiz_view_model.dart';

const _green = Color(0xFF15803D);
const _red = Color(0xFFB91C1C);
const _choiceLabels = ['A', 'B', 'C', 'D', 'E', 'F'];

String? _cleanExplanation(String? raw) {
  if (raw == null) return null;
  var text = raw.trim();
  if (text.isEmpty) return null;
  text = text
      .replaceFirst(RegExp(r'^Câu flashcard đã duyệt:\s*', caseSensitive: false), '')
      .replaceFirst(RegExp(r'^Verified flashcard:\s*', caseSensitive: false), '')
      .trim();
  return text.isEmpty ? null : text;
}

class QuizView extends ConsumerStatefulWidget {
  const QuizView({required this.lessonId, super.key});

  final String lessonId;

  @override
  ConsumerState<QuizView> createState() => _QuizViewState();
}

enum _ReviewFilter { all, wrong, correct }

class _QuizViewState extends ConsumerState<QuizView> {
  final Map<String, String> _answers = {};
  String? _scoreLabel;
  int? _score;
  int? _total;
  List<QuizItemResult> _results = const [];
  bool _loading = false;
  bool _submitted = false;
  int _questionIndex = 0;
  _ReviewFilter _reviewFilter = _ReviewFilter.all;

  QuizItemResult? _resultFor(String questionId) {
    for (final row in _results) {
      if (row.questionId == questionId) return row;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = ref.watch(settingsViewModelProvider).locale.languageCode;
    final lesson = ref.watch(quizLessonProvider(widget.lessonId));
    final wide = MediaQuery.sizeOf(context).width >= 980;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(_submitted ? 'Kết quả kiểm tra' : 'Kiểm tra'),
        leading: BackButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/learn'),
        ),
      ),
      body: lesson.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (row) {
          if (row == null) return Center(child: Text(l10n.emptyLessons));
          if (row.questions.isEmpty) {
            return const Center(child: Text('Bài này chưa có câu hỏi.'));
          }

          if (_submitted) {
            return _QuizReviewView(
              lesson: row,
              locale: locale,
              answers: _answers,
              results: _results,
              score: _score ?? 0,
              total: _total ?? row.questions.length,
              scoreLabel: _scoreLabel,
              filter: _reviewFilter,
              onFilter: (value) => setState(() => _reviewFilter = value),
              resultFor: _resultFor,
              onRetry: _reset,
              onBack: () => context.canPop() ? context.pop() : context.go('/learn'),
            );
          }

          final qIndex = _questionIndex.clamp(0, row.questions.length - 1);
          final answered = row.questions.where((q) => _answers.containsKey(q.id)).length;
          final progress = row.questions.isEmpty ? 0.0 : answered / row.questions.length;

          if (wide) {
            return _DesktopQuizLayout(
              lesson: row,
              locale: locale,
              questionIndex: qIndex,
              answers: _answers,
              results: _results,
              submitted: false,
              loading: _loading,
              answered: answered,
              progress: progress,
              score: _score,
              scoreLabel: _scoreLabel,
              submitLabel: l10n.submit,
              onSelect: (choiceId) =>
                  setState(() => _answers[row.questions[qIndex].id] = choiceId),
              onPrev: qIndex > 0 ? () => setState(() => _questionIndex = qIndex - 1) : null,
              onNext: qIndex < row.questions.length - 1
                  ? () => setState(() => _questionIndex = qIndex + 1)
                  : null,
              onSubmit: () => _submit(l10n, row),
              onRetry: _reset,
              onBack: () => context.canPop() ? context.pop() : context.go('/learn'),
              resultFor: _resultFor,
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    Text(
                      locale == 'vi' ? row.titleVi : row.titleEn,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    for (int i = 0; i < row.questions.length; i++)
                      _QuestionCard(
                        index: i,
                        total: row.questions.length,
                        question: row.questions[i],
                        locale: locale,
                        selectedId: _answers[row.questions[i].id],
                        result: _resultFor(row.questions[i].id),
                        submitted: false,
                        onChanged: (value) => setState(() => _answers[row.questions[i].id] = value),
                      ),
                  ],
                ),
              ),
              _QuizBottomBar(
                answered: answered,
                total: row.questions.length,
                submitted: false,
                loading: _loading,
                score: _score,
                submitLabel: l10n.submit,
                onSubmit: () => _submit(l10n, row),
                onRetry: _reset,
                onBack: () => context.canPop() ? context.pop() : context.go('/learn'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _reset() {
    setState(() {
      _answers.clear();
      _scoreLabel = null;
      _score = null;
      _total = null;
      _results = const [];
      _submitted = false;
      _questionIndex = 0;
      _reviewFilter = _ReviewFilter.all;
    });
  }

  Future<void> _submit(AppLocalizations l10n, Lesson row) async {
    if (_answers.length < row.questions.length) {
      final remaining = row.questions.length - _answers.length;
      await showAppAlert(
        context,
        title: 'Chưa nộp được',
        message: 'Còn $remaining câu chưa chọn. Hãy trả lời hết rồi nộp.',
        confirmLabel: 'Tiếp tục làm bài',
        tone: AppFeedbackTone.error,
      );
      return;
    }
    setState(() => _loading = true);
    final result = await ref.read(quizViewModelProvider.notifier).submit(
          lessonId: widget.lessonId,
          lesson: row,
          answers: _answers,
          scoreLabel: l10n.scoreLabel,
        );
    if (!mounted) return;
    ref.invalidate(learnProgressProvider);
    setState(() {
      _scoreLabel = result.scoreLabel;
      _score = result.score;
      _total = result.total;
      _results = result.results;
      _submitted = true;
      _loading = false;
      _questionIndex = 0;
      _reviewFilter = _ReviewFilter.all;
    });
  }
}

class _QuizReviewView extends StatelessWidget {
  const _QuizReviewView({
    required this.lesson,
    required this.locale,
    required this.answers,
    required this.results,
    required this.score,
    required this.total,
    required this.scoreLabel,
    required this.filter,
    required this.onFilter,
    required this.resultFor,
    required this.onRetry,
    required this.onBack,
  });

  final Lesson lesson;
  final String locale;
  final Map<String, String> answers;
  final List<QuizItemResult> results;
  final int score;
  final int total;
  final String? scoreLabel;
  final _ReviewFilter filter;
  final ValueChanged<_ReviewFilter> onFilter;
  final QuizItemResult? Function(String questionId) resultFor;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final wrongCount = results.where((row) => !row.correct).length;
    final correctCount = results.where((row) => row.correct).length;
    final pct = total == 0 ? 0 : ((score / total) * 100).round();

    final indexed = <(int, QuizQuestion)>[
      for (var i = 0; i < lesson.questions.length; i++) (i, lesson.questions[i]),
    ];
    final visible = indexed.where((item) {
      final result = resultFor(item.$2.id);
      return switch (filter) {
        _ReviewFilter.all => true,
        _ReviewFilter.wrong => result?.correct == false,
        _ReviewFilter.correct => result?.correct == true,
      };
    }).toList();

    // Full-viewport scroll so the scrollbar sits on the browser edge;
    // content stays centered with a max width.
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          locale == 'vi' ? lesson.titleVi : lesson.titleEn,
                          style: TextStyle(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '$score / $total câu đúng — $pct%',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: primary,
                          ),
                        ),
                        if (scoreLabel != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            scoreLabel!,
                            style: TextStyle(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _ReviewFilterChip(
                              label: 'Tất cả ($total)',
                              selected: filter == _ReviewFilter.all,
                              onTap: () => onFilter(_ReviewFilter.all),
                            ),
                            _ReviewFilterChip(
                              label: 'Câu sai ($wrongCount)',
                              selected: filter == _ReviewFilter.wrong,
                              color: _red,
                              onTap: () => onFilter(_ReviewFilter.wrong),
                            ),
                            _ReviewFilterChip(
                              label: 'Câu đúng ($correctCount)',
                              selected: filter == _ReviewFilter.correct,
                              color: _green,
                              onTap: () => onFilter(_ReviewFilter.correct),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            OutlinedButton(onPressed: onBack, child: const Text('Quay lại')),
                            const SizedBox(width: 10),
                            FilledButton(onPressed: onRetry, child: const Text('Làm lại')),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        filter == _ReviewFilter.wrong
                            ? 'Không có câu sai trong lần làm này.'
                            : 'Không có câu đúng trong lần làm này.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    )
                  else
                    for (final item in visible)
                      _QuestionCard(
                        index: item.$1,
                        total: lesson.questions.length,
                        question: item.$2,
                        locale: locale,
                        selectedId: answers[item.$2.id],
                        result: resultFor(item.$2.id),
                        submitted: true,
                        onChanged: null,
                      ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReviewFilterChip extends StatelessWidget {
  const _ReviewFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.75),
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: accent.withValues(alpha: 0.14),
      checkmarkColor: accent,
      side: BorderSide(color: selected ? accent : theme.dividerColor.withValues(alpha: 0.5)),
    );
  }
}

class _DesktopQuizLayout extends StatelessWidget {
  const _DesktopQuizLayout({
    required this.lesson,
    required this.locale,
    required this.questionIndex,
    required this.answers,
    required this.results,
    required this.submitted,
    required this.loading,
    required this.answered,
    required this.progress,
    required this.score,
    required this.scoreLabel,
    required this.submitLabel,
    required this.onSelect,
    required this.onPrev,
    required this.onNext,
    required this.onSubmit,
    required this.onRetry,
    required this.onBack,
    required this.resultFor,
  });

  final Lesson lesson;
  final String locale;
  final int questionIndex;
  final Map<String, String> answers;
  final List<QuizItemResult> results;
  final bool submitted;
  final bool loading;
  final int answered;
  final double progress;
  final int? score;
  final String? scoreLabel;
  final String submitLabel;
  final ValueChanged<String>? onSelect;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onSubmit;
  final VoidCallback onRetry;
  final VoidCallback onBack;
  final QuizItemResult? Function(String questionId) resultFor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final question = lesson.questions[questionIndex];
    final selectedId = answers[question.id];
    final result = resultFor(question.id);

    final isLast = questionIndex >= lesson.questions.length - 1;
    final allAnswered = answered >= lesson.questions.length && lesson.questions.isNotEmpty;
    final highlightSubmit = isLast || allAnswered;

    // Compact centered quiz column — max ~800px like Quizlet/Duolingo.
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                lesson.titleVi,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _MiniStat(
                      icon: Icons.menu_book_outlined,
                      label: 'Tổng số câu',
                      value: '${lesson.questions.length}',
                    ),
                    const SizedBox(width: 18),
                    _MiniStat(
                      icon: Icons.checklist_rounded,
                      label: 'Đã trả lời',
                      value: '$answered',
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tiến độ: $answered/${lesson.questions.length}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: progress.clamp(0, 1),
                              minHeight: 8,
                              backgroundColor: primary.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (submitted && score != null) ...[
                      const SizedBox(width: 16),
                      Text(
                        scoreLabel ?? 'Đúng $score/${lesson.questions.length}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: primary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Câu ${questionIndex + 1} / ${lesson.questions.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.local_florist_outlined, color: primary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          locale == 'vi' ? question.promptVi : question.promptEn,
                                          style: theme.textTheme.titleLarge?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            height: 1.3,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Hãy chọn đáp án đúng nhất',
                                          style: TextStyle(
                                            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (submitted && result != null)
                                    Icon(
                                      result.correct
                                          ? Icons.check_circle_rounded
                                          : Icons.cancel_rounded,
                                      color: result.correct ? _green : _red,
                                      size: 28,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final twoCol = constraints.maxWidth >= 520;
                                  final choiceWidgets = [
                                    for (var i = 0; i < question.choices.length; i++)
                                      _LetterChoice(
                                        letter: _choiceLabels[i % _choiceLabels.length],
                                        choice: question.choices[i],
                                        locale: locale,
                                        selected: selectedId == question.choices[i].id,
                                        submitted: submitted,
                                        isCorrectChoice:
                                            result?.correctChoiceId == question.choices[i].id,
                                        isSelectedWrong: submitted &&
                                            selectedId == question.choices[i].id &&
                                            result?.correct == false,
                                        dense: twoCol,
                                        onTap: onSelect == null
                                            ? null
                                            : () => onSelect!(question.choices[i].id),
                                      ),
                                  ];
                                  if (!twoCol) {
                                    return Column(children: choiceWidgets);
                                  }
                                  return GridView.count(
                                    crossAxisCount: 2,
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    mainAxisSpacing: 10,
                                    crossAxisSpacing: 10,
                                    childAspectRatio: 3.2,
                                    children: choiceWidgets,
                                  );
                                },
                              ),
                              if (submitted && result != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  result.correct ? 'Đúng ✓' : 'Sai ✗',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: result.correct ? _green : _red,
                                  ),
                                ),
                                if (_cleanExplanation(
                                      locale == 'vi' ? result.explanationVi : result.explanationEn) !=
                                    null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      _cleanExplanation(
                                        locale == 'vi'
                                            ? result.explanationVi
                                            : result.explanationEn,
                                      )!,
                                      style: TextStyle(
                                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: onPrev,
                            icon: const Icon(Icons.chevron_left_rounded),
                            label: const Text('Câu trước'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              submitted && score != null
                                  ? 'Đúng $score/${lesson.questions.length}'
                                  : 'Đã chọn $answered/${lesson.questions.length} câu',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (!submitted) ...[
                            if (!highlightSubmit) ...[
                              OutlinedButton.icon(
                                onPressed: loading ? null : onSubmit,
                                icon: const Icon(Icons.send_outlined, size: 18),
                                label: Text(submitLabel),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.icon(
                                onPressed: onNext,
                                icon: const Icon(Icons.chevron_right_rounded),
                                label: const Text('Câu tiếp theo'),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ] else
                              FilledButton.icon(
                                onPressed: loading ? null : onSubmit,
                                icon: loading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded, size: 18),
                                label: Text(submitLabel),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                          ] else ...[
                            OutlinedButton(onPressed: onBack, child: const Text('Quay lại')),
                            const SizedBox(width: 8),
                            FilledButton(onPressed: onRetry, child: const Text('Làm lại')),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LetterChoice extends StatelessWidget {
  const _LetterChoice({
    required this.letter,
    required this.choice,
    required this.locale,
    required this.selected,
    required this.submitted,
    required this.isCorrectChoice,
    required this.isSelectedWrong,
    required this.onTap,
    this.dense = false,
  });

  final String letter;
  final QuizChoice choice;
  final String locale;
  final bool selected;
  final bool submitted;
  final bool isCorrectChoice;
  final bool isSelectedWrong;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    Color border = theme.dividerColor.withValues(alpha: 0.55);
    Color bg = theme.colorScheme.surface;
    Color fg = theme.colorScheme.onSurface;
    // Selected + correct must be green even if choice-id alignment is imperfect.
    final showCorrect = submitted && (isCorrectChoice || (selected && !isSelectedWrong));
    final showWrong = submitted && isSelectedWrong;
    if (showCorrect) {
      border = _green;
      bg = _green.withValues(alpha: 0.1);
      fg = _green;
    } else if (showWrong) {
      border = _red;
      bg = _red.withValues(alpha: 0.1);
      fg = _red;
    } else if (selected) {
      border = primary;
      bg = primary.withValues(alpha: 0.08);
      fg = primary;
    }

    final card = Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border, width: 1.4),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 12 : 14,
            vertical: dense ? 12 : 14,
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: showCorrect || showWrong || selected
                      ? fg.withValues(alpha: 0.12)
                      : theme.colorScheme.onSurface.withValues(alpha: 0.06),
                  border: Border.all(color: fg.withValues(alpha: 0.35)),
                ),
                child: Text(
                  letter,
                  style: TextStyle(fontWeight: FontWeight.w800, color: fg),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  locale == 'vi' ? choice.textVi : choice.textEn,
                  maxLines: dense ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: showCorrect || showWrong || selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (showCorrect)
                const Icon(Icons.check_rounded, color: _green)
              else if (showWrong)
                const Icon(Icons.close_rounded, color: _red)
              else
                Icon(
                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: selected ? primary : theme.colorScheme.onSurface.withValues(alpha: 0.3),
                ),
            ],
          ),
        ),
      ),
    );

    if (dense) return card;
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: card);
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurface.withValues(alpha: 0.55))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ],
    );
  }
}

class _QuizBottomBar extends StatelessWidget {
  const _QuizBottomBar({
    required this.answered,
    required this.total,
    required this.submitted,
    required this.loading,
    required this.score,
    required this.submitLabel,
    required this.onSubmit,
    required this.onRetry,
    required this.onBack,
  });

  final int answered;
  final int total;
  final bool submitted;
  final bool loading;
  final int? score;
  final String submitLabel;
  final VoidCallback onSubmit;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Material(
      elevation: 8,
      color: submitted ? theme.colorScheme.surface : primary,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              Text(
                submitted && score != null ? 'Đúng $score / $total' : '$answered / $total',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: submitted ? theme.colorScheme.onSurface : Colors.white,
                ),
              ),
              const Spacer(),
              if (!submitted)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: primary,
                  ),
                  onPressed: loading ? null : onSubmit,
                  child: loading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: primary),
                        )
                      : Text(submitLabel),
                )
              else ...[
                TextButton(onPressed: onBack, child: const Text('Quay lại')),
                FilledButton(onPressed: onRetry, child: const Text('Làm lại')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.total,
    required this.question,
    required this.locale,
    required this.selectedId,
    required this.result,
    required this.submitted,
    required this.onChanged,
  });

  final int index;
  final int total;
  final QuizQuestion question;
  final String locale;
  final String? selectedId;
  final QuizItemResult? result;
  final bool submitted;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final correct = result?.correct == true;
    final explanation = _cleanExplanation(
      locale == 'vi' ? result?.explanationVi : result?.explanationEn,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: submitted
            ? BorderSide(
                color: (correct ? _green : _red).withValues(alpha: 0.35),
                width: 1.2,
              )
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Câu ${index + 1}/$total: ${locale == 'vi' ? question.promptVi : question.promptEn}',
                    style: const TextStyle(fontWeight: FontWeight.w800, height: 1.35),
                  ),
                ),
                if (submitted && result != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: correct ? _green : _red,
                  ),
                ],
              ],
            ),
            if (submitted)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  correct ? 'Đúng ✓' : 'Sai ✗',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: correct ? _green : _red,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            for (var i = 0; i < question.choices.length; i++)
              _LetterChoice(
                letter: _choiceLabels[i % _choiceLabels.length],
                choice: question.choices[i],
                locale: locale,
                selected: selectedId == question.choices[i].id,
                submitted: submitted,
                isCorrectChoice: result?.correctChoiceId == question.choices[i].id,
                isSelectedWrong:
                    submitted && selectedId == question.choices[i].id && result?.correct == false,
                onTap: onChanged == null ? null : () => onChanged!(question.choices[i].id),
              ),
            if (submitted && explanation != null && explanation.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  explanation,
                  style: TextStyle(
                    height: 1.4,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
