part of 'storage_album_screen.dart';

class LibraryPhotoNoteDetailScreen extends ConsumerWidget {
  const LibraryPhotoNoteDetailScreen({required this.photoNoteId, super.key});

  final String photoNoteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(
      libraryPhotoNoteSnapshotProvider(photoNoteId),
    );
    return GraphPaperScaffold(
      appBar: AppBar(
        title: Text(
          tr('Bài đã lưu'),
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.ink),
      ),
      body: SafeArea(
        child: snapshot.when(
          loading: () => const Center(
            child: CircularProgressIndicator(
              key: Key('library-detail-loading-indicator'),
            ),
          ),
          error: (error, stackTrace) => _StateMessage(
            key: const Key('library-detail-error-state'),
            icon: Icons.menu_book_rounded,
            title: tr('Không thể mở bài đã lưu'),
            message: tr('Dữ liệu trên máy chưa đọc được. Hãy thử lại.'),
            actionLabel: tr('Thử lại'),
            onAction: () =>
                ref.invalidate(libraryPhotoNoteSnapshotProvider(photoNoteId)),
          ),
          data: (value) => value == null
              ? _StateMessage(
                  key: const Key('library-detail-missing-state'),
                  icon: Icons.search_off_rounded,
                  title: tr('Không tìm thấy bài này'),
                  message:
                      tr('Bài có thể đã bị xóa khỏi thư viện trên thiết bị.'),
                )
              : _PhotoNoteDetail(snapshot: value),
        ),
      ),
    );
  }
}

enum _LibraryLabelField { word, phonetic, meaning }

class _SelectedPhotoVocabularyCard extends ConsumerStatefulWidget {
  const _SelectedPhotoVocabularyCard({
    required this.note,
    required this.position,
    required this.total,
    required this.expanded,
    required this.onToggle,
    super.key,
  });

  final PhotoNote note;
  final int position;
  final int total;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  ConsumerState<_SelectedPhotoVocabularyCard> createState() =>
      _SelectedPhotoVocabularyCardState();
}

class _SelectedPhotoVocabularyCardState
    extends ConsumerState<_SelectedPhotoVocabularyCard> {
  bool _showLabels = false;
  bool _showWord = false;
  bool _showPhonetic = false;
  bool _showMeaning = false;
  bool _hasExplicitLabelSelection = false;

  @override
  Widget build(BuildContext context) {
    final note = widget.note;
    final snapshotProvider = libraryPhotoNoteSnapshotProvider(note.id);
    final snapshot = ref.watch(snapshotProvider);
    final media = snapshot.valueOrNull?.mediaAsset;
    final imageRatio =
        media == null ? 1.25 : (media.width / media.height).clamp(0.65, 1.8);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ink,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: widget.expanded
                  ? tr('Đóng từ vựng của ảnh {0} trên {1}',
                      [widget.position, widget.total])
                  : tr('Mở từ vựng của ảnh {0} trên {1}',
                      [widget.position, widget.total]),
              child: InkWell(
                key: Key('library-selected-vocabulary-toggle-${note.id}'),
                onTap: widget.onToggle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      child: AspectRatio(
                        aspectRatio: imageRatio,
                        child: snapshot.when(
                          loading: () =>
                              const _ImagePlaceholder(isLoading: true),
                          error: (_, __) => Center(
                            child: Text(
                              note.emoji ?? '📷',
                              style: const TextStyle(fontSize: 42),
                            ),
                          ),
                          data: (value) {
                            if (value == null) {
                              return Center(
                                child: Text(
                                  note.emoji ?? '📷',
                                  style: const TextStyle(fontSize: 42),
                                ),
                              );
                            }
                            return _LocalLibraryImage(
                              mediaAsset: value.mediaAsset,
                              semanticLabel: tr('Ảnh đã chọn {0} của {1}',
                                  [widget.position, note.title]),
                              showRetry: true,
                              allowCloudRestore: true,
                              overlayWords: _libraryOverlayWords(value),
                              showLabels: _showLabels,
                              showWord: _showWord,
                              showPhonetic: _showPhonetic,
                              showMeaning: _showMeaning,
                            );
                          },
                        ),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.ink, width: 2),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.ink,
                            offset: Offset(0, 2),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              tr('Ảnh {0}/{1}',
                                  [widget.position, widget.total]),
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Icon(
                            widget.expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: AppColors.ink,
                            size: 24,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.expanded) _buildVocabulary(context, ref, snapshot),
          ],
        ),
      ),
    );
  }

  Widget _buildVocabulary(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<PhotoNoteSnapshot?> snapshot,
  ) {
    return snapshot.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(tr('Không thể đọc danh sách từ vựng.')),
            Align(
              alignment: Alignment.centerLeft,
              child: StickerButton(
                onPressed: () => ref.invalidate(
                  libraryPhotoNoteSnapshotProvider(widget.note.id),
                ),
                text: tr('Thử lại'),
              ),
            ),
          ],
        ),
      ),
      data: (value) {
        if (value == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Text(tr('Không tìm thấy dữ liệu từ vựng.')),
          );
        }
        return Padding(
          key: Key('library-selected-vocabulary-words-${widget.note.id}'),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 1),
              const SizedBox(height: 12),
              _buildLabelControls(),
              const SizedBox(height: 18),
              Text(
                tr('Từ vựng nhận diện'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 10),
              if (value.detections.isEmpty)
                Text(tr('Ảnh này không có từ vựng được nhận diện.'))
              else
                ...value.detections.map(
                  (detection) => _DetectionCard(
                    photoNoteId: widget.note.id,
                    language: _photoLanguage(ref, value),
                    detection: detection,
                    annotations: value.annotationsByDetectionId[detection.id] ??
                        const [],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLabelControls() {
    return Container(
      key: Key('library-label-controls-${widget.note.id}'),
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ink, width: 2.4),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ink,
            offset: Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: _buildLabelControlButton(
              buttonKey: Key('library-toggle-labels-${widget.note.id}'),
              label: _showLabels ? tr('ẨN LABEL') : tr('HIỆN LABEL'),
              activeColor: const Color(0xFFFDE047),
              isActive: !_showLabels,
              onTap: _showLabels ? _hideAllLabels : _setAllLabelsVisible,
            ),
          ),
          const _LibraryLabelControlDivider(),
          Expanded(
            child: _buildLabelControlButton(
              buttonKey: Key('library-toggle-word-${widget.note.id}'),
              label: tr('TỪ VỰNG'),
              activeColor: const Color(0xFFBBF7D0),
              isActive: _hasExplicitLabelSelection && _showLabels && _showWord,
              onTap: () => _toggleLabelField(_LibraryLabelField.word),
            ),
          ),
          const _LibraryLabelControlDivider(),
          Expanded(
            child: _buildLabelControlButton(
              buttonKey: Key('library-toggle-phonetic-${widget.note.id}'),
              label: tr('PHIÊN ÂM'),
              activeColor: const Color(0xFFBAE6FD),
              isActive:
                  _hasExplicitLabelSelection && _showLabels && _showPhonetic,
              onTap: () => _toggleLabelField(_LibraryLabelField.phonetic),
            ),
          ),
          const _LibraryLabelControlDivider(),
          Expanded(
            child: _buildLabelControlButton(
              buttonKey: Key('library-toggle-meaning-${widget.note.id}'),
              label: tr('DỊCH'),
              activeColor: const Color(0xFFFBCFE8),
              isActive:
                  _hasExplicitLabelSelection && _showLabels && _showMeaning,
              onTap: () => _toggleLabelField(_LibraryLabelField.meaning),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabelControlButton({
    required Key buttonKey,
    required String label,
    required Color activeColor,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: isActive,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: isActive ? activeColor : const Color(0xFFE2E8F0),
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: isActive ? AppColors.ink : AppColors.mutedInk,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _setAllLabelsVisible() {
    setState(() {
      _showLabels = true;
      _showWord = true;
      _showPhonetic = true;
      _showMeaning = true;
      _hasExplicitLabelSelection = false;
    });
  }

  void _hideAllLabels() {
    setState(() {
      _showLabels = false;
      _showWord = false;
      _showPhonetic = false;
      _showMeaning = false;
      _hasExplicitLabelSelection = false;
    });
  }

  void _toggleLabelField(_LibraryLabelField field) {
    setState(() {
      if (!_hasExplicitLabelSelection || !_showLabels) {
        _showWord = field == _LibraryLabelField.word;
        _showPhonetic = field == _LibraryLabelField.phonetic;
        _showMeaning = field == _LibraryLabelField.meaning;
        _showLabels = true;
        _hasExplicitLabelSelection = true;
        return;
      }

      switch (field) {
        case _LibraryLabelField.word:
          _showWord = !_showWord;
        case _LibraryLabelField.phonetic:
          _showPhonetic = !_showPhonetic;
        case _LibraryLabelField.meaning:
          _showMeaning = !_showMeaning;
      }

      final hasVisibleField = _showWord || _showPhonetic || _showMeaning;
      _showLabels = hasVisibleField;
      _hasExplicitLabelSelection = hasVisibleField;
    });
  }
}

class _LibraryLabelControlDivider extends StatelessWidget {
  const _LibraryLabelControlDivider();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 2, child: ColoredBox(color: AppColors.ink));
}

List<scan_model.VocabDetection> _libraryOverlayWords(
  PhotoNoteSnapshot snapshot,
) {
  return snapshot.detections.indexed
      .map((entry) {
        final (index, detection) = entry;
        final annotation = snapshot.annotationsByDetectionId[detection.id]
            ?.where((item) => item.deletedAt == null)
            .lastOrNull;
        final area = snapshot.objectArea(detection);
        if (area == null) return null;
        final core = objectCore(area.box.rect);

        return scan_model.VocabDetection(
          number: index + 1,
          word: annotation?.correctedWord ?? detection.wordRaw,
          phonetic: annotation?.correctedPhonetic ?? detection.phonetic ?? '',
          meaning: annotation?.correctedMeaningVi ?? detection.meaningVi ?? '',
          partOfSpeech: detection.partOfSpeech ?? '',
          x: core.left,
          y: core.top,
          w: core.width,
          h: core.height,
          fullBox: area.box.rect,
          point: area.point,
        );
      })
      .nonNulls
      .toList(growable: false);
}

class _PhotoNoteCard extends ConsumerWidget {
  const _PhotoNoteCard({
    required this.note,
    required this.onTap,
    this.onMoveToTrash,
    this.onRemoveFromAlbum,
    this.selectionMode = false,
    this.selected = false,
  });

  final PhotoNote note;
  final VoidCallback onTap;
  final VoidCallback? onMoveToTrash;
  final VoidCallback? onRemoveFromAlbum;
  final bool selectionMode;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(libraryPhotoNoteSnapshotProvider(note.id));
    final snapshotData = snapshot.valueOrNull;
    final vocabCount = snapshotData?.vocabCount ?? 1;

    final cardSurface = Container(
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(selected ? 13 : 16),
        border: Border.all(
          color: AppColors.ink,
          width: selected ? 1.6 : 2.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(selected ? 13 : 16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(selected ? 13 : 16),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top: Square photo preview (1:1 aspect ratio, auto fit)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: Container(
                      width: double.infinity,
                      color: const Color(0xFFF6F3EE),
                      child: snapshot.when(
                        loading: () => const _ImagePlaceholder(isLoading: true),
                        error: (_, __) => Center(
                          child: Text(
                            note.emoji ?? '📝',
                            style: const TextStyle(fontSize: 32),
                          ),
                        ),
                        data: (value) {
                          if (value == null) {
                            return Center(
                              child: Text(
                                note.emoji ?? '📝',
                                style: const TextStyle(fontSize: 32),
                              ),
                            );
                          }
                          return _LocalLibraryImage(
                            mediaAsset: value.mediaAsset,
                            semanticLabel: tr('Ảnh của {0}', [note.title]),
                            cacheWidth: 640,
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 48,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Word count with tag icon
                      Flexible(
                        child: InkTag(
                          icon: Icons.sell_rounded,
                          label: tr('{0} từ', [vocabCount]),
                        ),
                      ),
                      if (selectionMode)
                        SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color:
                                  selected ? AppColors.redText : AppColors.ink,
                              size: 24,
                            ),
                          ),
                        )
                      else
                        Semantics(
                          key: Key('library-note-menu-${note.id}'),
                          button: true,
                          label: onRemoveFromAlbum != null
                              ? tr('Gỡ khỏi Album')
                              : tr('Xóa bài'),
                          excludeSemantics: true,
                          onTap: () {
                            if (onRemoveFromAlbum != null) {
                              onRemoveFromAlbum?.call();
                            } else if (onMoveToTrash != null) {
                              onMoveToTrash?.call();
                            }
                          },
                          child: SizedBox.square(
                            dimension: 48,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                if (onRemoveFromAlbum != null) {
                                  onRemoveFromAlbum?.call();
                                } else if (onMoveToTrash != null) {
                                  onMoveToTrash?.call();
                                }
                              },
                              child: Center(
                                child: IgnorePointer(
                                  child: SizedBox.square(
                                    dimension: 32,
                                    child: StickerButton(
                                      semanticLabel: onRemoveFromAlbum != null
                                          ? tr('Gỡ khỏi Album')
                                          : tr('Xóa bài'),
                                      onPressed: () {},
                                      surfaceColor: const Color(0xFFFFECEB),
                                      edgeColor: const Color(0xFFE5B5B5),
                                      padding: EdgeInsets.zero,
                                      radius: 8,
                                      expand: true,
                                      flat: true,
                                      icon: Icon(
                                        onRemoveFromAlbum != null
                                            ? Icons.folder_off_outlined
                                            : Icons.delete_outline_rounded,
                                        color: AppColors.ink,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final card = Container(
      key: Key('library-photo-note-${note.id}'),
      decoration: selected
          ? BoxDecoration(
              color: AppColors.yellow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.ink, width: 2.4),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(0, 3.5),
                  blurRadius: 0,
                ),
              ],
            )
          : const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(16)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(0, 3.5),
                  blurRadius: 0,
                ),
              ],
            ),
      padding: selected ? const EdgeInsets.all(3.5) : EdgeInsets.zero,
      child: cardSurface,
    );

    return Semantics(
      button: true,
      label: tr('Mở bài đã lưu {0}', [note.title]),
      child: card,
    );
  }
}

SliverGridDelegateWithFixedCrossAxisCount _photoNoteGridDelegate(
  double maxWidth, {
  required bool largeText,
}) {
  const horizontalPadding = 32.0;
  const crossAxisSpacing = 12.0;
  const mainAxisSpacing = 14.0;
  const footerHeight = 48.0;
  const imageFooterGap = 4.0;

  final crossAxisCount =
      largeText ? (maxWidth >= 720 ? 2 : 1) : _libraryColumnCount(maxWidth);
  final cardWidth = (maxWidth -
          horizontalPadding -
          ((crossAxisCount - 1) * crossAxisSpacing)) /
      crossAxisCount;

  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: crossAxisCount,
    crossAxisSpacing: crossAxisSpacing,
    mainAxisSpacing: mainAxisSpacing,
    mainAxisExtent: cardWidth + footerHeight + imageFooterGap,
  );
}

bool _usesLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) >= 1.5;

const _albumGridSpacing = 14.0;
const _albumCoverRatio = .82;

int _albumGridColumnCount(double maxWidth) => _libraryColumnCount(maxWidth);

/// Large cards from a tablet to a full HD window.
int _libraryColumnCount(double maxWidth) =>
    maxWidth < 720 ? 2 : (maxWidth / 270).floor().clamp(3, 4);

SliverGridDelegateWithFixedCrossAxisCount _trashGridDelegate(
  double maxWidth,
  TextScaler textScaler,
) {
  const horizontalPadding = 32.0;
  const crossAxisSpacing = 12.0;
  const mainAxisSpacing = 14.0;
  final crossAxisCount = _libraryColumnCount(maxWidth);
  final cardWidth = (maxWidth -
          horizontalPadding -
          ((crossAxisCount - 1) * crossAxisSpacing)) /
      crossAxisCount;
  // Date line, two stacked 48 px buttons, their gaps and the card outline.
  final detailsAndActionsHeight = textScaler.scale(17) + 122;

  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: crossAxisCount,
    crossAxisSpacing: crossAxisSpacing,
    mainAxisSpacing: mainAxisSpacing,
    mainAxisExtent: cardWidth + detailsAndActionsHeight,
  );
}

class _PhotoNoteDetail extends ConsumerWidget {
  const _PhotoNoteDetail({required this.snapshot});

  final PhotoNoteSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = snapshot.photoNote;
    final media = snapshot.mediaAsset;
    final imageRatio = (media.width / media.height).clamp(0.65, 1.8);
    return ListView(
      key: const Key('library-photo-note-detail'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // On a wide page a tall photo still fits in one screen.
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.max(420, MediaQuery.sizeOf(context).height * .7),
            ),
            child: AspectRatio(
              aspectRatio: imageRatio,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.ink, width: 2.5),
                ),
                child: _LocalLibraryImage(
                  mediaAsset: media,
                  semanticLabel: tr('Ảnh đã lưu của {0}', [note.title]),
                  showRetry: true,
                  allowCloudRestore: true,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                '${note.emoji ?? '📝'}  ${note.title}',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
              ),
            ),
            const SizedBox(width: 12),
            _SyncStatusChip(status: note.syncStatus),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr('{0} từ vựng • {1}',
              [snapshot.vocabCount, _formatDateTime(note.createdAt)]),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedInk,
              ),
        ),
        const SizedBox(height: 12),
        _OfflineNotice(mediaAsset: media),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('library-review-photo-note'),
          onPressed: () => _chooseReviewMode(context, snapshot),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          icon: const Icon(Icons.school_outlined),
          label: Text(tr('Ôn lại từ ảnh này')),
        ),
        const SizedBox(height: 22),
        Text(
          tr('Từ vựng nhận diện'),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        if (snapshot.detections.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('Bài quét này không có từ vựng được nhận diện.')),
            ),
          )
        else
          ...snapshot.detections.map(
            (detection) => _DetectionCard(
              photoNoteId: note.id,
              language: _photoLanguage(ref, snapshot),
              detection: detection,
              annotations:
                  snapshot.annotationsByDetectionId[detection.id] ?? const [],
            ),
          ),
        if (snapshot.primaryScanRun != null) ...[
          const SizedBox(height: 14),
          Text(
            tr('Nguồn nhận diện: {0}', [snapshot.primaryScanRun!.modelName]),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.mutedInk,
                ),
          ),
        ],
      ],
    );
  }
}

enum _ReviewMode { fill, flashcards }

Future<void> _chooseReviewMode(
  BuildContext context,
  PhotoNoteSnapshot snapshot,
) async {
  final mode = await showModalBottomSheet<_ReviewMode>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Chọn cách ôn lại'),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 14),
            _ReviewModeTile(
              key: const Key('library-review-fill'),
              icon: Icons.keyboard_alt_outlined,
              iconColor: AppColors.mint,
              title: tr('Điền chữ'),
              subtitle: tr('Điền từng từ cho vùng được tô sáng.'),
              onTap: () => context.pop(_ReviewMode.fill),
            ),
            const SizedBox(height: 14),
            _ReviewModeTile(
              key: const Key('library-review-flashcards'),
              icon: Icons.style_outlined,
              iconColor: AppColors.yellow,
              title: tr('Flashcard'),
              subtitle: tr('Lật thẻ, nghe phát âm và xem câu ví dụ.'),
              onTap: () => context.pop(_ReviewMode.flashcards),
            ),
          ],
        ),
      ),
    ),
  );
  if (mode == null || !context.mounted) return;
  switch (mode) {
    case _ReviewMode.fill:
      await context.push(
        '/lesson',
        extra: ReviewLessonStartRequest(
          userId: snapshot.photoNote.userId,
          photoNoteIds: [snapshot.photoNote.id],
          now: DateTime.now().toUtc(),
        ),
      );
    case _ReviewMode.flashcards:
      await context.push(
        Uri(
          path: '/flashcards',
          queryParameters: {'photo': snapshot.photoNote.id},
        ).toString(),
      );
  }
}

class _ReviewModeTile extends StatelessWidget {
  const _ReviewModeTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.all(color: AppColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.ink, width: 2),
                  ),
                  child: Icon(icon, color: AppColors.ink),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The language of all words of a photo together: one word alone says little.
String _photoLanguage(WidgetRef ref, PhotoNoteSnapshot snapshot) =>
    photoWordLanguage(
      snapshot,
      learning: ref.watch(languageProfileProvider
          .select((state) => state.profile?.learningLanguageCode)),
    );

class _DetectionCard extends StatelessWidget {
  const _DetectionCard({
    required this.photoNoteId,
    required this.language,
    required this.detection,
    required this.annotations,
  });

  final String photoNoteId;
  final String language;
  final VocabDetection detection;
  final List<VocabAnnotation> annotations;

  @override
  Widget build(BuildContext context) {
    final annotation =
        annotations.where((item) => item.deletedAt == null).lastOrNull;
    final word = annotation?.correctedWord ?? detection.wordRaw;
    final phonetic = annotation?.correctedPhonetic ?? detection.phonetic;
    final meaning = annotation?.correctedMeaningVi ?? detection.meaningVi;
    return Container(
      key: Key('library-detection-${detection.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink, width: 2),
        boxShadow: const [
          BoxShadow(
            color: AppColors.ink,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    word,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.blueText,
                        ),
                  ),
                ),
                if (detection.partOfSpeech != null)
                  Text(
                    detection.partOfSpeech!,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.mutedInk,
                        ),
                  ),
                const SizedBox(width: 8),
                WordAudioButton(
                  key: Key('library-listen-${detection.id}'),
                  word: word,
                  languageCode: language,
                ),
              ],
            ),
            for (final line in readingLines(phonetic, word: word)) ...[
              const SizedBox(height: 2),
              Text(line),
            ],
            if (meaning != null) ...[
              const SizedBox(height: 8),
              Text(
                meaning,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
            if (detection.exampleEn != null) ...[
              const SizedBox(height: 8),
              Text('“${detection.exampleEn}”'),
            ],
            if (detection.exampleVi != null)
              Text(
                detection.exampleVi!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 10),
            StickerButton(
              key: Key('library-word-card-${detection.id}'),
              label: tr('Làm thẻ khoe bạn bè'),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              surfaceColor: AppColors.yellow,
              minHeight: 44,
              fontSize: 13,
              onPressed: () => context.push(
                Uri(path: '/word-card', queryParameters: {
                  'photo': photoNoteId,
                  'word': word,
                }).toString(),
              ),
            ),
            const SizedBox(height: 8),
            StickerButton(
              key: Key('library-object-box-${detection.id}'),
              label: tr('Sửa vị trí vật'),
              icon: const Icon(Icons.crop_free_rounded, size: 18),
              minHeight: 44,
              fontSize: 13,
              onPressed: () => context.push(
                Uri(path: '/object-box', queryParameters: {
                  'photo': photoNoteId,
                  'detection': detection.id,
                }).toString(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocalLibraryImage extends ConsumerStatefulWidget {
  const _LocalLibraryImage({
    required this.mediaAsset,
    required this.semanticLabel,
    this.showRetry = false,
    this.allowCloudRestore = false,
    this.cacheWidth,
    this.overlayWords = const [],
    this.showLabels = false,
    this.showWord = false,
    this.showPhonetic = false,
    this.showMeaning = false,
  });

  final MediaAsset mediaAsset;
  final String semanticLabel;
  final bool showRetry;
  final bool allowCloudRestore;

  /// Decode width for small previews; full size when null.
  final int? cacheWidth;
  final List<scan_model.VocabDetection> overlayWords;
  final bool showLabels;
  final bool showWord;
  final bool showPhonetic;
  final bool showMeaning;

  @override
  ConsumerState<_LocalLibraryImage> createState() => _LocalLibraryImageState();
}

class _LocalLibraryImageState extends ConsumerState<_LocalLibraryImage> {
  bool _restoring = false;

  @override
  Widget build(BuildContext context) {
    final relativePath = widget.mediaAsset.displayRelativePath;
    final bytes = ref.watch(libraryMediaBytesProvider(relativePath));
    return bytes.when(
      loading: () => const _ImagePlaceholder(isLoading: true),
      error: (error, stackTrace) {
        final restoreService =
            ref.watch(libraryCloudMediaRestoreServiceProvider);
        final canRestore = widget.allowCloudRestore &&
            widget.mediaAsset.remoteDisplayPath != null &&
            restoreService != null;
        return _ImagePlaceholder(
          isLoading: _restoring,
          message: widget.showRetry
              ? canRestore
                  ? tr('Ảnh đang ở trên máy chủ')
                  : tr('Không tìm thấy ảnh local')
              : null,
          actionLabel: canRestore ? tr('Tải ảnh') : tr('Thử lại'),
          onAction: widget.showRetry && !_restoring
              ? canRestore
                  ? () => _restoreFromCloud(restoreService)
                  : () =>
                      ref.invalidate(libraryMediaBytesProvider(relativePath))
              : null,
        );
      },
      data: (value) => widget.overlayWords.isEmpty || !widget.showLabels
          ? Image.memory(
              value,
              key: Key('library-media-$relativePath'),
              fit: BoxFit.cover,
              cacheWidth: widget.cacheWidth,
              semanticLabel: widget.semanticLabel,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => _ImagePlaceholder(
                message:
                    widget.showRetry ? tr('Ảnh local không đọc được') : null,
              ),
            )
          : Semantics(
              image: true,
              label: widget.semanticLabel,
              child: VocabCanvasOverlay(
                key: Key('library-media-overlay-$relativePath'),
                imageProvider: MemoryImage(value),
                words: widget.overlayWords,
                showLabels: widget.showLabels,
                showWord: widget.showWord,
                showPhonetic: widget.showPhonetic,
                showMeaning: widget.showMeaning,
              ),
            ),
    );
  }

  Future<void> _restoreFromCloud(
    LibraryCloudMediaRestoreService restoreService,
  ) async {
    setState(() => _restoring = true);
    try {
      await restoreService.restoreDisplay(widget.mediaAsset);
      ref.invalidate(
        libraryMediaBytesProvider(widget.mediaAsset.displayRelativePath),
      );
      ref.invalidate(libraryStorageSummaryProvider);
      ref.invalidate(libraryMediaRecoverySnapshotProvider);
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(content: Text(tr('Đã tải ảnh về thiết bị.'))),
        );
      }
    } catch (_) {
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(
            content: Text(tr('Chưa tải được ảnh. Hãy kiểm tra mạng.')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({
    this.isLoading = false,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final bool isLoading;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFEFE6D8),
      child: Center(
        child: isLoading
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.mutedInk,
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 6),
                    Text(message!, textAlign: TextAlign.center),
                  ],
                  if (onAction != null && actionLabel != null)
                    StickerButton(
                      onPressed: onAction,
                      text: actionLabel!,
                      fontSize: 12,
                    ),
                ],
              ),
      ),
    );
  }
}

/// Where the photos are: only here, on their way, or on every device.
class _LibraryStatusBadge extends ConsumerWidget {
  const _LibraryStatusBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (label, hint, icon) =
        switch (ref.watch(photoSyncPendingProvider).valueOrNull) {
      null => (
          'Offline',
          tr('Dữ liệu có thể xem khi không có mạng'),
          Icons.offline_pin_rounded,
        ),
      0 => (
          tr('Đã đồng bộ'),
          tr('Ảnh hiện trên mọi thiết bị bạn đăng nhập'),
          Icons.cloud_done_rounded,
        ),
      _ => (
          tr('Đang đồng bộ'),
          tr('Ảnh mới sẽ gửi lên khi có mạng'),
          Icons.cloud_upload_rounded,
        ),
    };
    return Semantics(
      key: const Key('library-status-badge'),
      label: hint,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F8D0),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: AppColors.ink,
              offset: Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.ink),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineNotice extends ConsumerWidget {
  const _OfflineNotice({required this.mediaAsset});

  final MediaAsset mediaAsset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(
      libraryMediaBytesProvider(mediaAsset.displayRelativePath),
    );
    final (icon, color, message) = bytes.when(
      loading: () => (
        Icons.hourglass_top_rounded,
        AppColors.mutedInk,
        tr('Từ vựng đã lưu trên máy. Đang kiểm tra ảnh local.'),
      ),
      data: (_) => (
        Icons.phone_android_rounded,
        const Color(0xFF3F8F00),
        tr('Ảnh và từ vựng này được đọc từ bộ nhớ trên máy, không cần mạng.'),
      ),
      error: (_, __) => mediaAsset.remoteDisplayPath == null
          ? (
              Icons.broken_image_outlined,
              AppColors.redText,
              tr('Từ vựng đã lưu trên máy và vẫn xem offline. Ảnh local đang bị thiếu.'),
            )
          : (
              Icons.cloud_outlined,
              AppColors.blueText,
              tr('Từ vựng đã lưu trên máy. Ảnh sẽ hiện khi có mạng.'),
            ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message),
          ),
        ],
      ),
    );
  }
}

class _SyncStatusChip extends StatelessWidget {
  const _SyncStatusChip({required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (status) {
      SyncStatus.synced => (
          tr('Đã đồng bộ'),
          Icons.cloud_done_rounded,
          AppColors.blueText,
        ),
      SyncStatus.pending || SyncStatus.syncing => (
          tr('Đang đồng bộ'),
          Icons.cloud_upload_rounded,
          AppColors.orangeText,
        ),
      SyncStatus.failedRetryable => (
          tr('Sẽ thử lại'),
          Icons.cloud_sync_rounded,
          AppColors.orangeText,
        ),
      SyncStatus.blockedAuth || SyncStatus.blockedContract => (
          tr('Chưa đồng bộ'),
          Icons.cloud_off_rounded,
          AppColors.redText,
        ),
      SyncStatus.quarantined => (
          tr('Cần kiểm tra'),
          Icons.warning_amber_rounded,
          AppColors.redText,
        ),
      SyncStatus.localOnly => (
          tr('Chỉ trên máy'),
          Icons.phone_android_rounded,
          AppColors.mutedInk,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 1.5),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 2,
        children: [
          Icon(icon, size: 14, color: color),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionKey,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: InkStateCard(
            icon: icon,
            title: title,
            message: message,
            actionLabel: actionLabel,
            actionKey: actionKey,
            onAction: onAction,
          ),
        ),
      );
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  return '${_twoDigits(local.day)}/${_twoDigits(local.month)}/${local.year}';
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  return tr('{0} lúc {1}:{2}',
      [_formatDate(value), _twoDigits(local.hour), _twoDigits(local.minute)]);
}

void _invalidateLibraryProviders(WidgetRef ref, String photoNoteId) {
  ref.invalidate(libraryPhotoNotesProvider);
  ref.invalidate(libraryTrashPhotoNotesProvider);
  ref.invalidate(libraryStorageSummaryProvider);
  ref.invalidate(libraryPhotoNoteSnapshotProvider(photoNoteId));
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
