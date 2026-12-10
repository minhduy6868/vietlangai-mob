import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../data/session_profile.dart';
import '../data/wiring.dart';
import '../domain/language_order.dart';
import '../domain/models/models.dart';
import '../domain/sync_use_case.dart';

export '../data/providers.dart';
export '../data/session_profile.dart';
export '../data/wiring.dart';

final languagesProvider = FutureProvider<List<Language>>((ref) async {
  final rows = await ref.watch(localStoreProvider).languages();
  return sortedForTranslate(rows);
});

final peoplesProvider = FutureProvider<List<People>>((ref) {
  return ref.watch(localStoreProvider).peoples();
});

final lessonsProvider = FutureProvider<List<Lesson>>((ref) {
  return ref.watch(localStoreProvider).lessons();
});

final contributionsProvider = FutureProvider<List<Contribution>>((ref) {
  return ref.watch(localStoreProvider).contributions();
});

final lessonProvider = FutureProvider.family<Lesson?, String>((ref, id) {
  return ref.watch(localStoreProvider).lesson(id);
});

/// Quiz must use API lesson so question/choice IDs match `/quiz` scoring.
final quizLessonProvider = FutureProvider.family<Lesson?, String>((ref, id) async {
  try {
    return await ref.read(apiClientProvider).guard(
          ref.read(apiClientProvider).getLesson(id),
        );
  } catch (_) {
    return ref.watch(localStoreProvider).lesson(id);
  }
});

/// Best quiz score by lesson id for the signed-in user. Empty when offline/guest.
final learnProgressProvider = FutureProvider<Map<String, Map<String, dynamic>>>((ref) async {
  final profile = ref.watch(sessionProfileProvider);
  if (!profile.isSignedIn) return const {};
  try {
    final payload = await ref.read(apiClientProvider).guard(
          ref.read(apiClientProvider).myLessonProgress(),
        );
    final rows = (payload['progress'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row));
    return {
      for (final row in rows)
        if (row['lesson_id'] != null) row['lesson_id'].toString(): row,
    };
  } catch (_) {
    return const {};
  }
});

final heritageProvider = FutureProvider.family<List<HeritageItem>, String>((ref, slug) {
  return ref.watch(localStoreProvider).heritageFor(slug);
});

final syncRunnerProvider = Provider<Future<SyncReport> Function()>((ref) {
  throw StateError('Sync runner is missing');
});
