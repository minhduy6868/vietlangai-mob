import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../data/services/api_client.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';

class ContributeSaveInput {
  const ContributeSaveInput({
    required this.languageCode,
    required this.sourceText,
    required this.targetText,
    this.note,
    this.existing,
  });

  final String languageCode;
  final String sourceText;
  final String targetText;
  final String? note;
  final Contribution? existing;
}

class ContributeLanguageNeed {
  const ContributeLanguageNeed({
    required this.languageCode,
    required this.nameVi,
    required this.nameEn,
    required this.phraseCount,
    required this.targetCount,
  });

  final String languageCode;
  final String nameVi;
  final String nameEn;
  final int phraseCount;
  final int targetCount;

  double get progress => targetCount <= 0 ? 0 : (phraseCount / targetCount).clamp(0, 1);

  int get remaining => (targetCount - phraseCount).clamp(0, targetCount);
}

class ContributeStats {
  const ContributeStats({
    required this.total,
    required this.pending,
    required this.approved,
    required this.rejected,
    this.totalDelta = 0,
    this.pendingDelta = 0,
    this.approvedDelta = 0,
    this.rejectedDelta = 0,
    this.topLanguageCode,
    this.topLanguageCount = 0,
  });

  final int total;
  final int pending;
  final int approved;
  final int rejected;
  final int totalDelta;
  final int pendingDelta;
  final int approvedDelta;
  final int rejectedDelta;
  final String? topLanguageCode;
  final int topLanguageCount;
}

class ContributeViewModel extends Notifier<void> {
  static const phraseTarget = 40;

  @override
  void build() {}

  Future<String?> savePending(ContributeSaveInput input) async {
    final profile = ref.read(sessionProfileProvider);
    if (!profile.isSignedIn) return 'login_required';

    final language = input.languageCode.trim();
    final source = input.sourceText.trim();
    final target = input.targetText.trim();
    if (language.isEmpty || source.isEmpty || target.isEmpty) {
      return 'Vui lòng điền đầy đủ câu nguồn và câu đích';
    }
    final note = input.note?.trim();
    final existing = input.existing;
    if (existing != null && existing.status != 'pending') {
      return 'Chỉ được chỉnh sửa câu đang chờ duyệt.';
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final row = Contribution(
      clientId: existing?.clientId ?? const Uuid().v4(),
      languageCode: language,
      sourceLang: language,
      targetLang: 'vi',
      sourceText: source,
      targetText: target,
      note: (note == null || note.isEmpty) ? null : note,
      status: 'pending',
      id: existing?.id,
      reviewNote: existing?.reviewNote,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    final local = ref.read(localStoreProvider);
    await local.saveContribution(row);

    // New rows: push to server. Edits of already-synced pending stay local.
    if (existing == null || existing.id == null) {
      try {
        final api = ref.read(apiClientProvider);
        final saved = await api.guard(api.pushContributions([row]));
        await local.applyPushed(saved);
      } on ApiException catch (error) {
        ref.invalidate(contributionsProvider);
        return error.message;
      } catch (error) {
        ref.invalidate(contributionsProvider);
        return 'Đã lưu trên máy. Đồng bộ sau khi có mạng: $error';
      }
    }

    ref.invalidate(contributionsProvider);
    return null;
  }

  Future<String?> deleteContribution(Contribution row) async {
    if (row.status != 'pending') {
      return 'Chỉ xóa được câu đang chờ duyệt.';
    }
    await ref.read(localStoreProvider).deleteContribution(row.clientId);
    ref.invalidate(contributionsProvider);
    return null;
  }

  Future<String?> syncMine() async {
    final profile = ref.read(sessionProfileProvider);
    if (!profile.isSignedIn) return 'login_required';

    final local = ref.read(localStoreProvider);
    final api = ref.read(apiClientProvider);
    try {
      final pending = await local.pendingContributions();
      if (pending.isNotEmpty) {
        final saved = await api.guard(api.pushContributions(pending));
        await local.applyPushed(saved);
      }
      final mine = await api.guard(api.myContributions());
      for (final row in mine) {
        await local.saveContribution(row);
      }
      ref.invalidate(contributionsProvider);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (error) {
      return error.toString();
    }
  }

  ContributeStats statsFor(List<Contribution> rows) {
    var pending = 0;
    var approved = 0;
    var rejected = 0;
    var totalDelta = 0;
    var pendingDelta = 0;
    var approvedDelta = 0;
    var rejectedDelta = 0;
    final byLang = <String, int>{};
    final weekAgo = DateTime.now().toUtc().subtract(const Duration(days: 7));

    for (final row in rows) {
      switch (row.status) {
        case 'approved':
          approved += 1;
        case 'rejected':
          rejected += 1;
        default:
          pending += 1;
      }
      byLang[row.languageCode] = (byLang[row.languageCode] ?? 0) + 1;

      final created = DateTime.tryParse(row.createdAt ?? '');
      if (created != null && created.isAfter(weekAgo)) {
        totalDelta += 1;
        switch (row.status) {
          case 'approved':
            approvedDelta += 1;
          case 'rejected':
            rejectedDelta += 1;
          default:
            pendingDelta += 1;
        }
      }
    }

    String? topCode;
    var topCount = 0;
    byLang.forEach((code, count) {
      if (count > topCount) {
        topCode = code;
        topCount = count;
      }
    });

    return ContributeStats(
      total: rows.length,
      pending: pending,
      approved: approved,
      rejected: rejected,
      totalDelta: totalDelta,
      pendingDelta: pendingDelta,
      approvedDelta: approvedDelta,
      rejectedDelta: rejectedDelta,
      topLanguageCode: topCode,
      topLanguageCount: topCount,
    );
  }

  List<ContributeLanguageNeed> priorityNeeds({
    required List<Language> languages,
    required List<Lesson> lessons,
    int limit = 5,
  }) {
    final phraseByLang = <String, int>{};
    for (final lesson in lessons) {
      phraseByLang[lesson.languageCode] =
          (phraseByLang[lesson.languageCode] ?? 0) + lesson.phrases.length;
    }
    final ethnic = languages.where((row) => row.role == 'ethnic').toList();
    final needs = ethnic
        .map(
          (lang) => ContributeLanguageNeed(
            languageCode: lang.code,
            nameVi: lang.nameVi,
            nameEn: lang.nameEn,
            phraseCount: phraseByLang[lang.code] ?? 0,
            targetCount: phraseTarget,
          ),
        )
        .toList()
      ..sort((a, b) {
        final byRemain = b.remaining.compareTo(a.remaining);
        if (byRemain != 0) return byRemain;
        return a.phraseCount.compareTo(b.phraseCount);
      });
    if (needs.length <= limit) return needs;
    return needs.sublist(0, limit);
  }
}

final contributeViewModelProvider = NotifierProvider<ContributeViewModel, void>(
  ContributeViewModel.new,
);
