import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/widgets/app_back_button.dart';
import '../../shared/widgets/graph_paper_background.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import '../../shared/widgets/word_audio_button.dart';
import '../language_profile/presentation/language_profile_provider.dart';
import '../solo_arena/domain/arena_models.dart';
import '../solo_arena/presentation/widgets/arena_question.dart';
import 'my_words.dart';
import 'word_game.dart';
import 'word_memory.dart';

const _heading = TextStyle(
  color: AppColors.ink,
  fontFamily: 'Nunito',
  fontWeight: FontWeight.w900,
);

/// An arena game with the words of the own album: no clock, coins or opponent.
class WordGameScreen extends ConsumerStatefulWidget {
  const WordGameScreen({super.key, required this.game, this.language});

  final ArenaGame game;

  /// Null for the language being learned.
  final String? language;

  @override
  ConsumerState<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends ConsumerState<WordGameScreen> {
  /// How long a right answer stays; after a wrong one the person goes on.
  static const _rightAnswerStays = Duration(milliseconds: 1100);

  /// Null until the words are there. A photo that arrives later must not
  /// change the questions somebody is answering.
  List<WordQuestion>? _round;
  int _serial = 0;
  int _index = 0;
  int _right = 0;
  ArenaVerdict? _verdict;
  final _missed = <MyWord>[];
  Timer? _next;

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  List<WordQuestion> _build(List<MyWord> all) {
    final language = widget.language ??
        practiceLanguage(
          all,
          learning:
              ref.read(languageProfileProvider).profile?.learningLanguageCode,
        );
    final words = findMyWords(all, language: language);
    return buildWordRound(
      widget.game,
      words,
      first: _missed.isNotEmpty
          ? _missed
          : sortByNeed(
              words,
              ref.read(wordMemoryProvider).valueOrNull ?? const {},
              DateTime.now(),
            ).due,
    );
  }

  void _again() => setState(() {
        _round = _build(ref.read(myWordsProvider).valueOrNull ?? const []);
        _serial++;
        _index = _right = 0;
        _verdict = null;
        _missed.clear();
      });

  void _answer({int? choice, String? text}) {
    if (_verdict != null) return;
    final question = _round![_index];
    final verdict = question.grade(choice: choice, text: text);
    final missed = question.missed(choice: choice, text: text);
    setState(() {
      _verdict = verdict;
      if (verdict.isCorrect) _right++;
      _missed.addAll(missed);
    });
    unawaited(ref.read(wordMemoryRecorderProvider)({
      for (final word in question.words) word.word: !missed.contains(word),
    }));
    if (verdict.isCorrect) {
      HapticFeedback.lightImpact();
      _next = Timer(_rightAnswerStays, _goOn);
    } else {
      HapticFeedback.heavyImpact();
    }
  }

  void _goOn() => setState(() {
        _index++;
        _verdict = null;
      });

  void _leave() =>
      context.canPop() ? context.pop() : context.go('/storage/words');

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(myWordsProvider);
    // The game waits for it, but works without it.
    final memory = ref.watch(wordMemoryProvider);
    if (words.valueOrNull case final all?
        when !words.isLoading && (memory.hasValue || memory.hasError)) {
      _round ??= _build(all);
    }
    final round = _round;
    final playing = round != null && _index < round.length;
    return GraphPaperScaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 6),
                  child: Row(
                    children: [
                      AppBackButton(
                          key: const Key('word-game-back'), onPressed: _leave),
                      Expanded(
                        child: Text(
                          tr(widget.game.label),
                          style: _heading.copyWith(fontSize: 22),
                        ),
                      ),
                      if (playing)
                        Text(
                          '${_index + 1}/${round.length}',
                          key: const Key('word-game-place'),
                          style: _heading.copyWith(fontSize: 16),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: round == null
                      ? words.hasError
                          ? _message(
                              tr('Chưa mở được từ trong album của bạn.'),
                              tr('Thử lại'),
                              () => ref.invalidate(myWordsProvider),
                            )
                          : const Center(child: CircularProgressIndicator())
                      : round.isEmpty
                          ? _message(
                              tr('Trò này cần thêm từ trong album của bạn.'),
                              tr('Chụp ảnh'),
                              () => context.push('/scan'),
                            )
                          : playing
                              ? _question(round[_index], round.length)
                              : _summary(round.length),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(String text, String action, VoidCallback onPressed) =>
      InkMessage(
        icon: Icons.menu_book_rounded,
        title: text,
        action: _button(action, onPressed, key: 'word-game-action'),
      );

  Widget _question(WordQuestion question, int total) {
    final verdict = _verdict;
    return ListView(
      // A new question starts at the top.
      key: ValueKey('$_serial-$_index'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        ArenaProgress(position: _index + 1, total: total),
        const SizedBox(height: 16),
        ArenaQuestionCard(
          turn: question.turn,
          shieldSaved: false,
          graded: verdict != null,
        ),
        const SizedBox(height: 16),
        ArenaAnswers(
          turn: question.turn,
          serial: _serial,
          verdict: verdict,
          onChoice:
              verdict == null ? (choice) => _answer(choice: choice) : null,
          onText: verdict == null ? (text) => _answer(text: text) : null,
        ),
        if (verdict != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                Text(
                  verdict.isCorrect ? tr('Chính xác!') : tr('Chưa đúng'),
                  key: const Key('word-game-verdict'),
                  style: _heading.copyWith(
                    fontSize: 20,
                    color: verdict.isCorrect
                        ? const Color(0xFF2F7A00)
                        : const Color(0xFFB42318),
                  ),
                ),
                // Pairs show the right links by their colours.
                if (question.words case [final word])
                  Text(
                    '${word.word} = ${word.meaning}',
                    textAlign: TextAlign.center,
                    style: _heading.copyWith(fontSize: 17),
                  ),
              ],
            ),
          ),
          if (!verdict.isCorrect) ...[
            const SizedBox(height: 14),
            Focus(
              autofocus: true,
              onKeyEvent: (_, event) {
                if (event is! KeyDownEvent ||
                    event.logicalKey != LogicalKeyboardKey.enter) {
                  return KeyEventResult.ignored;
                }
                _goOn();
                return KeyEventResult.handled;
              },
              child: _button(tr('Tiếp tục'), _goOn,
                  key: 'word-game-next', color: AppColors.yellow),
            ),
          ],
        ],
      ],
    );
  }

  Widget _summary(int total) => ListView(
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
                    tr('Bạn đúng {0} trên {1} câu.', [_right, total]),
                    key: const Key('word-game-result'),
                    textAlign: TextAlign.center,
                    style: _heading.copyWith(fontSize: 22),
                  ),
                ),
                if (_missed.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    tr('Từ cần xem lại'),
                    style: _heading.copyWith(fontSize: 16),
                  ),
                  for (final word in _missed)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: word.word,
                                children: [
                                  TextSpan(
                                    text: '  ${word.meaning}',
                                    style: const TextStyle(
                                      color: AppColors.mutedInk,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              style: _heading.copyWith(fontSize: 17),
                            ),
                          ),
                          WordAudioButton(
                            word: word.word,
                            languageCode: word.language,
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                _button(tr('Vòng mới'), _again, key: 'word-game-again'),
                const SizedBox(height: 14),
                _button(tr('Quay lại'), _leave,
                    key: 'word-game-leave', color: AppColors.softWhite),
              ],
            ),
          ),
        ],
      );

  Widget _button(
    String label,
    VoidCallback onPressed, {
    required String key,
    Color color = AppColors.duoGreen,
  }) =>
      StickerButton(
        key: Key(key),
        label: label,
        minHeight: 52,
        fontSize: 16,
        expand: true,
        surfaceColor: color,
        onPressed: onPressed,
      );
}
