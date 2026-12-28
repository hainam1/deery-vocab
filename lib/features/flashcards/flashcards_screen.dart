import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/server_error_message.dart';
import '../../core/services/word_audio/word_audio_service.dart';
import '../../shared/widgets/app_back_button.dart';
import '../../shared/widgets/graph_paper_background.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import '../first_steps/first_steps_provider.dart';
import '../language_profile/domain/entities/language_profile.dart';
import '../language_profile/presentation/language_profile_provider.dart';
import '../my_words/word_memory.dart';
import '../solo_arena/domain/arena_models.dart';
import '../solo_arena/presentation/widgets/arena_setup.dart';
import '../word_card/word_card_screen.dart';
import 'flashcard.dart';
import 'flashcard_card.dart';
import 'flashcard_provider.dart';

const _heading = TextStyle(
  color: AppColors.ink,
  fontFamily: 'Nunito',
  fontWeight: FontWeight.w900,
);
final _note = _heading.copyWith(
  color: AppColors.mutedInk,
  fontSize: 14,
  fontWeight: FontWeight.w700,
);

/// Turn a card, listen, and say honestly whether the word was known.
class FlashcardsScreen extends ConsumerStatefulWidget {
  const FlashcardsScreen({
    super.key,
    this.photoNoteId,
    this.reviewTaskId,
    this.ownLanguage,
    this.today = false,
  });

  /// Starts with the words of this photo instead of the choice.
  final String? photoNoteId;

  /// Opens this review of a group.
  final String? reviewTaskId;

  /// Starts with the own words in this language.
  final String? ownLanguage;

  /// Starts with the own words to practise today.
  final bool today;

  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  late FlashcardSource? _source = switch (widget) {
    FlashcardsScreen(:final reviewTaskId?) => ReviewFlashcards(reviewTaskId),
    FlashcardsScreen(:final photoNoteId?) => PhotoFlashcards(photoNoteId),
    FlashcardsScreen(:final ownLanguage?) => MyFlashcards(ownLanguage),
    FlashcardsScreen(today: true) => const TodayFlashcards(),
    _ => null,
  };

  bool get _canChooseAgain =>
      _source != null &&
      widget.photoNoteId == null &&
      widget.ownLanguage == null &&
      widget.reviewTaskId == null &&
      !widget.today;

  void _choose(FlashcardSource? source) => setState(() => _source = source);

  void _leave() {
    if (_canChooseAgain) return _choose(null);
    context.canPop()
        ? context.pop()
        : context.go(widget.reviewTaskId == null ? '/home' : '/groups');
  }

  @override
  Widget build(BuildContext context) {
    final source = _source;
    final autoPlay = ref.watch(flashcardAutoPlayProvider);
    return PopScope(
      canPop: !_canChooseAgain,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _choose(null);
      },
      child: GraphPaperScaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 12, 4),
                    child: Row(
                      children: [
                        AppBackButton(
                            key: const Key('flashcards-back'),
                            onPressed: _leave),
                        Expanded(
                          child: Text(
                            tr('Flashcard'),
                            style: _heading.copyWith(fontSize: 22),
                          ),
                        ),
                        IconButton(
                          key: const Key('flashcards-auto-play'),
                          tooltip: autoPlay
                              ? tr('Tắt tự đọc từ')
                              : tr('Bật tự đọc từ'),
                          isSelected: autoPlay,
                          style: IconButton.styleFrom(
                            backgroundColor: autoPlay
                                ? AppColors.yellow
                                : AppColors.softWhite,
                            foregroundColor: AppColors.ink,
                            side: const BorderSide(
                              color: AppColors.ink,
                              width: 2,
                            ),
                            fixedSize: const Size.square(44),
                          ),
                          icon: Icon(
                            autoPlay
                                ? Icons.record_voice_over_rounded
                                : Icons.voice_over_off_rounded,
                            size: 22,
                          ),
                          onPressed: () => ref
                              .read(flashcardAutoPlayProvider.notifier)
                              .toggle(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: source == null
                        ? _Choice(onChosen: _choose)
                        : _deck(source),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _deck(FlashcardSource source) {
    final deck = ref.watch(flashcardDeckProvider(source));
    if (deck.isLoading) {
      return Center(
        child: CircularProgressIndicator(
          semanticsLabel: tr('Đang chuẩn bị thẻ'),
        ),
      );
    }
    void newRound() => ref.invalidate(flashcardDeckProvider(source));
    if (deck.hasError) {
      return InkMessage(
        icon: Icons.cloud_off_rounded,
        title: switch (source) {
          DictionaryFlashcards() => serverErrorMessage(deck.error!),
          ReviewFlashcards() =>
            tr('Không mở được bài ôn này. Có thể bạn không còn trong lớp.'),
          _ => tr('Chưa mở được từ trong album của bạn.'),
        },
        action: _button(tr('Thử lại'), newRound, key: 'flashcards-retry'),
      );
    }
    final cards = deck.value;
    if (source is TodayFlashcards && (cards == null || cards.isEmpty)) {
      return InkMessage(
        key: const Key('flashcards-today-done'),
        icon: Icons.emoji_events_rounded,
        title: tr('Hôm nay bạn đã ôn xong.'),
        detail: tr('Từ đã nhớ sẽ quay lại sau vài ngày để bạn không quên.'),
        action: _button(
            tr('Ôn từ của tôi'), () => _choose(const MyFlashcards()),
            key: 'flashcards-mine'),
      );
    }
    if (cards == null || cards.isEmpty) {
      return InkMessage(
        icon: Icons.photo_camera_back_rounded,
        title: switch (source) {
          PhotoFlashcards() when cards == null =>
            tr('Không tìm thấy ảnh này trong album của bạn.'),
          PhotoFlashcards() => tr('Ảnh này chưa có từ nào.'),
          ReviewFlashcards() => tr('Không tìm thấy bài ôn này.'),
          _ => tr('Bạn chưa có từ nào trong album.'),
        },
        detail: source is MyFlashcards
            ? tr('Chụp một bức ảnh, từ trong ảnh sẽ thành thẻ ở đây.')
            : null,
        action: source is MyFlashcards
            ? _button(tr('Chụp ảnh'), () => context.go('/scan'),
                key: 'flashcards-scan')
            : _button(tr('Chọn bộ thẻ khác'), () => _choose(null),
                key: 'flashcards-other'),
      );
    }
    return FlashcardRoundView(
      key: ObjectKey(cards),
      cards: cards,
      onNewRound: source is PhotoFlashcards || source is ReviewFlashcards
          ? null
          : newRound,
      onChooseOther: () => _choose(null),
      reviewTaskId: source is ReviewFlashcards ? source.taskId : null,
      onLeave: _leave,
    );
  }
}

Widget _button(
  String label,
  VoidCallback onPressed, {
  required String key,
  Color color = AppColors.duoGreen,
  IconData? icon,
  bool expand = false,
}) =>
    Builder(
      builder: (context) => StickerButton(
        key: Key(key),
        label: label,
        // Large text needs the whole width for the words.
        icon: icon == null || _largeText(context) ? null : Icon(icon, size: 22),
        surfaceColor: color,
        minHeight: 52,
        fontSize: 16,
        expand: expand,
        onPressed: onPressed,
      ),
    );

bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22;

/// Own words or the dictionary.
class _Choice extends ConsumerStatefulWidget {
  const _Choice({required this.onChosen});
  final ValueChanged<FlashcardSource> onChosen;

  @override
  ConsumerState<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends ConsumerState<_Choice> {
  ArenaLevel? _level;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(languageProfileProvider).profile;
    final learning = profile?.learningLanguageCode ?? 'en';
    final language = arenaLanguages.contains(learning) ? learning : 'en';
    final level =
        _level ?? ArenaLevel.forProficiency(profile?.proficiencyLevel);
    final today = ref.watch(wordsByNeedProvider).valueOrNull?.today.length ?? 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        InkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Từ của tôi'), style: _heading.copyWith(fontSize: 20)),
              const SizedBox(height: 4),
              Text(
                tr('Từ trong những bức ảnh bạn đã chụp, có cả hình.'),
                style: _note,
              ),
              const SizedBox(height: 14),
              if (today > 0) ...[
                _button(
                  tr('Ôn hôm nay · {0} từ', [today]),
                  () => widget.onChosen(const TodayFlashcards()),
                  key: 'flashcards-today',
                  icon: Icons.event_repeat_rounded,
                  expand: true,
                ),
                const SizedBox(height: 14),
              ],
              _button(
                tr('Ôn từ của tôi'),
                () => widget.onChosen(const MyFlashcards()),
                key: 'flashcards-mine',
                icon: Icons.photo_library_rounded,
                color: today > 0 ? AppColors.softWhite : AppColors.duoGreen,
                expand: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        InkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Kho từ điển'), style: _heading.copyWith(fontSize: 20)),
              const SizedBox(height: 4),
              Text(
                language == learning
                    ? tr('Từ {0} theo mức độ bạn chọn.',
                        [languageInSentence(language)])
                    : tr('Kho từ điển chưa có {0}, nên thẻ bằng tiếng Anh.',
                        [languageInSentence(learning)]),
                style: _note,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final option in ArenaLevel.values)
                    Semantics(
                      selected: option == level,
                      child: StickerButton(
                        key: Key('flashcards-level-${option.name}'),
                        label: tr(option.label),
                        icon: option == level
                            ? const Icon(Icons.check_rounded, size: 18)
                            : null,
                        surfaceColor: option == level
                            ? arenaLevelColor(option)
                            : AppColors.softWhite,
                        minHeight: 46,
                        fontSize: 15,
                        onPressed: () => setState(() => _level = option),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _button(
                tr('Học {0} từ', [flashcardsPerRound]),
                () => widget.onChosen(DictionaryFlashcards(language, level)),
                key: 'flashcards-dictionary',
                icon: Icons.auto_stories_rounded,
                color: AppColors.yellow,
                expand: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Plays one deck until every card was remembered.
class FlashcardRoundView extends ConsumerStatefulWidget {
  const FlashcardRoundView({
    super.key,
    required this.cards,
    required this.onChooseOther,
    required this.onLeave,
    this.onNewRound,
    this.reviewTaskId,
  });

  final List<Flashcard> cards;
  final VoidCallback onChooseOther;

  final VoidCallback onLeave;

  /// Null when there are no other cards, as with one photo.
  final VoidCallback? onNewRound;

  /// Finishing the round also finishes this review of a group.
  final String? reviewTaskId;

  @override
  ConsumerState<FlashcardRoundView> createState() => _FlashcardRoundViewState();
}

class _FlashcardRoundViewState extends ConsumerState<FlashcardRoundView> {
  late FlashcardRound _round = FlashcardRound(widget.cards);
  late final WordAudioService _audio;
  late final _queries = wordQueries(widget.cards);
  final _focus = FocusNode(debugLabel: 'flashcards');
  bool _flipped = false;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(wordAudioProvider);
    if (ref.read(flashcardAutoPlayProvider)) _speak();
  }

  @override
  void dispose() {
    _focus.dispose();
    unawaited(_audio.stop());
    super.dispose();
  }

  void _speak() {
    final card = _round.current;
    unawaited(_audio
        .speak(card.word, languageCode: card.language)
        .catchError((Object error) {
      // The loudspeaker on the card says so when it is pressed.
      debugPrint('Flashcard not read: ${error.runtimeType}');
    }));
  }

  void _start(FlashcardRound round) {
    setState(() {
      _round = round;
      _flipped = false;
    });
    if (round.isFinished) {
      unawaited(_audio.stop());
      if (widget.cards.first.photoNoteId != null) {
        unawaited(ref.read(firstStepsProvider.notifier).wordsLearned());
      }
    } else if (ref.read(flashcardAutoPlayProvider)) {
      _speak();
    }
  }

  void _flip() => setState(() => _flipped = !_flipped);
  void _answer(bool known) {
    final card = _round.current;
    // Only own words come back later; those of the dictionary have no photo.
    if (card.photoNoteId != null) {
      unawaited(ref.read(wordMemoryRecorderProvider)({card.word: known}));
    }
    _start(_round.answer(known: known));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_round.isFinished) return KeyEventResult.ignored;
    final action = switch (event.logicalKey) {
      LogicalKeyboardKey.space => _flip,
      LogicalKeyboardKey.arrowUp => _speak,
      LogicalKeyboardKey.arrowLeft when _flipped => () => _answer(false),
      LogicalKeyboardKey.arrowRight when _flipped => () => _answer(true),
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    // Holding a key down does not run through the cards.
    if (event is KeyDownEvent) action();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: _round.isFinished ? _summary() : _play(),
      );

  Widget _play() {
    final card = _round.current;
    // Watched for the whole round, so the sentences are asked for once.
    final answers = {
      for (final query in _queries) query: ref.watch(wordInfoProvider(query)),
    };
    final query =
        _queries.where((item) => item.language == card.language).firstOrNull;
    final answer = card.info == null && query != null ? answers[query] : null;
    final photoNoteId = card.photoNoteId;
    final photo = photoNoteId == null
        ? null
        : ref.watch(cardPhotoProvider(photoNoteId)).valueOrNull?.image;
    final total = _round.cards.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Semantics(
            label: tr('Đã nhớ {0} trên {1} từ', [_round.remembered, total]),
            excludeSemantics: true,
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 16,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.ink, width: 2),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _round.remembered / total,
                      child: const ColoredBox(color: AppColors.duoGreen),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${_round.remembered}/$total',
                  key: const Key('flashcards-progress'),
                  style: _heading.copyWith(fontSize: 16),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 560),
              child: FlashcardFace(
                key: ValueKey(_round.turn),
                card: card,
                flipped: _flipped,
                onFlip: _flip,
                photo: photo,
                info: card.info ?? answer?.valueOrNull?[card.word],
                exampleState: answer == null || answer.hasValue
                    ? ExampleState.ready
                    : answer.isLoading
                        ? ExampleState.loading
                        : ExampleState.unavailable,
                onRetryExamples: query == null
                    ? null
                    : () => ref.invalidate(wordInfoProvider(query)),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          child: _flipped
              ? _answers()
              : _button(
                  tr('Lật thẻ'),
                  _flip,
                  key: 'flashcards-flip',
                  icon: Icons.flip_rounded,
                  color: AppColors.yellow,
                  expand: true,
                ),
        ),
        if (MediaQuery.sizeOf(context).width >= 1024)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              tr('Phím cách: lật thẻ. Mũi tên trái: chưa nhớ, phải: đã nhớ, lên: nghe lại.'),
              style: _note,
            ),
          ),
      ],
    );
  }

  Widget _answers() {
    final missed = _button(
      tr('Chưa nhớ'),
      () => _answer(false),
      key: 'flashcards-missed',
      icon: Icons.replay_rounded,
      color: AppColors.coral,
      expand: true,
    );
    final known = _button(
      tr('Đã nhớ'),
      () => _answer(true),
      key: 'flashcards-known',
      icon: Icons.check_rounded,
      expand: true,
    );
    return _largeText(context) && MediaQuery.sizeOf(context).width < 480
        ? Column(children: [known, const SizedBox(height: 12), missed])
        : Row(
            children: [
              Expanded(child: missed),
              const SizedBox(width: 14),
              Expanded(child: known),
            ],
          );
  }

  Widget _summary() {
    final missed = _round.missed;
    final total = _round.cards.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        InkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.emoji_events_rounded,
                size: 56,
                color: AppColors.ink,
              ),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  missed.isEmpty
                      ? tr('Bạn nhớ hết cả {0} từ!', [total])
                      : tr('Bạn nhớ ngay {0} trên {1} từ.',
                          [total - missed.length, total]),
                  key: const Key('flashcards-result'),
                  textAlign: TextAlign.center,
                  style: _heading.copyWith(fontSize: 22),
                ),
              ),
              if (widget.reviewTaskId case final taskId?) ...[
                const SizedBox(height: 10),
                _ReviewReport(taskId),
              ],
              if (missed.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  tr('Từ cần xem lại'),
                  style: _heading.copyWith(fontSize: 16),
                ),
                for (final card in missed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text.rich(
                      TextSpan(
                        text: card.word,
                        children: [
                          if (card.meaning != null)
                            TextSpan(
                              text: '  ${card.meaning}',
                              style: _note.copyWith(fontSize: 15),
                            ),
                        ],
                      ),
                      style: _heading.copyWith(fontSize: 17),
                    ),
                  ),
              ],
              const SizedBox(height: 20),
              if (missed.isNotEmpty) ...[
                _button(
                  tr('Ôn từ chưa nhớ'),
                  () => _start(FlashcardRound(missed)),
                  key: 'flashcards-repeat-missed',
                  icon: Icons.replay_rounded,
                  expand: true,
                ),
                const SizedBox(height: 14),
              ],
              _button(
                widget.onNewRound == null
                    ? tr('Học lại từ đầu')
                    : tr('Vòng mới'),
                widget.onNewRound ?? () => _start(FlashcardRound(widget.cards)),
                key: 'flashcards-again',
                icon: Icons.style_rounded,
                color:
                    missed.isEmpty ? AppColors.duoGreen : AppColors.softWhite,
                expand: true,
              ),
              const SizedBox(height: 14),
              _button(
                widget.reviewTaskId == null
                    ? tr('Chọn bộ thẻ khác')
                    : tr('Về lớp học'),
                widget.reviewTaskId == null
                    ? widget.onChooseOther
                    : widget.onLeave,
                key: 'flashcards-other',
                color: AppColors.softWhite,
                expand: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Whether the group heard that this review was done.
class _ReviewReport extends ConsumerWidget {
  const _ReviewReport(this.taskId);
  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reviewFinishedProvider(taskId));
    if (report.hasError && !report.isLoading) {
      return _button(
        tr('Chưa báo được cho lớp. Thử lại'),
        () => ref.invalidate(reviewFinishedProvider(taskId)),
        key: 'flashcards-review-retry',
        color: AppColors.coral,
        expand: true,
      );
    }
    return Semantics(
      liveRegion: true,
      child: Text(
        switch (report.valueOrNull) {
          null => tr('Đang báo cho lớp...'),
          true => tr('Lớp đã ghi nhận bài ôn của bạn.'),
          false => tr('Bài ôn đã hết hạn nên không tính nữa.'),
        },
        key: const Key('flashcards-review-report'),
        textAlign: TextAlign.center,
        style: _note.copyWith(fontSize: 15),
      ),
    );
  }
}
