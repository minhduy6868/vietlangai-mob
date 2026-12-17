import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ngon_sac_viet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../domain/language_order.dart';
import '../../../../domain/models/models.dart';
import '../../../app_providers.dart';
import '../../../core/async_value_view.dart';
import '../../../core/speech_play_button.dart';
import '../../heritage/data/ethnic_encyclopedia.dart';
import '../../heritage/widgets/heritage_video_player.dart';

class LearnListView extends ConsumerStatefulWidget {
  const LearnListView({super.key});

  @override
  ConsumerState<LearnListView> createState() => _LearnListViewState();
}

class _LearnListViewState extends ConsumerState<LearnListView> {
  static const _favoritesKey = 'learn_favorite_phrase_ids';

  static const _favoritesOnlyKey = 'learn_favorites_only';
  static const _frontIsNativeKey = 'learn_front_is_native';

  int _currentCardIndex = 0;
  bool _flipped = false;
  String _filterCode = 'all';
  String? _selectedLessonId;
  /// 'culture' = Giới thiệu dân tộc, chữ viết & văn hóa; 'flashcards' = Thẻ ghi nhớ.
  String _lessonTab = 'culture';
  bool _syncing = false;
  /// Sidebar meanings off by default so the flashcard isn't spoiled.
  bool _showMeanings = false;
  /// Only starred cards in the flashcard deck.
  bool _favoritesOnly = false;
  /// true = mặt trước tiếng dân tộc; false = mặt trước tiếng Việt.
  bool _frontIsNative = true;
  /// Phrase-id order after "Trộn thẻ"; null = catalog order.
  List<String>? _deckOrderIds;
  final Set<String> _favoriteIds = <String>{};
  final _rng = math.Random();
  final _flashFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadFlashPrefs();
  }

  @override
  void dispose() {
    _flashFocus.dispose();
    super.dispose();
  }

  Future<void> _loadFlashPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_favoritesKey) ?? const <String>[];
    if (!mounted) return;
    setState(() {
      _favoriteIds
        ..clear()
        ..addAll(saved);
      _favoritesOnly = prefs.getBool(_favoritesOnlyKey) ?? false;
      _frontIsNative = prefs.getBool(_frontIsNativeKey) ?? true;
    });
  }

  Future<void> _toggleFavorite(String phraseId) async {
    setState(() {
      if (!_favoriteIds.remove(phraseId)) {
        _favoriteIds.add(phraseId);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritesKey, _favoriteIds.toList(growable: false));
  }

  Future<void> _setFavoritesOnly(bool value) async {
    setState(() {
      _favoritesOnly = value;
      _currentCardIndex = 0;
      _flipped = false;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_favoritesOnlyKey, value);
  }

  Future<void> _setFrontIsNative(bool value) async {
    setState(() {
      _frontIsNative = value;
      _flipped = false;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_frontIsNativeKey, value);
  }

  void _restartDeck() {
    setState(() {
      _deckOrderIds = null;
      _currentCardIndex = 0;
      _flipped = false;
    });
  }

  Future<void> _openFlashSettings() async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return _FlashSettingsDialog(
          favoritesOnly: _favoritesOnly,
          frontIsNative: _frontIsNative,
          onFavoritesOnly: _setFavoritesOnly,
          onFrontIsNative: _setFrontIsNative,
          onRestart: () {
            Navigator.pop(context);
            _restartDeck();
          },
        );
      },
    );
  }

  List<_FlashCard> _cardsFrom(List<Lesson> lessons) {
    final cards = <_FlashCard>[];
    for (final lesson in lessons) {
      for (final phrase in lesson.phrases) {
        if (_favoritesOnly && !_favoriteIds.contains(phrase.id)) continue;
        cards.add(_FlashCard(lesson: lesson, phrase: phrase));
      }
    }
    return cards;
  }

  List<_FlashCard> _orderedCards(List<_FlashCard> cards) {
    final order = _deckOrderIds;
    if (order == null || order.isEmpty) return cards;
    final byId = <String, _FlashCard>{
      for (final card in cards) card.phrase.id: card,
    };
    final ordered = <_FlashCard>[];
    for (final id in order) {
      final hit = byId.remove(id);
      if (hit != null) ordered.add(hit);
    }
    ordered.addAll(byId.values);
    return ordered;
  }

  void _shuffleDeck(List<_FlashCard> cards) {
    if (cards.length <= 1) return;
    final ids = cards.map((card) => card.phrase.id).toList()..shuffle(_rng);
    setState(() {
      _deckOrderIds = ids;
      _currentCardIndex = 0;
      _flipped = false;
    });
  }

  Future<void> _refreshCatalog() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await ref.read(syncRunnerProvider)();
      ref.invalidate(languagesProvider);
      ref.invalidate(lessonsProvider);
      ref.invalidate(learnProgressProvider);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _goCard(int index, int max) {
    if (max <= 0) return;
    setState(() {
      _currentCardIndex = index.clamp(0, max - 1);
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lessonsAsync = ref.watch(lessonsProvider);
    final languages = ref.watch(languagesProvider).asData?.value ?? const <Language>[];
    final progress = ref.watch(learnProgressProvider).asData?.value ?? const {};
    final names = {for (final language in languages) language.code: displayName(language)};
    final ethnicCodes = {
      for (final language in languages)
        if (language.role == 'ethnic') language.code,
    };
    final wide = MediaQuery.sizeOf(context).width >= 980;

    return AsyncValueView(
      value: lessonsAsync,
      builder: (lessons) {
        if (lessons.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.emptyLessons, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: _syncing ? null : _refreshCatalog,
                    child: Text(_syncing ? 'Đang đồng bộ…' : 'Đồng bộ bài học'),
                  ),
                ],
              ),
            ),
          );
        }

        final filteredLessons = _filterCode == 'all'
            ? lessons
            : lessons.where((lesson) => lesson.languageCode == _filterCode).toList();
        final selectedLesson = _selectedLessonId == null
            ? null
            : lessons.cast<Lesson?>().firstWhere(
                  (lesson) => lesson?.id == _selectedLessonId,
                  orElse: () => null,
                );
        final studyLessons = selectedLesson != null ? [selectedLesson] : filteredLessons;
        final cards = _orderedCards(_cardsFrom(studyLessons));
        final cardIndex = cards.isEmpty ? 0 : _currentCardIndex.clamp(0, cards.length - 1);
        final card = cards.isEmpty ? null : cards[cardIndex];
        final activeLesson = selectedLesson ??
            card?.lesson ??
            (filteredLessons.isNotEmpty ? filteredLessons.first : null);
        final lessonPhrases = activeLesson?.phrases ?? const <Phrase>[];
        final filterOptions = <(String, String)>[
          ('all', 'Tất cả'),
          for (final lesson in lessons)
            if (ethnicCodes.contains(lesson.languageCode) || lesson.phrases.isNotEmpty)
              (lesson.languageCode, names[lesson.languageCode] ?? lesson.languageCode),
        ];
        final seen = <String>{};
        final chips = <(String, String)>[];
        for (final item in filterOptions) {
          if (seen.add(item.$1)) chips.add(item);
        }

        if (selectedLesson == null) {
          return _LearnOverviewBody(
            allLessons: lessons,
            filteredLessons: filteredLessons,
            names: names,
            progress: progress,
            favoriteCount: _favoriteIds.length,
            chips: chips,
            filterCode: _filterCode,
            syncing: _syncing,
            onFilter: (code) => setState(() {
              _filterCode = code;
            }),
            onSync: _refreshCatalog,
            onEnterLesson: (lesson) => setState(() {
              _selectedLessonId = lesson.id;
              _lessonTab = 'culture';
              _deckOrderIds = null;
              _currentCardIndex = 0;
              _flipped = false;
            }),
            onOpenQuiz: (id) => context.go('/learn/$id'),
          );
        }

        final studyBody = wide
            ? _DesktopLearnBody(
                cards: cards,
                cardIndex: cardIndex,
                flipped: _flipped,
                favoriteIds: _favoriteIds,
                frontIsNative: _frontIsNative,
                favoritesOnly: _favoritesOnly,
                activeLesson: activeLesson,
                lessonPhrases: lessonPhrases,
                languageName: activeLesson == null
                    ? ''
                    : (names[activeLesson.languageCode] ?? activeLesson.languageCode),
                chips: chips,
                filterCode: _filterCode,
                showMeanings: _showMeanings,
                onFilter: (code) => setState(() {
                  _filterCode = code;
                  _selectedLessonId = null;
                  _deckOrderIds = null;
                  _currentCardIndex = 0;
                  _flipped = false;
                }),
                onShowMeanings: (value) => setState(() => _showMeanings = value),
                onFlip: () => setState(() => _flipped = !_flipped),
                onPrev: () => _goCard(cardIndex - 1, cards.length),
                onNext: () => _goCard(cardIndex + 1, cards.length),
                onShuffle: () => _shuffleDeck(cards),
                onToggleFavorite: _toggleFavorite,
                onOpenSettings: _openFlashSettings,
                onSelectVocab: (i) {
                  if (activeLesson == null) return;
                  final idx = cards.indexWhere(
                    (c) => c.lesson.id == activeLesson.id && c.phrase.id == lessonPhrases[i].id,
                  );
                  if (idx >= 0) _goCard(idx, cards.length);
                },
                onQuiz: activeLesson == null
                    ? null
                    : () => context.go('/learn/${activeLesson.id}'),
                ttsUrl: (text, lang) =>
                    ref.read(apiClientProvider).ttsUrl(text: text, lang: lang),
              )
            : _MobileLearnBody(
                cards: cards,
                cardIndex: cardIndex,
                flipped: _flipped,
                favoriteIds: _favoriteIds,
                frontIsNative: _frontIsNative,
                filteredLessons: studyLessons,
                names: names,
                progress: progress,
                chips: chips,
                filterCode: _filterCode,
                syncing: _syncing,
                onFilter: (code) => setState(() {
                  _filterCode = code;
                  _selectedLessonId = null;
                  _deckOrderIds = null;
                  _currentCardIndex = 0;
                  _flipped = false;
                }),
                onSync: _refreshCatalog,
                onFlip: () => setState(() => _flipped = !_flipped),
                onPrev: () => _goCard(cardIndex - 1, cards.length),
                onNext: () => _goCard(cardIndex + 1, cards.length),
                onShuffle: () => _shuffleDeck(cards),
                onToggleFavorite: _toggleFavorite,
                onOpenSettings: _openFlashSettings,
                onOpenLesson: (id) => context.go('/learn/$id'),
                ttsUrl: (text, lang) =>
                    ref.read(apiClientProvider).ttsUrl(text: text, lang: lang),
              );

        final profile = EthnicEncyclopedia.profiles.values
            .cast<EthnicProfile?>()
            .firstWhere(
              (p) => p?.languageCode == selectedLesson.languageCode,
              orElse: () => null,
            );
        final langLabel = names[selectedLesson.languageCode] ?? selectedLesson.languageCode;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() => _selectedLessonId = null),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Quay lại tổng quan bài học'),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.public, size: 16),
                        label: const Text('Dân tộc, Văn hóa & Chữ viết'),
                        selected: _lessonTab == 'culture',
                        onSelected: (_) => setState(() => _lessonTab = 'culture'),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.style, size: 16),
                        label: Text('Thẻ ghi nhớ (${lessonPhrases.length})'),
                        selected: _lessonTab == 'flashcards',
                        onSelected: (_) => setState(() => _lessonTab = 'flashcards'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.quiz, size: 16),
                        label: Text('Làm Quiz (${selectedLesson.questions.length})'),
                        onPressed: () => context.go('/learn/${selectedLesson.id}'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: _lessonTab == 'culture'
                  ? _LessonCultureGuide(
                      lesson: selectedLesson,
                      languageName: langLabel,
                      profile: profile,
                      cards: cards,
                      cardIndex: cardIndex,
                      flipped: _flipped,
                      favoriteIds: _favoriteIds,
                      frontIsNative: _frontIsNative,
                      onFlip: () => setState(() => _flipped = !_flipped),
                      onPrev: () => _goCard(cardIndex - 1, cards.length),
                      onNext: () => _goCard(cardIndex + 1, cards.length),
                      onShuffle: () => _shuffleDeck(cards),
                      onToggleFavorite: _toggleFavorite,
                      ttsUrl: (text, lang) =>
                          ref.read(apiClientProvider).ttsUrl(text: text, lang: lang),
                      onStartFlashcards: () => setState(() => _lessonTab = 'flashcards'),
                      onOpenQuiz: () => context.go('/learn/${selectedLesson.id}'),
                      onOpenHeritage: profile == null
                          ? null
                          : () => context.go('/heritage/${profile.slug}'),
                    )
                  : studyBody,
            ),
          ],
        );

        return Focus(
          focusNode: _flashFocus,
          autofocus: true,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _goCard(cardIndex - 1, cards.length),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _goCard(cardIndex + 1, cards.length),
              const SingleActivator(LogicalKeyboardKey.space): () =>
                  setState(() => _flipped = !_flipped),
              const SingleActivator(LogicalKeyboardKey.keyP): () =>
                  _goCard(0, cards.length),
              const SingleActivator(LogicalKeyboardKey.keyS): () {
                final phrase = cards.isEmpty ? null : cards[cardIndex].phrase;
                if (phrase != null) _toggleFavorite(phrase.id);
              },
              const SingleActivator(LogicalKeyboardKey.keyH): () => _shuffleDeck(cards),
              const SingleActivator(LogicalKeyboardKey.keyT): () => _setFrontIsNative(true),
              const SingleActivator(LogicalKeyboardKey.keyD): () => _setFrontIsNative(false),
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (wide) {
                  // Desktop: lock to viewport height; only the right vocab column scrolls.
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
                    child: SizedBox(
                      height: constraints.maxHeight - 32,
                      width: constraints.maxWidth,
                      child: body,
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: _refreshCatalog,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
                      child: body,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _FlashCard {
  const _FlashCard({required this.lesson, required this.phrase});
  final Lesson lesson;
  final Phrase phrase;
}

class _DesktopLearnBody extends StatelessWidget {
  const _DesktopLearnBody({
    required this.cards,
    required this.cardIndex,
    required this.flipped,
    required this.favoriteIds,
    required this.frontIsNative,
    required this.favoritesOnly,
    required this.activeLesson,
    required this.lessonPhrases,
    required this.languageName,
    required this.chips,
    required this.filterCode,
    required this.showMeanings,
    required this.onFilter,
    required this.onShowMeanings,
    required this.onFlip,
    required this.onPrev,
    required this.onNext,
    required this.onShuffle,
    required this.onToggleFavorite,
    required this.onOpenSettings,
    required this.onSelectVocab,
    required this.onQuiz,
    required this.ttsUrl,
  });

  final List<_FlashCard> cards;
  final int cardIndex;
  final bool flipped;
  final Set<String> favoriteIds;
  final bool frontIsNative;
  final bool favoritesOnly;
  final Lesson? activeLesson;
  final List<Phrase> lessonPhrases;
  final String languageName;
  final List<(String, String)> chips;
  final String filterCode;
  final bool showMeanings;
  final ValueChanged<String> onFilter;
  final ValueChanged<bool> onShowMeanings;
  final VoidCallback onFlip;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onShuffle;
  final ValueChanged<String> onToggleFavorite;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onSelectVocab;
  final VoidCallback? onQuiz;
  final String Function(String text, String lang) ttsUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final card = cards.isEmpty ? null : cards[cardIndex];
    final phrase = card?.phrase;
    final level = activeLesson?.level == 'basic' ? 'Cơ bản' : (activeLesson?.level ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          languageName.isEmpty ? 'Học ngôn ngữ' : 'Học $languageName',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (level.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            level,
                            style: TextStyle(
                              color: primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _LanguageMenu(
              chips: chips,
              filterCode: filterCode,
              showMeanings: showMeanings,
              onFilter: onFilter,
              onShowMeanings: onShowMeanings,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 7,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (card == null || phrase == null)
                          _EmptyFlashPanel()
                        else
                          _HeroFlashcard(
                            phrase: phrase,
                            langCode: card.lesson.languageCode,
                            flipped: flipped,
                            favorited: favoriteIds.contains(phrase.id),
                            frontIsNative: frontIsNative,
                            cardIndex: cardIndex,
                            cardTotal: cards.length,
                            onFlip: onFlip,
                            onPrev: cardIndex > 0 ? onPrev : null,
                            onNext: cardIndex < cards.length - 1 ? onNext : null,
                            onShuffle: cards.length > 1 ? onShuffle : null,
                            onToggleFavorite: () => onToggleFavorite(phrase.id),
                            onOpenSettings: onOpenSettings,
                            ttsUrl: ttsUrl,
                          ),
                        if (favoritesOnly && cards.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Chưa có từ gắn sao trong bộ lọc hiện tại.',
                              style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 280,
                          child: FilledButton(
                            onPressed: onQuiz,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text('Làm quiz bài này'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              SizedBox(
                width: 320,
                child: _LearnSidebar(
                  lesson: activeLesson,
                  languageName: languageName,
                  phrases: lessonPhrases,
                  activePhraseId: phrase?.id,
                  showMeanings: showMeanings,
                  onSelectVocab: onSelectVocab,
                  onOpenQuiz: onQuiz,
                  ttsUrl: ttsUrl,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MobileLearnBody extends StatelessWidget {
  const _MobileLearnBody({
    required this.cards,
    required this.cardIndex,
    required this.flipped,
    required this.favoriteIds,
    required this.frontIsNative,
    required this.filteredLessons,
    required this.names,
    required this.progress,
    required this.chips,
    required this.filterCode,
    required this.syncing,
    required this.onFilter,
    required this.onSync,
    required this.onFlip,
    required this.onPrev,
    required this.onNext,
    required this.onShuffle,
    required this.onToggleFavorite,
    required this.onOpenSettings,
    required this.onOpenLesson,
    required this.ttsUrl,
  });

  final List<_FlashCard> cards;
  final int cardIndex;
  final bool flipped;
  final Set<String> favoriteIds;
  final bool frontIsNative;
  final List<Lesson> filteredLessons;
  final Map<String, String> names;
  final Map<String, Map<String, dynamic>> progress;
  final List<(String, String)> chips;
  final String filterCode;
  final bool syncing;
  final ValueChanged<String> onFilter;
  final VoidCallback onSync;
  final VoidCallback onFlip;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onShuffle;
  final ValueChanged<String> onToggleFavorite;
  final VoidCallback onOpenSettings;
  final ValueChanged<String> onOpenLesson;
  final String Function(String text, String lang) ttsUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = cards.isEmpty ? null : cards[cardIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Học',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: syncing ? null : onSync,
              icon: syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final (code, label) = chips[index];
              return ChoiceChip(
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: filterCode == code,
                onSelected: (_) => onFilter(code),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        if (card == null)
          _EmptyFlashPanel()
        else ...[
          _HeroFlashcard(
            phrase: card.phrase,
            langCode: card.lesson.languageCode,
            flipped: flipped,
            favorited: favoriteIds.contains(card.phrase.id),
            frontIsNative: frontIsNative,
            cardIndex: cardIndex,
            cardTotal: cards.length,
            onFlip: onFlip,
            onPrev: cardIndex > 0 ? onPrev : null,
            onNext: cardIndex < cards.length - 1 ? onNext : null,
            onShuffle: cards.length > 1 ? onShuffle : null,
            onToggleFavorite: () => onToggleFavorite(card.phrase.id),
            onOpenSettings: onOpenSettings,
            ttsUrl: ttsUrl,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => onOpenLesson(card.lesson.id),
            child: const Text('Làm quiz bài này'),
          ),
        ],
        const SizedBox(height: 18),
        Text('Lộ trình bài học', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        for (final lesson in filteredLessons)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              onTap: () => onOpenLesson(lesson.id),
              title: Text(lesson.titleVi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(
                '${names[lesson.languageCode] ?? lesson.languageCode} · ${lesson.questions.length} câu · ${lesson.phrases.length} từ',
              ),
              trailing: Icon(
                progress[lesson.id]?['completed'] == true
                    ? Icons.check_circle_rounded
                    : Icons.play_circle_outline_rounded,
                color: progress[lesson.id]?['completed'] == true
                    ? const Color(0xFF15803D)
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroFlashcard extends StatelessWidget {
  const _HeroFlashcard({
    required this.phrase,
    required this.langCode,
    required this.flipped,
    required this.favorited,
    required this.frontIsNative,
    required this.cardIndex,
    required this.cardTotal,
    required this.onFlip,
    required this.onPrev,
    required this.onNext,
    required this.onShuffle,
    required this.onToggleFavorite,
    required this.onOpenSettings,
    required this.ttsUrl,
  });

  final Phrase phrase;
  final String langCode;
  final bool flipped;
  final bool favorited;
  final bool frontIsNative;
  final int cardIndex;
  final int cardTotal;
  final VoidCallback onFlip;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onShuffle;
  final VoidCallback onToggleFavorite;
  final VoidCallback onOpenSettings;
  final String Function(String text, String lang) ttsUrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: _FlipCardShell(
              flipped: flipped,
              favorited: favorited,
              frontIsNative: frontIsNative,
              onFlip: onFlip,
              onToggleFavorite: onToggleFavorite,
              phrase: phrase,
              langCode: langCode,
              ttsUrl: ttsUrl,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _FlashToolbar(
          cardIndex: cardIndex,
          cardTotal: cardTotal,
          onPrev: onPrev,
          onNext: onNext,
          onShuffle: onShuffle,
          onOpenSettings: onOpenSettings,
        ),
      ],
    );
  }
}

class _FlashToolbar extends StatelessWidget {
  const _FlashToolbar({
    required this.cardIndex,
    required this.cardTotal,
    required this.onPrev,
    required this.onNext,
    required this.onShuffle,
    required this.onOpenSettings,
  });

  final int cardIndex;
  final int cardTotal;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onShuffle;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        _RoundNav(icon: Icons.arrow_back_rounded, onTap: onPrev),
        Container(
          constraints: const BoxConstraints(minWidth: 72),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '${cardIndex + 1} / $cardTotal',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
            ),
          ),
        ),
        _RoundNav(icon: Icons.arrow_forward_rounded, onTap: onNext),
        _RoundNav(
          icon: Icons.shuffle,
          onTap: onShuffle,
          tooltip: 'Trộn thẻ',
        ),
        _RoundNav(
          icon: Icons.settings,
          onTap: onOpenSettings,
          tooltip: 'Tùy chọn',
        ),
      ],
    );
  }
}

class _FlipCardShell extends StatefulWidget {
  const _FlipCardShell({
    required this.flipped,
    required this.favorited,
    required this.frontIsNative,
    required this.onFlip,
    required this.onToggleFavorite,
    required this.phrase,
    required this.langCode,
    required this.ttsUrl,
  });

  final bool flipped;
  final bool favorited;
  final bool frontIsNative;
  final VoidCallback onFlip;
  final VoidCallback onToggleFavorite;
  final Phrase phrase;
  final String langCode;
  final String Function(String text, String lang) ttsUrl;

  @override
  State<_FlipCardShell> createState() => _FlipCardShellState();
}

class _FlipCardShellState extends State<_FlipCardShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      value: widget.flipped ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(covariant _FlipCardShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flipped != widget.flipped) {
      if (widget.flipped) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
    if (oldWidget.phrase.id != widget.phrase.id) {
      _controller.value = widget.flipped ? 1 : 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final angle = _controller.value * math.pi;
        final showBack = angle > math.pi / 2;
        final displayAngle = showBack ? angle - math.pi : angle;

        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateX(displayAngle),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onFlip,
              borderRadius: BorderRadius.circular(20),
              child: Ink(
                height: 400,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: primary.withValues(alpha: 0.16)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: showBack
                    ? _FlashFace(
                        text: widget.frontIsNative
                            ? widget.phrase.viText
                            : widget.phrase.nativeText,
                        subtitle: widget.frontIsNative
                            ? (widget.phrase.enText.trim().isEmpty
                                ? null
                                : widget.phrase.enText)
                            : null,
                        emphasize: widget.frontIsNative,
                        primary: primary,
                        favorited: widget.favorited,
                        onToggleFavorite: widget.onToggleFavorite,
                        listenButton: _ListenChip(
                          buildUrl: () => widget.ttsUrl(
                            widget.phrase.nativeText,
                            widget.langCode,
                          ),
                        ),
                      )
                    : _FlashFace(
                        text: widget.frontIsNative
                            ? widget.phrase.nativeText
                            : widget.phrase.viText,
                        subtitle: null,
                        emphasize: !widget.frontIsNative,
                        primary: primary,
                        favorited: widget.favorited,
                        onToggleFavorite: widget.onToggleFavorite,
                        listenButton: _ListenChip(
                          buildUrl: () => widget.ttsUrl(
                            widget.phrase.nativeText,
                            widget.langCode,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ListenChip extends StatelessWidget {
  const _ListenChip({required this.buildUrl});

  final String Function() buildUrl;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {},
      child: SpeechPlayButton(compact: true, buildUrl: buildUrl),
    );
  }
}

class _FlashFace extends StatelessWidget {
  const _FlashFace({
    required this.text,
    required this.subtitle,
    required this.emphasize,
    required this.primary,
    required this.favorited,
    required this.onToggleFavorite,
    required this.listenButton,
  });

  final String text;
  final String? subtitle;
  final bool emphasize;
  final Color primary;
  final bool favorited;
  final VoidCallback onToggleFavorite;
  final Widget listenButton;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox.expand(
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(56, 28, 56, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: emphasize ? primary : theme.colorScheme.onSurface,
                      height: 1.15,
                    ),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      subtitle!,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                listenButton,
                IconButton(
                  tooltip: favorited ? 'Bỏ yêu thích' : 'Thêm từ yêu thích',
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    favorited ? Icons.star_rounded : Icons.star_border_rounded,
                    color: favorited ? const Color(0xFFF59E0B) : primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LearnSidebar extends StatelessWidget {
  const _LearnSidebar({
    required this.lesson,
    required this.languageName,
    required this.phrases,
    required this.activePhraseId,
    required this.showMeanings,
    required this.onSelectVocab,
    required this.onOpenQuiz,
    required this.ttsUrl,
  });

  final Lesson? lesson;
  final String languageName;
  final List<Phrase> phrases;
  final String? activePhraseId;
  final bool showMeanings;
  final ValueChanged<int> onSelectVocab;
  final VoidCallback? onOpenQuiz;
  final String Function(String text, String lang) ttsUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final activeIndex = phrases.indexWhere((p) => p.id == activePhraseId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Danh sách bài học',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              if (lesson == null)
                const Text('Chưa chọn bài')
              else
                InkWell(
                  onTap: onOpenQuiz,
                  borderRadius: BorderRadius.circular(14),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/branding/auth-backdrop.jpg',
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 64,
                            height: 64,
                            color: primary.withValues(alpha: 0.12),
                            child: Icon(Icons.school_rounded, color: primary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lesson!.titleVi,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${phrases.length} từ vựng · ${lesson!.questions.length} câu hỏi',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.place_outlined, color: primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Học từ vựng mỗi ngày để ghi nhớ tốt hơn!',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: primary.withValues(alpha: 0.95),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _SoftCard(
            expand: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Từ vựng trong bài',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Text(
                      phrases.isEmpty
                          ? '0'
                          : '${(activeIndex < 0 ? 0 : activeIndex) + 1}/${phrases.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: phrases.isEmpty
                      ? Text(
                          'Chưa có từ vựng duyệt cho bài này.',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                          ),
                        )
                      : ListView.builder(
                          itemCount: phrases.length,
                          itemBuilder: (context, i) {
                            final phrase = phrases[i];
                            return _VocabRow(
                              index: i + 1,
                              phrase: phrase,
                              selected: phrase.id == activePhraseId,
                              showMeaning: showMeanings,
                              onTap: () => onSelectVocab(i),
                              ttsUrl: lesson == null
                                  ? null
                                  : () => ttsUrl(phrase.nativeText, lesson!.languageCode),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VocabRow extends StatelessWidget {
  const _VocabRow({
    required this.index,
    required this.phrase,
    required this.selected,
    required this.showMeaning,
    required this.onTap,
    required this.ttsUrl,
  });

  final int index;
  final Phrase phrase;
  final bool selected;
  final bool showMeaning;
  final VoidCallback onTap;
  final String Function()? ttsUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? primary.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? primary : primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$index',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        phrase.nativeText,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? primary : null,
                        ),
                      ),
                      Text(
                        showMeaning ? phrase.viText : '••••••••',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                if (ttsUrl != null)
                  SpeechPlayButton(compact: true, buildUrl: ttsUrl!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageMenu extends StatelessWidget {
  const _LanguageMenu({
    required this.chips,
    required this.filterCode,
    required this.showMeanings,
    required this.onFilter,
    required this.onShowMeanings,
  });

  final List<(String, String)> chips;
  final String filterCode;
  final bool showMeanings;
  final ValueChanged<String> onFilter;
  final ValueChanged<bool> onShowMeanings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    (String, String)? current;
    for (final item in chips) {
      if (item.$1 == filterCode) {
        current = item;
        break;
      }
    }
    current ??= chips.isEmpty ? null : chips.first;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<String>(
          onSelected: onFilter,
          itemBuilder: (context) => [
            for (final (code, label) in chips)
              PopupMenuItem(value: code, child: Text(label)),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.language_rounded, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  current?.$2 ?? 'Ngôn ngữ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Icon(Icons.expand_more_rounded, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: showMeanings
              ? 'Đang hiện nghĩa Việt ở danh sách từ'
              : 'Ẩn nghĩa Việt để tự đoán trên flashcard',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Hiện đáp án',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(width: 4),
              Switch.adaptive(
                value: showMeanings,
                onChanged: onShowMeanings,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SoftCard extends StatelessWidget {
  const _SoftCard({required this.child, this.expand = false});
  final Widget child;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      height: expand ? double.infinity : null,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _RoundNav extends StatelessWidget {
  const _RoundNav({required this.icon, required this.onTap, this.tooltip});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final button = Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            icon,
            size: 22,
            color: onTap == null
                ? theme.colorScheme.onSurface.withValues(alpha: 0.25)
                : theme.colorScheme.onSurface.withValues(alpha: 0.78),
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class _EmptyFlashPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.center,
      child: Container(
        width: 800,
        height: 400,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: theme.dividerColor.withValues(alpha: 0.4)),
        ),
        child: Text(
          'Chưa có flashcard câu mẫu. Đồng bộ hoặc chọn ngôn ngữ khác.',
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

class _FlashSettingsDialog extends StatefulWidget {
  const _FlashSettingsDialog({
    required this.favoritesOnly,
    required this.frontIsNative,
    required this.onFavoritesOnly,
    required this.onFrontIsNative,
    required this.onRestart,
  });

  final bool favoritesOnly;
  final bool frontIsNative;
  final ValueChanged<bool> onFavoritesOnly;
  final ValueChanged<bool> onFrontIsNative;
  final VoidCallback onRestart;

  @override
  State<_FlashSettingsDialog> createState() => _FlashSettingsDialogState();
}

class _FlashSettingsDialogState extends State<_FlashSettingsDialog> {
  late bool _favoritesOnly = widget.favoritesOnly;
  late bool _frontIsNative = widget.frontIsNative;
  bool _shortcutsOpen = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Tùy chọn',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Chỉ học thuật ngữ có gắn sao',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: _favoritesOnly,
                  onChanged: (value) {
                    setState(() => _favoritesOnly = value);
                    widget.onFavoritesOnly(value);
                  },
                ),
                const Divider(height: 28),
                Text(
                  'Mặt trước',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Tiếng Việt')),
                    ButtonSegment(value: true, label: Text('Tiếng dân tộc')),
                  ],
                  selected: {_frontIsNative},
                  onSelectionChanged: (values) {
                    final value = values.first;
                    setState(() => _frontIsNative = value);
                    widget.onFrontIsNative(value);
                  },
                ),
                const SizedBox(height: 18),
                InkWell(
                  onTap: () => setState(() => _shortcutsOpen = !_shortcutsOpen),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Text(
                          'Phím tắt bàn phím',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const Spacer(),
                        Text(
                          'Xem',
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Icon(
                          _shortcutsOpen
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: primary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_shortcutsOpen) ...[
                  const SizedBox(height: 4),
                  for (final row in const [
                    ('Trước', '←'),
                    ('Tiếp theo', '→'),
                    ('Bắt đầu', 'P'),
                    ('Lật', 'Phím cách'),
                    ('Gắn sao', 'S'),
                    ('Sửa', 'E'),
                    ('Trộn thẻ', 'H'),
                    ('Âm thanh', 'A'),
                    ('Trả lời bằng thuật ngữ', 'T'),
                    ('Trả lời bằng định nghĩa', 'D'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              row.$1,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                              ),
                            ),
                          ),
                          Container(
                            constraints: const BoxConstraints(minWidth: 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: theme.dividerColor.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              row.$2,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 18),
                OutlinedButton(
                  onPressed: widget.onRestart,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB91C1C),
                    side: const BorderSide(color: Color(0xFFB91C1C)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'Khởi động lại Thẻ ghi nhớ',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LearnOverviewBody extends StatelessWidget {
  const _LearnOverviewBody({
    required this.allLessons,
    required this.filteredLessons,
    required this.names,
    required this.progress,
    required this.favoriteCount,
    required this.chips,
    required this.filterCode,
    required this.syncing,
    required this.onFilter,
    required this.onSync,
    required this.onEnterLesson,
    required this.onOpenQuiz,
  });

  final List<Lesson> allLessons;
  final List<Lesson> filteredLessons;
  final Map<String, String> names;
  final Map<String, Map<String, dynamic>> progress;
  final int favoriteCount;
  final List<(String, String)> chips;
  final String filterCode;
  final bool syncing;
  final ValueChanged<String> onFilter;
  final VoidCallback onSync;
  final ValueChanged<Lesson> onEnterLesson;
  final ValueChanged<String> onOpenQuiz;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalPhrases = allLessons.fold<int>(0, (sum, l) => sum + l.phrases.length);
    final totalQuizzes = allLessons.fold<int>(0, (sum, l) => sum + l.questions.length);
    final completedCount = allLessons.where((l) => progress[l.id] != null).length;
    final langCount = chips.length > 1 ? chips.length - 1 : 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lộ trình học tiếng dân tộc',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Chọn một bài học theo ngôn ngữ bên dưới để luyện thẻ ghi nhớ (flashcard), nghe phát âm và làm bài kiểm tra.',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.68),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.tonalIcon(
                      onPressed: syncing ? null : onSync,
                      icon: syncing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync, size: 17),
                      label: Text(syncing ? 'Đang đồng bộ…' : 'Đồng bộ'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 680;
                    final stats = [
                      _OverviewStatTile(
                        icon: Icons.menu_book,
                        label: 'Bài học khả dụng',
                        value: '${allLessons.length} bài',
                        sub: '$langCount ngôn ngữ dân tộc',
                        accent: theme.colorScheme.primary,
                      ),
                      _OverviewStatTile(
                        icon: Icons.style,
                        label: 'Từ vựng & Câu hỏi',
                        value: '$totalPhrases từ',
                        sub: '$totalQuizzes câu hỏi trắc nghiệm',
                        accent: const Color(0xFF0F766E),
                      ),
                      _OverviewStatTile(
                        icon: Icons.emoji_events,
                        label: 'Tiến độ của bạn',
                        value: '$completedCount / ${allLessons.length}',
                        sub: '$favoriteCount từ đã gắn sao',
                        accent: const Color(0xFFB45309),
                      ),
                    ];
                    if (wide) {
                      return Row(
                        children: [
                          for (var i = 0; i < stats.length; i++) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(child: stats[i]),
                          ],
                        ],
                      );
                    }
                    final surface = theme.cardTheme.color ?? theme.colorScheme.surface;
                    final border = theme.dividerColor.withValues(alpha: 0.35);
                    Widget compactTile(String value, String label, Color accent) {
                      return Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return Row(
                      children: [
                        compactTile('${allLessons.length} bài', '$langCount ngôn ngữ', theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        compactTile('$totalPhrases từ', '$totalQuizzes câu quiz', const Color(0xFF0F766E)),
                        const SizedBox(width: 8),
                        compactTile('$completedCount/${allLessons.length}', '$favoriteCount gắn sao', const Color(0xFFB45309)),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 680) {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final chip in chips)
                            ChoiceChip(
                              label: Text(chip.$2),
                              selected: filterCode == chip.$1,
                              onSelected: (_) => onFilter(chip.$1),
                            ),
                        ],
                      );
                    }
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final chip in chips) ...[
                            ChoiceChip(
                              label: Text(chip.$2, style: const TextStyle(fontSize: 12.5)),
                              selected: filterCode == chip.$1,
                              onSelected: (_) => onFilter(chip.$1),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                if (filteredLessons.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Chưa có bài học cho ngôn ngữ này.',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 980
                          ? 3
                          : (constraints.maxWidth >= 620 ? 2 : 1);
                      const gap = 14.0;
                      final cardWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final lesson in filteredLessons)
                            SizedBox(
                              width: cardWidth,
                              child: _OverviewLessonCard(
                                lesson: lesson,
                                languageName: names[lesson.languageCode] ?? lesson.languageCode,
                                progressEntry: progress[lesson.id],
                                onEnter: () => onEnterLesson(lesson),
                                onQuiz: () => onOpenQuiz(lesson.id),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewStatTile extends StatelessWidget {
  const _OverviewStatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.58),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewLessonCard extends StatelessWidget {
  const _OverviewLessonCard({
    required this.lesson,
    required this.languageName,
    required this.progressEntry,
    required this.onEnter,
    required this.onQuiz,
  });

  final Lesson lesson;
  final String languageName;
  final Map<String, dynamic>? progressEntry;
  final VoidCallback onEnter;
  final VoidCallback onQuiz;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = progressEntry != null;
    final bestScore = progressEntry?['best_score'];
    final totalQ = progressEntry?['total'];
    final profile = EthnicEncyclopedia.profiles.values
        .cast<EthnicProfile?>()
        .firstWhere(
          (p) => p?.languageCode == lesson.languageCode,
          orElse: () => null,
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  languageName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  lesson.level.isEmpty ? 'Cơ bản' : lesson.level,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
              const Spacer(),
              if (done)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    bestScore != null && totalQ != null ? '$bestScore/$totalQ' : 'Đã học',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            lesson.titleVi,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.25),
          ),
          const SizedBox(height: 6),
          Text(
            lesson.summaryVi.isNotEmpty
                ? lesson.summaryVi
                : 'Luyện tập từ vựng cơ bản, nghe phát âm chuẩn và kiểm tra nhanh.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
          if (profile != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${profile.scriptName} · ${profile.scriptGlyphs}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            '${lesson.phrases.length} thẻ từ · ${lesson.questions.length} câu hỏi quiz',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onEnter,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                  child: const Text('Vào học'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onQuiz,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                ),
                child: const Text('Quiz'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LessonCultureGuide extends ConsumerWidget {
  const _LessonCultureGuide({
    required this.lesson,
    required this.languageName,
    required this.profile,
    required this.cards,
    required this.cardIndex,
    required this.flipped,
    required this.favoriteIds,
    required this.frontIsNative,
    required this.onFlip,
    required this.onPrev,
    required this.onNext,
    required this.onShuffle,
    required this.onToggleFavorite,
    required this.ttsUrl,
    required this.onStartFlashcards,
    required this.onOpenQuiz,
    required this.onOpenHeritage,
  });

  final Lesson lesson;
  final String languageName;
  final EthnicProfile? profile;
  final List<_FlashCard> cards;
  final int cardIndex;
  final bool flipped;
  final Set<String> favoriteIds;
  final bool frontIsNative;
  final VoidCallback onFlip;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onShuffle;
  final ValueChanged<String> onToggleFavorite;
  final String Function(String text, String lang) ttsUrl;
  final VoidCallback onStartFlashcards;
  final VoidCallback onOpenQuiz;
  final VoidCallback? onOpenHeritage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surface = theme.cardTheme.color ?? theme.colorScheme.surface;
    final border = theme.dividerColor.withValues(alpha: 0.35);
    final heritageItems = profile == null
        ? const <HeritageItem>[]
        : (ref.watch(heritageProvider(profile!.slug)).asData?.value ??
              const <HeritageItem>[]);
    final videoItem = heritageItems
        .where((i) => i.kind == 'video' && (i.mediaUrl ?? '').isNotEmpty)
        .firstOrNull;
    final videoUrl = videoItem == null
        ? null
        : ref.read(apiClientProvider).resolveUrl(videoItem.mediaUrl!);

    return ListView(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              languageName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                          if (profile != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${profile!.familyGroup} · ${profile!.population}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        lesson.titleVi,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lesson.summaryVi,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                      if (profile != null && profile!.highlights.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final h in profile!.highlights)
                              Chip(
                                label: Text(h, style: const TextStyle(fontSize: 12)),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (videoUrl != null && videoUrl.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.play_circle_outline,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                videoItem?.titleVi ??
                                    'Video bài học & Giới thiệu $languageName',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        HeritageVideoPlayer(url: videoUrl),
                      ],
                    ),
                  ),
                ],
                if (cards.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _InlineFlashcardStudio(
                    cards: cards,
                    cardIndex: cardIndex,
                    flipped: flipped,
                    favoriteIds: favoriteIds,
                    frontIsNative: frontIsNative,
                    languageName: languageName,
                    onFlip: onFlip,
                    onPrev: onPrev,
                    onNext: onNext,
                    onShuffle: onShuffle,
                    onToggleFavorite: onToggleFavorite,
                    ttsUrl: ttsUrl,
                    onOpenFullStudio: onStartFlashcards,
                  ),
                ],
                if (profile != null) ...[
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 760;
                      final scriptCard = _GuideInfoCard(
                        icon: Icons.text_fields,
                        accent: theme.colorScheme.primary,
                        title: 'Chữ viết & Ngữ âm (${profile!.scriptName})',
                        highlightBox: profile!.scriptGlyphs,
                        body: profile!.linguisticsNote,
                      );
                      final cultureCard = _GuideInfoCard(
                        icon: Icons.festival,
                        accent: const Color(0xFFB45309),
                        title: 'Văn hóa, Lễ hội & Nghệ thuật',
                        body: '${profile!.festivalAndArtNote}\n\nKiến trúc & Đời sống: ${profile!.architectureNote}',
                      );
                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: scriptCard),
                            const SizedBox(width: 14),
                            Expanded(child: cultureCard),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          scriptCard,
                          const SizedBox(height: 12),
                          cultureCard,
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: onStartFlashcards,
                      icon: const Icon(Icons.style, size: 18),
                      label: Text('Học thẻ từ vựng (${lesson.phrases.length} thẻ) →'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onOpenQuiz,
                      icon: const Icon(Icons.quiz, size: 18),
                      label: Text('Làm bài kiểm tra (${lesson.questions.length} câu)'),
                    ),
                    if (onOpenHeritage != null)
                      TextButton.icon(
                        onPressed: onOpenHeritage,
                        icon: const Icon(Icons.auto_stories, size: 18),
                        label: const Text('Xem hồ sơ Di sản chi tiết'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GuideInfoCard extends StatelessWidget {
  const _GuideInfoCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.body,
    this.highlightBox,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String body;
  final String? highlightBox;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          if (highlightBox != null && highlightBox!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                highlightBox!,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: accent,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineFlashcardStudio extends StatelessWidget {
  const _InlineFlashcardStudio({
    required this.cards,
    required this.cardIndex,
    required this.flipped,
    required this.favoriteIds,
    required this.frontIsNative,
    required this.languageName,
    required this.onFlip,
    required this.onPrev,
    required this.onNext,
    required this.onShuffle,
    required this.onToggleFavorite,
    required this.ttsUrl,
    required this.onOpenFullStudio,
  });

  final List<_FlashCard> cards;
  final int cardIndex;
  final bool flipped;
  final Set<String> favoriteIds;
  final bool frontIsNative;
  final String languageName;
  final VoidCallback onFlip;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onShuffle;
  final ValueChanged<String> onToggleFavorite;
  final String Function(String text, String lang) ttsUrl;
  final VoidCallback onOpenFullStudio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.cardTheme.color ?? theme.colorScheme.surface;
    final border = theme.dividerColor.withValues(alpha: 0.35);
    final safeIdx = cardIndex.clamp(0, cards.length - 1);
    final card = cards[safeIdx];
    final isFav = favoriteIds.contains(card.phrase.id);
    final showNative = frontIsNative ? !flipped : flipped;
    final mainText = showNative ? card.phrase.nativeText : card.phrase.viText;
    final subText = showNative
        ? 'Chạm thẻ để xem nghĩa Tiếng Việt'
        : card.phrase.enText;
    final langBadge = showNative ? languageName : 'Tiếng Việt';
    final ttsLang = showNative ? card.lesson.languageCode : 'vi';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.style, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Thẻ ghi nhớ tương tác (${safeIdx + 1}/${cards.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenFullStudio,
                child: const Text('Mở toàn màn hình →'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: onFlip,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              decoration: BoxDecoration(
                color: flipped
                    ? theme.colorScheme.secondary.withValues(alpha: 0.08)
                    : theme.colorScheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: flipped
                      ? theme.colorScheme.secondary.withValues(alpha: 0.35)
                      : theme.colorScheme.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: border),
                        ),
                        child: Text(
                          langBadge,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      const Spacer(),
                      SpeechPlayButton(
                        enabled: mainText.trim().isNotEmpty,
                        tooltip: 'Nghe phát âm',
                        buildUrl: () => ttsUrl(mainText, ttsLang),
                      ),
                      IconButton(
                        tooltip: isFav ? 'Bỏ gắn sao' : 'Gắn sao',
                        onPressed: () => onToggleFavorite(card.phrase.id),
                        icon: Icon(
                          isFav ? Icons.star : Icons.star_border,
                          color: isFav ? const Color(0xFFD97706) : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    mainText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: safeIdx > 0 ? onPrev : null,
                icon: const Icon(Icons.chevron_left, size: 18),
                label: const Text('Trước'),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Xáo trộn thẻ',
                onPressed: onShuffle,
                icon: const Icon(Icons.shuffle),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: safeIdx < cards.length - 1 ? onNext : onFlip,
                icon: Icon(
                  safeIdx < cards.length - 1 ? Icons.chevron_right : Icons.flip,
                  size: 18,
                ),
                label: Text(safeIdx < cards.length - 1 ? 'Tiếp theo' : 'Lật thẻ'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
