class QuizItemResult {
  const QuizItemResult({
    required this.questionId,
    required this.correct,
    this.selectedChoiceId,
    this.correctChoiceId,
    this.explanationVi,
    this.explanationEn,
  });

  final String questionId;
  final bool correct;
  final String? selectedChoiceId;
  final String? correctChoiceId;
  final String? explanationVi;
  final String? explanationEn;

  factory QuizItemResult.fromJson(Map<String, dynamic> json) {
    return QuizItemResult(
      questionId: (json['question_id'] ?? '').toString(),
      correct: json['correct'] == true,
      selectedChoiceId: json['selected_choice_id']?.toString(),
      correctChoiceId: json['correct_choice_id']?.toString(),
      explanationVi: json['explanation_vi']?.toString(),
      explanationEn: json['explanation_en']?.toString(),
    );
  }
}
