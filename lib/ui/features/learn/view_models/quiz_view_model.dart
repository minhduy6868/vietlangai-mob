import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/wiring.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/models/quiz_result.dart';

export '../../../../domain/models/quiz_result.dart';

class QuizSubmitResult {
  const QuizSubmitResult({
    required this.score,
    required this.total,
    required this.scoreLabel,
    this.results = const [],
    this.offline = false,
  });

  final int score;
  final int total;
  final String scoreLabel;
  final List<QuizItemResult> results;
  final bool offline;
}

class QuizViewModel extends Notifier<void> {
  @override
  void build() {}

  Future<QuizSubmitResult> submit({
    required String lessonId,
    required Lesson lesson,
    required Map<String, String> answers,
    required String Function(int score, int total) scoreLabel,
  }) async {
    final api = ref.read(apiClientProvider);
    try {
      final res = await api.guard(api.submitQuizDetailed(lessonId, answers));
      final aligned = _alignResults(lesson, answers, res.results);
      final total = res.total == 0 ? lesson.questions.length : res.total;
      return QuizSubmitResult(
        score: res.score,
        total: total,
        scoreLabel: scoreLabel(res.score, total),
        results: aligned,
      );
    } catch (_) {
      final results = _localResults(lesson, answers);
      final score = results.where((item) => item.correct).length;
      return QuizSubmitResult(
        score: score,
        total: lesson.questions.length,
        scoreLabel: '${scoreLabel(score, lesson.questions.length)} · offline',
        results: results,
        offline: true,
      );
    }
  }

  List<QuizItemResult> _alignResults(
    Lesson lesson,
    Map<String, String> answers,
    List<QuizItemResult> raw,
  ) {
    if (raw.isEmpty) return _localResults(lesson, answers);

    final byId = {for (final row in raw) row.questionId: row};
    final out = <QuizItemResult>[];
    for (var i = 0; i < lesson.questions.length; i++) {
      final question = lesson.questions[i];
      final hit = byId[question.id] ?? (i < raw.length ? raw[i] : null);
      if (hit == null) {
        out.add(_localItem(question, answers[question.id]));
        continue;
      }
      final correctId = question.choices.any((c) => c.id == hit.correctChoiceId)
          ? hit.correctChoiceId
          : _correctChoiceId(question);
      out.add(
        QuizItemResult(
          questionId: question.id,
          correct: hit.correct,
          selectedChoiceId: hit.selectedChoiceId ?? answers[question.id],
          correctChoiceId: correctId,
          explanationVi: hit.explanationVi,
          explanationEn: hit.explanationEn,
        ),
      );
    }
    return out;
  }

  List<QuizItemResult> _localResults(Lesson lesson, Map<String, String> answers) {
    return [
      for (final question in lesson.questions) _localItem(question, answers[question.id]),
    ];
  }

  QuizItemResult _localItem(QuizQuestion question, String? selected) {
    final correctId = _correctChoiceId(question);
    return QuizItemResult(
      questionId: question.id,
      correct: selected != null && correctId != null && selected == correctId,
      selectedChoiceId: selected,
      correctChoiceId: correctId,
    );
  }

  String? _correctChoiceId(QuizQuestion question) {
    for (final choice in question.choices) {
      if (choice.id.endsWith(':ok')) return choice.id;
    }
    return null;
  }
}

final quizViewModelProvider = NotifierProvider<QuizViewModel, void>(
  QuizViewModel.new,
);
