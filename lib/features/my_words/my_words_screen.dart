import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/utils/word_reading.dart';
import '../../shared/widgets/app_back_button.dart';
import '../../shared/widgets/entry_pictures.dart';
import '../../shared/widgets/entry_tile.dart';
import '../../shared/widgets/graph_paper_background.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/ink_select.dart';
import '../../shared/widgets/sticker_button.dart';
import '../../shared/widgets/word_audio_button.dart';
import '../flashcards/flashcard.dart' show partOfSpeechLabel;
import '../groups/domain/photo_homework.dart' show photoTopicLabel;
import '../language_profile/domain/entities/language_profile.dart';
import '../language_profile/presentation/language_profile_provider.dart';
import '../solo_arena/domain/arena_models.dart';
import '../solo_arena/presentation/widgets/arena_games.dart';
import 'my_words.dart';
import 'word_memory.dart';
import 'word_game.dart';
import 'word_topics.dart';

const _heading = TextStyle(
  color: AppColors.ink,
  fontFamily: 'Nunito',
  fontWeight: FontWeight.w900,
);
final _muted = _heading.copyWith(
  color: AppColors.mutedInk,
  fontSize: 14,
  fontWeight: FontWeight.w700,
);

/// Every word of the album in one list, without the photos.
class MyWordsScreen extends ConsumerStatefulWidget {
  const MyWordsScreen({super.key});

  @override
  ConsumerState<MyWordsScreen> createState() => _MyWordsScreenState();
}

class _MyWordsScreenState extends ConsumerState<MyWordsScreen> {
  final _search = TextEditingController();

  /// Null for all languages.
  String? _language;

  /// Null for all topics.
  String? _topic;
  bool _alphabetical = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(myWordsProvider);
    final all = words.valueOrNull;
    return GraphPaperScaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
                  child: Row(
                    children: [
                      AppBackButton(
                          key: const Key('my-words-back'),
                          fallback: '/storage'),
                      Expanded(
                        child: Text(
                          tr('Từ của tôi'),
                          style: _heading.copyWith(fontSize: 22),
                        ),
                      ),
                      if (all != null && all.isNotEmpty)
                        Text(
                          tr('{0} từ', [all.length]),
                          key: const Key('my-words-count'),
                          style: _heading.copyWith(fontSize: 16),
                        ),
                    ],
                  ),
                ),
                Expanded(child: _body(words)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(AsyncValue<List<MyWord>> words) {
    final all = words.valueOrNull;
    if (all == null) {
      return words.hasError
          ? InkMessage(
              icon: Icons.menu_book_rounded,
              title: tr('Chưa mở được từ trong album của bạn.'),
              action: StickerButton(
                key: const Key('my-words-retry'),
                label: tr('Thử lại'),
                minHeight: 48,
                fontSize: 16,
                surfaceColor: AppColors.yellow,
                onPressed: () => ref.invalidate(myWordsProvider),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    }
    if (all.isEmpty) {
      return InkMessage(
        icon: Icons.photo_camera_back_rounded,
        title: tr('Bạn chưa có từ nào trong album.'),
        detail: tr('Chụp một bức ảnh, từ trong ảnh sẽ hiện ở đây.'),
        action: StickerButton(
          key: const Key('my-words-scan'),
          label: tr('Chụp ảnh'),
          minHeight: 48,
          fontSize: 16,
          surfaceColor: AppColors.duoGreen,
          onPressed: () => context.push('/scan'),
        ),
      );
    }
    final today = ref.watch(wordsByNeedProvider).valueOrNull?.today.length ?? 0;
    final languages = myWordLanguages(all);
    // The last photo in the chosen language may have gone.
    final language = languages.contains(_language) ? _language : null;
    final topics = myWordTopics(findMyWords(all, language: language));
    final topic = topics.containsKey(_topic) ? _topic : null;
    final shown = findMyWords(
      all,
      search: _search.text,
      language: language,
      topic: topic,
      alphabetical: _alphabetical,
    );
    return CustomScrollView(
      key: const Key('my-words-list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (today > 0) ...[
                  StickerButton(
                    key: const Key('my-words-today'),
                    label: tr('Ôn hôm nay · {0} từ', [today]),
                    icon: const Icon(Icons.event_repeat_rounded, size: 24),
                    minHeight: 54,
                    fontSize: 17,
                    expand: true,
                    surfaceColor: AppColors.yellow,
                    onPressed: () => context.push('/flashcards?today'),
                  ),
                  const SizedBox(height: 16),
                ],
                StickerButton(
                  key: const Key('my-words-play'),
                  label: tr('Chơi với từ của tôi'),
                  icon: const Icon(Icons.sports_esports_rounded, size: 24),
                  minHeight: 54,
                  fontSize: 17,
                  expand: true,
                  surfaceColor: AppColors.duoGreen,
                  onPressed: () => _choosePractice(all, language),
                ),
                const SizedBox(height: 16),
                _searchField(),
                const SizedBox(height: 12),
                InkSelectField<String>(
                  fieldKey: const Key('my-words-topic'),
                  label: tr('Chủ đề'),
                  value: topic ?? '',
                  options: [
                    InkOption(
                      value: '',
                      label: tr('Tất cả'),
                      icon: Icons.apps_rounded,
                    ),
                    for (final MapEntry(:key, value: count) in topics.entries)
                      InkOption(
                        value: key,
                        label: key == otherWordTopic
                            ? tr('Từ khác')
                            : photoTopicLabel(key),
                        detail: tr('{0} từ', [count]),
                        icon: wordTopicIcon(key),
                        key: Key('my-words-topic-$key'),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _topic = value.isEmpty ? null : value),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (languages.length > 1) ...[
                      Expanded(
                        child: InkSelectField<String>(
                          fieldKey: const Key('my-words-language'),
                          label: tr('Ngôn ngữ'),
                          value: language ?? '',
                          options: [
                            InkOption(
                              value: '',
                              label: tr('Tất cả'),
                              icon: Icons.public_rounded,
                            ),
                            ...languageOptions(languages),
                          ],
                          onChanged: (value) => setState(
                              () => _language = value.isEmpty ? null : value),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: InkSelectField<bool>(
                        fieldKey: const Key('my-words-sort'),
                        label: tr('Sắp xếp'),
                        value: _alphabetical,
                        options: [
                          InkOption(value: false, label: tr('Mới nhất')),
                          const InkOption(value: true, label: 'A → Z'),
                        ],
                        onChanged: (value) =>
                            setState(() => _alphabetical = value),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (shown.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                tr('Không tìm thấy từ nào.'),
                key: const Key('my-words-nothing'),
                textAlign: TextAlign.center,
                style: _muted.copyWith(fontSize: 16),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, index) => _WordRow(
                key: ValueKey('${shown[index].language} ${shown[index].word}'),
                word: shown[index],
              ),
            ),
          ),
      ],
    );
  }

  Widget _searchField() => TextField(
        key: const Key('my-words-search'),
        controller: _search,
        textInputAction: TextInputAction.search,
        style: _heading.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          hintText: tr('Tìm từ hoặc nghĩa'),
          hintStyle: _muted.copyWith(fontSize: 16),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.ink),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: tr('Xóa tìm kiếm'),
                  icon: const Icon(Icons.close_rounded, color: AppColors.ink),
                  onPressed: () => setState(_search.clear),
                ),
          filled: true,
          fillColor: AppColors.softWhite,
          enabledBorder: _border(2),
          focusedBorder: _border(3),
        ),
        onChanged: (_) => setState(() {}),
      );

  static OutlineInputBorder _border(double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.ink, width: width),
      );

  Future<void> _choosePractice(List<MyWord> all, String? chosen) async {
    final language = chosen ??
        practiceLanguage(
          all,
          learning:
              ref.read(languageProfileProvider).profile?.learningLanguageCode,
        )!;
    final route = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _PracticePicker(
        language: language,
        words: findMyWords(all, language: language),
      ),
    );
    if (route != null && mounted) context.push(route);
  }
}

class _WordRow extends StatelessWidget {
  const _WordRow({super.key, required this.word});
  final MyWord word;

  @override
  Widget build(BuildContext context) => InkCard(
        radius: 14,
        borderWidth: 2,
        elevation: 0,
        padding: EdgeInsets.zero,
        clip: true,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                hint: tr('Mở ảnh có từ này'),
                child: InkWell(
                  onTap: () =>
                      context.push('/storage/${word.photoNoteIds.first}'),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: word.word,
                            children: [
                              if (word.partOfSpeech case final code?)
                                TextSpan(
                                  text: '  ${partOfSpeechLabel(code)}',
                                  style: _muted.copyWith(fontSize: 13),
                                ),
                            ],
                          ),
                          style: _heading.copyWith(fontSize: 18),
                        ),
                        for (final line
                            in readingLines(word.phonetic, word: word.word))
                          Text(line, style: _muted),
                        if (word.meaning case final meaning?)
                          Text(
                            meaning,
                            style: _heading.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            WordAudioButton(word: word.word, languageCode: word.language),
            const SizedBox(width: 10),
          ],
        ),
      );
}

/// Flashcards and the games that these words are enough for. Closes with the
/// address to open.
class _PracticePicker extends StatelessWidget {
  const _PracticePicker({required this.language, required this.words});
  final String language;
  final List<MyWord> words;

  @override
  Widget build(BuildContext context) {
    final open = {
      for (final game in ArenaGame.playable) game: canPlayWordGame(game, words),
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: LayoutBuilder(
          builder: (context, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Luyện từ {0}', [languageInSentence(language)]),
                textAlign: TextAlign.center,
                style: _heading.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 14),
              EntryGrid(
                columns: 1,
                tiles: [
                  EntryTile(
                    key: const Key('my-words-flashcards'),
                    picture: EntryPicture.wordCard,
                    title: tr('Flashcard'),
                    onTap: () =>
                        Navigator.pop(context, '/flashcards?mine=$language'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              EntryGrid(
                columns: EntryGrid.columnsFor(context, box.maxWidth),
                tiles: [
                  for (final MapEntry(key: game, value: ready) in open.entries)
                    Opacity(
                      opacity: ready ? 1 : .4,
                      child: EntryTile(
                        key: Key('my-words-game-${game.name}'),
                        picture: arenaGamePicture(game),
                        ground: arenaGround,
                        title: tr(game.label),
                        onTap: ready
                            ? () => Navigator.pop(context,
                                '/word-game/${game.name}?lang=$language')
                            : null,
                      ),
                    ),
                ],
              ),
              if (open.containsValue(false)) ...[
                const SizedBox(height: 12),
                Text(
                  tr('Trò bị mờ chưa đủ từ phù hợp. Chụp thêm ảnh để mở.'),
                  key: const Key('my-words-more-needed'),
                  textAlign: TextAlign.center,
                  style: _muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
