import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../domain/arena_models.dart';
import '../providers/arena_provider.dart';
import 'arena_games.dart';

// The parts of a question, for matches and for practice with own words.

class ArenaProgress extends StatelessWidget {
  const ArenaProgress({super.key, required this.position, required this.total});
  final int position;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('Câu {0} trên {1}', [position, total]),
        excludeSemantics: true,
        child: Row(
          children: [
            for (var index = 1; index <= total; index++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: index < position
                        ? AppColors.blue
                        : index == position
                            ? AppColors.yellow
                            : AppColors.softWhite,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.ink, width: 1.4),
                  ),
                ),
              ),
          ],
        ),
      );
}

class ArenaQuestionCard extends StatelessWidget {
  const ArenaQuestionCard({
    super.key,
    required this.turn,
    required this.shieldSaved,
    required this.graded,
  });
  final ArenaTurn turn;
  final bool shieldSaved;
  final bool graded;

  String get _title => switch (turn.game) {
        ArenaGame.quiz => turn.toMeaning
            ? tr('Từ này nghĩa là gì?')
            : tr('Từ {0} nào đúng?', [languageInSentence(turn.language)]),
        ArenaGame.chain => tr('Từ nào bắt đầu bằng chữ “{0}”?',
            [(turn.letter ?? turn.prompt.characters.last).toUpperCase()]),
        ArenaGame.pairs => tr('Ghép mỗi từ với nghĩa của nó'),
        ArenaGame.scramble =>
          tr('Xếp chữ thành từ {0}', [languageInSentence(turn.language)]),
        ArenaGame.missing => tr('Chữ nào còn thiếu?'),
        ArenaGame.listen => tr('Bạn vừa nghe từ nào?'),
        ArenaGame.truefalse => tr('Từ này có nghĩa như bên dưới không?'),
      };

  static const _promptStyle = TextStyle(
    color: AppColors.ink,
    fontSize: 28,
    fontWeight: FontWeight.w900,
  );

  Widget _prompt() => switch (turn.game) {
        ArenaGame.pairs => const SizedBox.shrink(),
        ArenaGame.listen => _ListenPrompt(
            key: ValueKey('listen-${turn.position}'),
            word: turn.prompt,
            spoken: turn.spoken,
            language: turn.language,
            reveal: graded,
          ),
        ArenaGame.chain => Text.rich(
            TextSpan(children: [
              TextSpan(text: turn.prompt.characters.skipLast(1).toString()),
              // The letter to continue with.
              TextSpan(
                text: turn.prompt.characters.last,
                style: const TextStyle(
                  color: Color(0xFFB42318),
                  decoration: TextDecoration.underline,
                ),
              ),
            ]),
            key: const Key('arena-prompt'),
            textAlign: TextAlign.center,
            style: _promptStyle,
          ),
        _ => Text(
            turn.prompt,
            key: const Key('arena-prompt'),
            textAlign: TextAlign.center,
            style: turn.game == ArenaGame.missing
                ? _promptStyle.copyWith(fontSize: 34, letterSpacing: 4)
                : _promptStyle,
          ),
      };

  @override
  Widget build(BuildContext context) => InkCard(
        color: turn.doubled ? AppColors.paleGold : AppColors.softWhite,
        child: Column(
          children: [
            Text(
              shieldSaved ? tr('Khiên đã đỡ giúp bạn. Chọn lại nhé!') : _title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    shieldSaved ? const Color(0xFF0B6FA8) : AppColors.mutedInk,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            _prompt(),
            if (turn.note case final note?)
              Text(
                note,
                key: const Key('arena-note'),
                textAlign: TextAlign.center,
                style: turn.game == ArenaGame.truefalse
                    ? _promptStyle.copyWith(
                        fontSize: 22, color: const Color(0xFF0B6FA8))
                    : const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
              ),
          ],
        ),
      );
}

/// Reads the word aloud and shows it only after the answer.
class _ListenPrompt extends ConsumerStatefulWidget {
  const _ListenPrompt({
    super.key,
    required this.word,
    required this.spoken,
    required this.language,
    required this.reveal,
  });
  final String word;
  final String spoken;
  final String language;
  final bool reveal;

  @override
  ConsumerState<_ListenPrompt> createState() => _ListenPromptState();
}

class _ListenPromptState extends ConsumerState<_ListenPrompt> {
  /// A device without a voice for the language still has a question it can answer.
  bool _noVoice = false;

  @override
  void initState() {
    super.initState();
    _speak();
  }

  Future<void> _speak() async {
    try {
      await ref
          .read(arenaTtsProvider)
          .speak(widget.spoken, languageCode: widget.language);
    } catch (_) {
      if (mounted) setState(() => _noVoice = true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SizedBox(height: 6),
          StickerButton(
            key: const Key('arena-listen'),
            label: tr('Nghe lại'),
            icon: const Icon(Icons.volume_up_rounded, size: 26),
            surfaceColor: AppColors.yellow,
            borderColor: AppColors.ink,
            minHeight: 52,
            fontSize: 17,
            onPressed: _speak,
          ),
          const SizedBox(height: 8),
          // Keeps its line while hidden, so the options do not move.
          if (widget.reveal || _noVoice)
            Text(
              widget.word,
              key: const Key('arena-prompt'),
              style: ArenaQuestionCard._promptStyle,
            )
          else
            const Text('', style: ArenaQuestionCard._promptStyle),
        ],
      );
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.text,
    this.letter = false,
    required this.removed,
    required this.chosen,
    required this.correct,
    required this.onTap,
  });

  final String text;

  /// One big letter instead of a line of text.
  final bool letter;
  final bool removed;
  final bool chosen;

  /// Null until the server has graded the question.
  final bool? correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (correct == true) {
      color = const Color(0xFFB9EE8D);
    } else if (chosen && correct == false) {
      color = const Color(0xFFFFB5A3);
    } else if (chosen) {
      color = AppColors.yellow;
    } else {
      color = AppColors.softWhite;
    }
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: AnimatedOpacity(
        opacity: removed ? .25 : 1,
        duration: const Duration(milliseconds: 220),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: InkCard(
            color: color,
            elevation: chosen ? 1 : 3,
            padding:
                EdgeInsets.symmetric(horizontal: letter ? 4 : 16, vertical: 13),
            child: letter
                ? Center(
                    child: Text(text.toUpperCase(),
                        style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 26,
                            fontWeight: FontWeight.w900)))
                : Row(
                    children: [
                      Expanded(
                        child: Text(
                          text,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            decoration:
                                removed ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      if (correct == true)
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.ink)
                      else if (chosen && correct == false)
                        const Icon(Icons.cancel_rounded, color: AppColors.ink),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// The ways to answer a question: letters, pairs, two big buttons or options.
class ArenaAnswers extends StatelessWidget {
  const ArenaAnswers({
    super.key,
    required this.turn,
    required this.verdict,
    required this.onChoice,
    required this.onText,
    this.serial = 0,
    this.pendingChoice,
  });

  final ArenaTurn turn;

  /// Changes when the same question is asked again.
  final int serial;

  /// Null until the question has been graded.
  final ArenaVerdict? verdict;
  final int? pendingChoice;

  /// Null while no answer is taken.
  final ValueChanged<int>? onChoice;
  final ValueChanged<String>? onText;

  @override
  Widget build(BuildContext context) {
    final key = ValueKey('board-${turn.position}-$serial');
    return switch (turn.game) {
      ArenaGame.scramble =>
        ScrambleBoard(key: key, turn: turn, onAnswer: onText),
      ArenaGame.pairs => PairsBoard(
          key: key,
          turn: turn,
          answer: verdict?.answer,
          onAnswer: onText,
        ),
      ArenaGame.truefalse => TrueFalseBoard(
          key: key,
          chosen: verdict?.choice ?? pendingChoice,
          correct: verdict?.correctIndex,
          onAnswer: onChoice,
        ),
      ArenaGame.missing => Row(
          children: [
            for (var index = 0; index < turn.options.length; index++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(5, 0, 5, 11),
                  child: _option(index),
                ),
              ),
          ],
        ),
      _ => Column(
          children: [
            for (var index = 0; index < turn.options.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: _option(index),
              ),
          ],
        ),
    };
  }

  Widget _option(int index) => _OptionButton(
        key: Key('arena-option-$index'),
        text: turn.options[index],
        letter: turn.game == ArenaGame.missing,
        removed: turn.removed.contains(index),
        chosen: (verdict?.choice ?? pendingChoice) == index,
        correct: verdict == null ? null : verdict!.correctIndex == index,
        onTap: onChoice != null && !turn.removed.contains(index)
            ? () => onChoice!(index)
            : null,
      );
}
