import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/entry_pictures.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../domain/arena_models.dart';

/// The icon of a game. Games share one colour: the icon and the name tell them
/// apart, and a stronger colour is left for the chosen one.
IconData arenaGameIcon(ArenaGame game) => switch (game) {
      ArenaGame.quiz => Icons.lightbulb_rounded,
      ArenaGame.chain => Icons.link_rounded,
      ArenaGame.truefalse => Icons.rule_rounded,
      ArenaGame.pairs => Icons.extension_rounded,
      ArenaGame.scramble => Icons.abc_rounded,
      ArenaGame.missing => Icons.edit_rounded,
      ArenaGame.listen => Icons.volume_up_rounded,
    };

/// The scene of a game on a tile, and the ground all games share there.
EntryPicture arenaGamePicture(ArenaGame game) => switch (game) {
      ArenaGame.quiz || ArenaGame.chain => EntryPicture.meaning,
      ArenaGame.truefalse => EntryPicture.trueFalse,
      ArenaGame.pairs => EntryPicture.pairs,
      ArenaGame.scramble => EntryPicture.letters,
      ArenaGame.missing => EntryPicture.missing,
      ArenaGame.listen => EntryPicture.listen,
    };
const arenaGround = Color(0xFFD9ECFF);

/// The games to choose from as tiles; the lobby and the challenge sheet share it.
class ArenaGamePicker extends StatelessWidget {
  const ArenaGamePicker({
    super.key,
    required this.value,
    required this.language,
    required this.onChanged,
  });

  final ArenaGame value;

  /// Games that do not work in it are dimmed.
  final String language;
  final ValueChanged<ArenaGame>? onChanged;

  @override
  Widget build(BuildContext context) {
    final allGames = ArenaGame.playable.every((g) => g.availableIn(language));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth < 330 ? 2 : 3;
            final width = (box.maxWidth - 10 * (columns - 1)) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final game in ArenaGame.playable)
                  SizedBox(
                      width: width,
                      child: _tile(game, game.availableIn(language))),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          tr(value.description),
          key: const Key('arena-game-description'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.mutedInk,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (!allGames) ...[
          const SizedBox(height: 4),
          Text(
            tr('Xếp chữ và Chữ còn thiếu chưa có cho {0}.',
                [languageInSentence(language)]),
            key: const Key('arena-games-missing'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Widget _tile(ArenaGame game, bool available) {
    final selected = game == value;
    return Semantics(
      button: true,
      enabled: available,
      selected: selected,
      label: tr(game.label),
      excludeSemantics: true,
      child: Opacity(
        opacity: available ? 1 : .4,
        child: InkWell(
          key: Key('arena-game-${game.name}'),
          borderRadius: BorderRadius.circular(18),
          onTap:
              onChanged == null || !available ? null : () => onChanged!(game),
          child: InkCard(
            color: selected ? AppColors.yellow : AppColors.softWhite,
            borderWidth: selected ? 3 : 2,
            elevation: selected ? 4 : 2,
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 9),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.softWhite : AppColors.paleGold,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child:
                      Icon(arenaGameIcon(game), color: AppColors.ink, size: 25),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tr(game.label),
                    maxLines: 1,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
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

/// Two big buttons: the meaning fits, or it does not. The left and right arrow
/// keys answer as well.
class TrueFalseBoard extends StatelessWidget {
  const TrueFalseBoard({
    super.key,
    required this.chosen,
    required this.correct,
    required this.onAnswer,
  });

  /// 0 for true and 1 for false, as on the server.
  final int? chosen;

  /// Null until the server has graded the question.
  final int? correct;
  final ValueChanged<int>? onAnswer;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final choice = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => 0,
      LogicalKeyboardKey.arrowRight => 1,
      _ => null,
    };
    if (choice == null || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    onAnswer?.call(choice);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Row(
          children: [
            Expanded(
              child: _button(0, tr('Đúng'), Icons.thumb_up_alt_rounded,
                  const Color(0xFFC9EE9B)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _button(1, tr('Sai'), Icons.thumb_down_alt_rounded,
                  const Color(0xFFFFC7B8)),
            ),
          ],
        ),
      );

  Widget _button(int index, String label, IconData icon, Color color) {
    final graded = correct != null;
    final right = correct == index;
    final wrong = graded && chosen == index && !right;
    final enabled = onAnswer != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? () => onAnswer!(index) : null,
      child: InkWell(
        key: Key('arena-option-$index'),
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? () => onAnswer!(index) : null,
        child: InkCard(
          color: graded
              ? right
                  ? const Color(0xFFB9EE8D)
                  : wrong
                      ? const Color(0xFFFFB5A3)
                      : AppColors.softWhite
              : color,
          borderWidth: chosen == index ? 3 : 2,
          elevation: chosen == index ? 1 : 4,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
          child: Column(
            children: [
              // The mark replaces the thumb, so the result is not only a colour.
              Icon(
                right
                    ? Icons.check_circle_rounded
                    : wrong
                        ? Icons.cancel_rounded
                        : icon,
                color: AppColors.ink,
                size: 40,
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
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

/// Build the word from its shuffled letters, by tap or by keyboard.
class ScrambleBoard extends StatefulWidget {
  const ScrambleBoard({super.key, required this.turn, required this.onAnswer});

  final ArenaTurn turn;

  /// Null while the server is grading or has graded the question.
  final ValueChanged<String>? onAnswer;

  @override
  State<ScrambleBoard> createState() => _ScrambleBoardState();
}

class _ScrambleBoardState extends State<ScrambleBoard> {
  final _picked = <int>[];

  /// Letters given by the 50:50 skill stay in place.
  late final int _locked;

  @override
  void initState() {
    super.initState();
    for (final letter in (widget.turn.hint ?? '').split('')) {
      final index = _freeIndexOf(letter);
      if (index != null) _picked.add(index);
    }
    _locked = _picked.length;
  }

  int? _freeIndexOf(String letter) {
    for (final (index, option) in widget.turn.options.indexed) {
      if (option == letter && !_picked.contains(index)) return index;
    }
    return null;
  }

  bool get _full => _picked.length == widget.turn.options.length;
  bool get _enabled => widget.onAnswer != null;

  void _submit() => widget.onAnswer
      ?.call(_picked.map((index) => widget.turn.options[index]).join());

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !_enabled) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      if (_picked.length > _locked) setState(_picked.removeLast);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter && _full) {
      _submit();
      return KeyEventResult.handled;
    }
    final index = _freeIndexOf((event.character ?? '').toLowerCase());
    if (index == null) return KeyEventResult.ignored;
    setState(() => _picked.add(index));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.turn.options;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var place = 0; place < options.length; place++)
                _LetterTile(
                  key: Key('arena-slot-$place'),
                  letter:
                      place < _picked.length ? options[_picked[place]] : null,
                  color: place < _locked ? AppColors.mint : AppColors.yellow,
                  onTap: _enabled && place >= _locked && place < _picked.length
                      ? () => setState(() => _picked.removeAt(place))
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, letter) in options.indexed)
                Visibility.maintain(
                  visible: !_picked.contains(index),
                  child: _LetterTile(
                    key: Key('arena-letter-$index'),
                    letter: letter,
                    raised: true,
                    onTap: _enabled && !_picked.contains(index)
                        ? () => setState(() => _picked.add(index))
                        : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _SubmitButton(onPressed: _enabled && _full ? _submit : null),
        ],
      ),
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({
    super.key,
    required this.letter,
    required this.onTap,
    this.color = AppColors.softWhite,
    this.raised = false,
  });

  final String? letter;
  final VoidCallback? onTap;
  final Color color;
  final bool raised;

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        label: letter,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.square(
            dimension: 48,
            child: InkCard(
              radius: 12,
              padding: EdgeInsets.zero,
              color: letter == null ? const Color(0xFFF3EFE6) : color,
              elevation: raised ? 3 : 0,
              child: Center(
                child: Text(
                  (letter ?? '').toUpperCase(),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Link four words with their meanings: tap a word, then its meaning.
class PairsBoard extends StatefulWidget {
  const PairsBoard({
    super.key,
    required this.turn,
    required this.onAnswer,
    this.answer,
  });

  final ArenaTurn turn;
  final ValueChanged<String>? onAnswer;

  /// The right links, known once the server has graded the question.
  final String? answer;

  @override
  State<PairsBoard> createState() => _PairsBoardState();
}

class _PairsBoardState extends State<PairsBoard> {
  static const _colors = [
    AppColors.yellow,
    Color(0xFFA9DCFB),
    Color(0xFFFFAF94),
    Color(0xFFE3BDF3),
  ];

  /// Word index to meaning index.
  final _links = <int, int>{};
  late final int _locked;
  int? _word;

  @override
  void initState() {
    super.initState();
    final hint = widget.turn.hint ?? '';
    for (var index = 0; index < hint.length; index++) {
      _links[index] = int.parse(hint[index]);
    }
    _locked = hint.length;
    _word = _nextWord();
  }

  int? _nextWord() {
    for (var index = 0; index < widget.turn.words.length; index++) {
      if (!_links.containsKey(index)) return index;
    }
    return null;
  }

  void _tapWord(int index) => setState(() {
        _links.remove(index);
        _word = index;
      });

  void _tapMeaning(int index) => setState(() {
        final owner = _ownerOf(index);
        if (owner != null) {
          _links.remove(owner);
          _word = owner;
        } else if (_word != null) {
          _links[_word!] = index;
          _word = _nextWord();
        }
      });

  int? _ownerOf(int meaning) {
    for (final MapEntry(:key, :value) in _links.entries) {
      if (value == meaning) return key;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onAnswer != null;
    final words = widget.turn.words;
    final full = _links.length == words.length;
    return Column(
      children: [
        for (var row = 0; row < words.length; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _wordCard(row, enabled)),
                  const SizedBox(width: 14),
                  Expanded(child: _meaningCard(row, enabled)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 5),
        _SubmitButton(
          onPressed: enabled && full
              ? () => widget.onAnswer!([
                    for (var index = 0; index < words.length; index++)
                      _links[index],
                  ].join())
              : null,
        ),
      ],
    );
  }

  Widget _wordCard(int index, bool enabled) {
    final answer = widget.answer;
    return _PairCard(
      key: Key('arena-word-$index'),
      text: widget.turn.words[index],
      color: _links.containsKey(index) ? _colors[index] : AppColors.softWhite,
      active: enabled && _word == index,
      correct: answer == null ? null : answer[index] == '${_links[index]}',
      onTap: enabled && index >= _locked ? () => _tapWord(index) : null,
    );
  }

  Widget _meaningCard(int index, bool enabled) {
    // Once graded, every meaning takes the colour of its real word.
    final owner = widget.answer?.indexOf('$index') ?? _ownerOf(index);
    return _PairCard(
      key: Key('arena-meaning-$index'),
      text: widget.turn.options[index],
      color: owner == null ? AppColors.softWhite : _colors[owner],
      onTap: enabled && (owner == null || owner >= _locked)
          ? () => _tapMeaning(index)
          : null,
    );
  }
}

class _PairCard extends StatelessWidget {
  const _PairCard({
    super.key,
    required this.text,
    required this.color,
    required this.onTap,
    this.active = false,
    this.correct,
  });

  final String text;
  final Color color;
  final bool active;
  final bool? correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: InkCard(
            color: color,
            borderWidth: active ? 3.6 : 2.2,
            elevation: active ? 5 : 3,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (correct != null)
                  Icon(
                    correct!
                        ? Icons.check_circle_rounded
                        : Icons.cancel_rounded,
                    color: AppColors.ink,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      );
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onPressed == null ? .45 : 1,
        child: StickerButton(
          key: const Key('arena-submit'),
          label: tr('Trả lời'),
          minHeight: 52,
          fontSize: 17,
          expand: true,
          surfaceColor: AppColors.duoGreen,
          borderColor: AppColors.ink,
          onPressed: onPressed,
        ),
      );
}
