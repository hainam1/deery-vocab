import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../../core/constants/app_colors.dart';
import '../../../../../shared/widgets/sticker_button.dart';
import '../../../../library/application/library_media_loader.dart';
import '../../../application/lesson_question_builder.dart';
import '../../../domain/lesson_game.dart';
import '../../../presentation/widgets/lesson_photo_view.dart';
import '../../../../../core/i18n/tr.dart';
import '../../../../../core/utils/word_reading.dart';

class PhotoMultiFillScreen extends StatefulWidget {
  const PhotoMultiFillScreen({
    super.key,
    required this.question,
    required this.items,
    required this.mediaLoader,
    required this.onChanged,
    required this.onSubmit,
    this.initialDraftJson,
    this.enabled = true,
    this.loadHints,
  });

  final BuiltPhotoMultiFillQuestion question;
  final List<LessonMasteryItem> items;
  final LibraryMediaLoader mediaLoader;
  final ValueChanged<String> onChanged;

  /// The typed words, and the words that the last hint had written out.
  final void Function(Map<String, String> answers, Set<String> answersShown)
      onSubmit;
  final String? initialDraftJson;
  final bool enabled;
  final Future<LessonWordHints> Function(LessonMasteryItem)? loadHints;

  @override
  State<PhotoMultiFillScreen> createState() => _PhotoMultiFillScreenState();
}

class _PhotoMultiFillScreenState extends State<PhotoMultiFillScreen> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String> _committedText = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, int> _hintLevels = {};
  final Map<String, Future<LessonWordHints>> _hintFutures = {};
  static const _hintDuration = Duration(seconds: 5);

  /// The hint level that writes out the word itself.
  static const _answerHint = 3;
  static final _whitespace = RegExp(r'\s');
  static final _stripSpaces = FilteringTextInputFormatter.deny(_whitespace);
  // Latin letters with their marks, apostrophes, hyphens and spaces.
  static final _latin =
      RegExp(r'^[\u0000-\u036F\u1E00-\u1EFF\u2010-\u2019\s]*$');
  final Set<String> _visibleHints = {};
  final Map<String, Timer> _hintTimers = {};

  @override
  void initState() {
    super.initState();
    if (kIsWeb) SemanticsBinding.instance.addSemanticsEnabledListener(_refresh);
    Map<String, Object?> draft = {};
    Map<String, Object?> savedHints = {};
    try {
      final json = jsonDecode(widget.initialDraftJson ?? '{}') as Map;
      if (json['question_id'] == widget.question.id) {
        draft = (json['letters'] as Map).cast<String, Object?>();
        if (json['hint_levels'] is Map) {
          savedHints = (json['hint_levels'] as Map).cast<String, Object?>();
        }
      }
    } on Object {
      // A malformed draft must not prevent opening the frozen question.
    }
    for (final item in widget.items) {
      final level = savedHints[item.id];
      _hintLevels[item.id] = level is int ? level.clamp(0, _answerHint) : 0;
      final characters = item.answerNormalized.characters.toList();
      final saved = draft[item.id];
      final controller = TextEditingController(
          text: [
        for (var i = 0; i < characters.length; i++)
          if (characters[i].trim().isNotEmpty)
            saved is List && i < saved.length && saved[i] is String
                ? (saved[i] as String).characters.take(1).toString()
                : ' ',
      ].join().trimRight());
      _committedText[item.id] = controller.text;
      var previous = controller.value;
      _controllers[item.id] = controller
        ..addListener(() {
          final value = controller.value;
          final edited = value.text != previous.text ||
              (_isComposing(previous) && !_isComposing(value));
          previous = value;
          _refresh();
          if (edited) _editWord(item, value);
        });
      _focusNodes[item.id] = FocusNode()..addListener(_refresh);
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      SemanticsBinding.instance.removeSemanticsEnabledListener(_refresh);
    }
    for (final timer in _hintTimers.values) {
      timer.cancel();
    }
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  bool _isComposing(TextEditingValue value) =>
      value.isComposingRangeValid && !value.composing.isCollapsed;

  // Flutter's web accessibility input can send IME updates without a
  // composing range. Rewriting those updates can cancel the browser's IME.
  bool get _usesWebSemantics =>
      kIsWeb && SemanticsBinding.instance.semanticsEnabled;

  // Phone keyboards and Vietnamese input keep a Latin word "composing" until
  // a space, so those letters count at once. Pinyin or kana are not the answer
  // until the input method has turned them into characters.
  bool _isPreview(LessonMasteryItem item, TextEditingValue value) =>
      _isComposing(value) && !_latin.hasMatch(item.answerNormalized);

  void _editWord(LessonMasteryItem item, TextEditingValue value) {
    if (_isPreview(item, value)) return;
    var text = value.text.replaceAll(_whitespace, '');
    final limit = item.answerNormalized.characters
        .where((character) => character.trim().isNotEmpty)
        .length;
    if (text.characters.length > limit) {
      // Only an input method that is composing gets past the length limit.
      if (!_isComposing(value)) return;
      text = text.characters.take(limit).toString();
    }
    if (text == _committedText[item.id]) return;
    _committedText[item.id] = text;
    _changed();
  }

  List<String?> _letters(LessonMasteryItem item) {
    final input = _committedText[item.id]!.characters.toList();
    var index = 0;
    return [
      for (final character in item.answerNormalized.characters)
        if (character.trim().isEmpty)
          null
        else
          index < input.length ? input[index++] : '',
    ];
  }

  Map<String, String> get _answers => {
        for (final item in widget.items)
          item.id: _letters(item).map((character) => character ?? ' ').join(),
      };

  bool get _complete => widget.items.every((item) {
        final value = _controllers[item.id]!.value;
        return !_isPreview(item, value) &&
            value.text.replaceAll(_whitespace, '') == _committedText[item.id] &&
            _letters(item).every((character) =>
                character == null || character.trim().isNotEmpty);
      });

  void _changed() {
    widget.onChanged(jsonEncode({
      'question_id': widget.question.id,
      'letters': {
        for (final item in widget.items) item.id: _letters(item),
      },
      'hint_levels': _hintLevels,
    }));
  }

  Future<LessonWordHints> _hintFuture(LessonMasteryItem item) =>
      _hintFutures.putIfAbsent(
          item.id,
          () =>
              widget.loadHints?.call(item) ??
              Future.value(const LessonWordHints()));

  void _showHint(LessonMasteryItem item) {
    _hintTimers.remove(item.id)?.cancel();
    setState(() {
      _hintLevels[item.id] = (_hintLevels[item.id]! + 1).clamp(0, _answerHint);
      _visibleHints.add(item.id);
    });
    _changed();
    // Count five seconds after metadata loads, so slow loading does not consume
    // the time available to read the hint.
    void startTimer() {
      if (!mounted) return;
      _hintTimers.remove(item.id)?.cancel();
      _hintTimers[item.id] = Timer(_hintDuration, () {
        if (!mounted) return;
        setState(() => _visibleHints.remove(item.id));
        _hintTimers.remove(item.id);
      });
    }

    _hintFuture(item).then<void>((_) => startTimer(),
        onError: (Object _, StackTrace __) => startTimer());
  }

  // Enter and the keyboard's "next" key go to the next word, not to the bulb.
  void _focusNext(String itemId) {
    final next = widget.items.indexWhere((item) => item.id == itemId) + 1;
    if (next < widget.items.length) {
      _focusLetter(widget.items[next].id, 0);
    } else {
      _focusNodes[itemId]!.unfocus();
    }
  }

  void _focusLetter(String itemId, int index) {
    final controller = _controllers[itemId]!;
    if (_isComposing(controller.value)) return;
    final characters = controller.text.characters;
    controller.selection = TextSelection(
        baseOffset: characters.take(index).toString().length,
        extentOffset: characters.take(index + 1).toString().length);
    // EditableText opens the keyboard after Flutter attaches the input client.
    _focusNodes[itemId]!.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final byId = {for (final item in widget.items) item.id: item};
    final first = widget.items.first;
    return Column(
      key: Key('photo-multi-fill-question-${widget.question.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Điền từ cho đồ vật'),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(tr('Nhìn ảnh và nhập từ vào các ô của từng đồ vật được đánh số.'),
            style: const TextStyle(
                color: AppColors.mutedInk, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        LessonPhotoView(
          mediaLoader: widget.mediaLoader,
          relativePath: first.imageRelativePath,
          imageWidth: first.imageWidth,
          imageHeight: first.imageHeight,
          markers: [
            for (final target in widget.question.question.targets)
              LessonPhotoMarker(
                box: byId[target.itemId]!.boundingBox,
                number: target.marker,
                semanticLabel: tr('Đồ vật số {0}', [target.marker]),
              ),
          ],
        ),
        const SizedBox(height: 18),
        for (final target in widget.question.question.targets) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.ink, offset: Offset(3, 3))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                      child: Text(
                          tr('Đồ vật #{0} · {1} ký tự', [
                            target.marker,
                            _letters(byId[target.itemId]!)
                                .whereType<String>()
                                .length
                          ]),
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 15))),
                  SizedBox(
                      width: 44,
                      height: 44,
                      child: StickerButton(
                        key: Key('photo-fill-hint-${target.itemId}'),
                        semanticLabel: tr('Gợi ý đồ vật #{0} ({1}/3)',
                            [target.marker, _hintLevels[target.itemId]]),
                        padding: const EdgeInsets.all(6),
                        surfaceColor: _visibleHints.contains(target.itemId)
                            ? AppColors.yellow
                            : AppColors.softWhite,
                        radius: 14,
                        minHeight: 44,
                        expand: true,
                        onPressed: widget.enabled
                            ? () => _showHint(byId[target.itemId]!)
                            : null,
                        icon: Image.asset(
                            'assets/images/fluent_light_bulb_3d.png',
                            width: 30,
                            height: 30),
                      )),
                ]),
                if (_visibleHints.contains(target.itemId))
                  _hintPanel(byId[target.itemId]!),
                const SizedBox(height: 14),
                _wordInput(byId[target.itemId]!, target.marker),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        StickerButton(
          key: const Key('photo-multi-fill-submit'),
          label: tr('Nộp bài'),
          surfaceColor: AppColors.duoGreen,
          minHeight: 52,
          radius: 16,
          fontSize: 16,
          expand: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          onPressed: widget.enabled && _complete
              ? () => widget.onSubmit(_answers, {
                    for (final MapEntry(:key, value: level)
                        in _hintLevels.entries)
                      if (level >= _answerHint) key,
                  })
              : null,
        ),
      ],
    );
  }

  Widget _wordInput(LessonMasteryItem item, int marker) {
    final letters = _letters(item);
    final controller = _controllers[item.id]!;
    final node = _focusNodes[item.id]!;
    final value = controller.value;
    final accessible = _usesWebSemantics;
    final label = tr('Nhập từ cho đồ vật số {0}', [marker]);
    final limit = LengthLimitingTextInputFormatter(
      letters.whereType<String>().length,
      maxLengthEnforcement: MaxLengthEnforcement.truncateAfterCompositionEnds,
    );
    final field = TextField(
      key: Key('photo-multi-fill-input-${item.id}'),
      controller: controller,
      focusNode: node,
      enabled: widget.enabled,
      keyboardType: TextInputType.text,
      maxLines: accessible ? 1 : null,
      expands: !accessible,
      showCursor: accessible,
      autocorrect: false,
      enableSuggestions: false,
      // iOS would write l’ for l'.
      smartQuotesType: SmartQuotesType.disabled,
      textInputAction: TextInputAction.next,
      // The field is invisible: nobody can see what a selection would cover.
      enableInteractiveSelection: accessible,
      onTap: accessible
          ? null
          : () => controller.selection =
              TextSelection.collapsed(offset: controller.text.length),
      inputFormatters: [
        TextInputFormatter.withFunction((previous, next) {
          if (next.text.contains('\n')) {
            // A hardware Enter arrives as a new line in this kind of field.
            WidgetsBinding.instance
                .addPostFrameCallback((_) => _focusNext(item.id));
          }
          // Pinyin may be longer than the answer or contain spaces.
          if (_isComposing(next) || _usesWebSemantics) return next;
          return limit.formatEditUpdate(
              previous, _stripSpaces.formatEditUpdate(previous, next));
        }),
      ],
      style: TextStyle(color: accessible ? AppColors.ink : Colors.transparent),
      decoration: accessible
          ? InputDecoration(
              labelText: label, border: const OutlineInputBorder())
          // Nothing of the field may be drawn: the theme would give it a
          // border and a visible floating label of its own.
          : InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              labelText: label,
              labelStyle: const TextStyle(color: Colors.transparent),
              floatingLabelStyle: const TextStyle(color: Colors.transparent),
            ),
      onEditingComplete: () => _focusNext(item.id),
    );
    // Keep the browser's accessibility textbox directly editable. Overlay
    // cells can steal DOM focus when the reader moves the caret.
    if (accessible) return field;

    var compactIndex = 0;
    return Stack(
      children: [
        Positioned.fill(
          child: TextSelectionTheme(
            data: const TextSelectionThemeData(
                selectionColor: Colors.transparent),
            child: field,
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (var i = 0; i < letters.length; i++)
                  if (letters[i] == null)
                    const SizedBox(width: 18, height: 52)
                  else
                    _letterCell(item.id, i, compactIndex++, letters[i]!, node),
              ],
            ),
            if (_isPreview(item, value))
              Text(value.composing.textInside(value.text),
                  style: const TextStyle(
                      color: AppColors.ink, fontWeight: FontWeight.w700)),
          ],
        ),
      ],
    );
  }

  Widget _hintPanel(LessonMasteryItem item) {
    final level = _hintLevels[item.id]!;
    final future = _hintFuture(item);
    return FutureBuilder<LessonWordHints>(
      future: future,
      builder: (context, snapshot) {
        final forms = splitReading(snapshot.data?.phonetic, word: item.answer);
        return Container(
          key: Key('photo-fill-hint-panel-${item.id}'),
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10, bottom: 3),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: AppColors.yellow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.ink, offset: Offset(3, 3))
              ]),
          child: DefaultTextStyle.merge(
              style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Gợi ý {0}/3 · Tự ẩn sau 5 giây', [level]),
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 12)),
                  const SizedBox(height: 6),
                  if (snapshot.connectionState != ConnectionState.done)
                    Text(tr('Đang tải gợi ý…'))
                  else ...[
                    Text(tr('Nghĩa: {0}', [
                      snapshot.data?.meaningVi ??
                          tr('Chưa có nghĩa tiếng Việt.')
                    ])),
                    if (level >= 2)
                      Text(tr('Phiên âm: {0}',
                          [forms.reading ?? tr('Chưa có phiên âm.')])),
                  ],
                  if (level >= _answerHint)
                    Text(tr('Từ vựng: {0}', [item.answer]),
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                  // Not earlier: "die Stühle" is nearly the answer.
                  if (level >= _answerHint && forms.plural != null)
                    Text(pluralLabel(forms.plural!)),
                ],
              )),
        );
      },
    );
  }

  Widget _letterCell(String itemId, int index, int compactIndex,
      String character, FocusNode node) {
    final controller = _controllers[itemId]!;
    final beforeSelection = controller.text.substring(
        0, controller.selection.extentOffset.clamp(0, controller.text.length));
    final selectionIndex = beforeSelection.characters.length;
    final selected = node.hasFocus && selectionIndex == compactIndex;
    return GestureDetector(
      onTap: widget.enabled ? () => _focusLetter(itemId, compactIndex) : null,
      child: Container(
        key: Key('photo-multi-fill-$itemId-$index'),
        width: 44,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.softWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? AppColors.duoGreen : AppColors.ink,
              width: selected ? 3 : 2),
        ),
        child: Text(character,
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.ink)),
      ),
    );
  }
}
