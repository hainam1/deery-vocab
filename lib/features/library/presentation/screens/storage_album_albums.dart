part of 'storage_album_screen.dart';

class _AlbumsView extends ConsumerWidget {
  const _AlbumsView({
    required this.onCreate,
    required this.onOpen,
    required this.selectedAlbumIds,
    required this.selecting,
    required this.busy,
    required this.onStartAlbumSelection,
    required this.onToggleAlbumSelection,
    required this.onCancelAlbumSelection,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.onDeleteSelected,
  });

  final VoidCallback onCreate;
  final ValueChanged<Album> onOpen;
  final Set<String> selectedAlbumIds;
  final bool selecting;
  final bool busy;
  final VoidCallback onStartAlbumSelection;
  final ValueChanged<Album> onToggleAlbumSelection;
  final VoidCallback onCancelAlbumSelection;
  final ValueChanged<Album> onToggleFavorite;
  final ValueChanged<Album> onDelete;
  final ValueChanged<List<Album>> onDeleteSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(libraryAlbumsProvider);
    return albums.when(
      loading: () => const SliverToBoxAdapter(
        child: Center(
          child: CircularProgressIndicator(
            key: Key('library-albums-loading'),
          ),
        ),
      ),
      error: (_, __) => SliverToBoxAdapter(
        child: _StateMessage(
          key: const Key('library-albums-error'),
          icon: Icons.folder_off_outlined,
          title: tr('Không thể đọc Album'),
          message: tr('Album trên thiết bị chưa tải được. Hãy thử lại.'),
          actionLabel: tr('Thử lại'),
          onAction: () => ref.invalidate(libraryAlbumsProvider),
        ),
      ),
      data: (items) {
        final selectedCount =
            items.where((album) => selectedAlbumIds.contains(album.id)).length;
        return SliverMainAxisGroup(
          slivers: [
            // The empty state carries its own create button.
            if (items.isNotEmpty)
              SliverToBoxAdapter(
                child: _AlbumToolbar(
                  selecting: selecting,
                  selectedCount: selectedCount,
                  busy: busy,
                  onCreate: onCreate,
                  onStartSelection: onStartAlbumSelection,
                  onCancelSelection: onCancelAlbumSelection,
                ),
              ),
            items.isEmpty
                ? SliverToBoxAdapter(
                    child: _AlbumEmptyState(onCreate: onCreate),
                  )
                : SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final largeText = _usesLargeText(context);
                      final columns = _albumGridColumnCount(
                        constraints.crossAxisExtent,
                      );
                      final cardWidth = (constraints.crossAxisExtent -
                              32 -
                              _albumGridSpacing * (columns - 1)) /
                          columns;
                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        sliver: SliverGrid(
                          key: const Key('library-album-grid'),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            crossAxisSpacing: _albumGridSpacing,
                            mainAxisSpacing: 16,
                            mainAxisExtent: cardWidth * _albumCoverRatio +
                                (largeText ? 104 : 68),
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final album = items[index];
                              return _AlbumFolderCard(
                                album: album,
                                selectionMode: selecting,
                                selected: selectedAlbumIds.contains(album.id),
                                busy: busy,
                                onOpen: () => selecting
                                    ? onToggleAlbumSelection(album)
                                    : onOpen(album),
                                onToggleFavorite: () => onToggleFavorite(album),
                                onDelete: () => onDelete(album),
                              );
                            },
                            childCount: items.length,
                          ),
                        ),
                      );
                    },
                  ),
            SliverToBoxAdapter(
              child: SizedBox(height: selecting ? 184 : 112),
            ),
          ],
        );
      },
    );
  }
}

class _AlbumToolbar extends StatelessWidget {
  const _AlbumToolbar({
    required this.selecting,
    required this.selectedCount,
    required this.busy,
    required this.onCreate,
    required this.onStartSelection,
    required this.onCancelSelection,
  });

  final bool selecting;
  final int selectedCount;
  final bool busy;
  final VoidCallback onCreate;
  final VoidCallback onStartSelection;
  final VoidCallback onCancelSelection;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      selecting
          ? tr('{0} Album đã chọn', [selectedCount])
          : tr('Danh sách Album của bạn'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w900,
        fontSize: 18,
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AlbumSelectionButton(
          selecting: selecting,
          onTap: busy
              ? null
              : selecting
                  ? onCancelSelection
                  : onStartSelection,
        ),
        const SizedBox(width: 12),
        _CreateAlbumButton(onTap: busy ? null : onCreate),
      ],
    );
    return Padding(
      padding: _libraryToolbarPadding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 430) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: 8),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class _CreateAlbumButton extends StatelessWidget {
  const _CreateAlbumButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: _LibraryToolbarButton(
        child: StickerButton(
          key: const Key('library-create-album'),
          onPressed: onTap,
          surfaceColor: AppColors.yellow,
          edgeColor: AppColors.duoOrange,
          text: tr('+ Tạo Album'),
          fontSize: 12,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          expand: true,
        ),
      ),
    );
  }
}

class _AlbumFolderCard extends ConsumerWidget {
  const _AlbumFolderCard({
    required this.album,
    required this.onOpen,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.selectionMode,
    required this.selected,
    required this.busy,
  });

  final Album album;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;
  final bool selectionMode;
  final bool selected;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(libraryAlbumPhotoNotesProvider(album.id));
    // Same list as the opened Album, so photos in the trash are not counted.
    final count = notes.valueOrNull?.length;

    return Semantics(
      button: true,
      label: selectionMode
          ? '${selected ? tr('Bỏ chọn') : tr('Chọn')} Album ${album.name}'
          : tr('Mở Album {0}', [album.name]),
      child: Container(
        key: Key('library-album-${album.id}'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: selected ? AppColors.yellow : AppColors.softWhite,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.ink,
            width: selected ? 3.2 : 2.2,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: busy ? null : onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ExcludeSemantics(
                        child: _AlbumCover(
                          album: album,
                          notes: notes.valueOrNull ?? const [],
                        ),
                      ),
                      if (selectionMode)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: _AlbumCornerIcon(
                            icon: selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color:
                                selected ? AppColors.coral : AppColors.mutedInk,
                          ),
                        )
                      else ...[
                        Positioned(
                          top: 0,
                          left: 0,
                          child: SizedBox.square(
                            dimension: 48,
                            child: StickerButton(
                              key: Key('library-album-favorite-${album.id}'),
                              semanticLabel: album.isFavorite
                                  ? tr('Bỏ yêu thích {0}', [album.name])
                                  : tr('Yêu thích {0}', [album.name]),
                              onPressed: busy ? null : onToggleFavorite,
                              padding: EdgeInsets.zero,
                              radius: 8,
                              expand: true,
                              flat: true,
                              showShadow: false,
                              borderColor: Colors.transparent,
                              surfaceColor: Colors.transparent,
                              icon: _AlbumCornerIcon(
                                icon: album.isFavorite
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                color: album.isFavorite
                                    ? AppColors.orangeText
                                    : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: SizedBox.square(
                            dimension: 48,
                            child: PopupMenuButton<_AlbumAction>(
                              key: Key('library-album-menu-${album.id}'),
                              tooltip: tr('Tùy chọn Album {0}', [album.name]),
                              enabled: !busy,
                              padding: EdgeInsets.zero,
                              color: AppColors.softWhite,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: AppColors.ink,
                                  width: 2,
                                ),
                              ),
                              icon: const _AlbumCornerIcon(
                                icon: Icons.more_horiz_rounded,
                              ),
                              onSelected: (_) => onDelete(),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: _AlbumAction.delete,
                                  child: Text(
                                    tr('Xóa Album'),
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const ColoredBox(
                  color: AppColors.ink,
                  child: SizedBox(height: 2.2),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        album.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        count == null
                            ? tr('Đang đếm…')
                            : tr('{0} ảnh', [count]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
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
  }
}

/// Up to three photos of the Album, or its icon while it is empty.
class _AlbumCover extends StatelessWidget {
  const _AlbumCover({required this.album, required this.notes});

  static const _colors = [
    AppColors.paleGold,
    Color(0xFFBFE6FF),
    Color(0xFFC9F2E3),
    Color(0xFFFFD9CF),
    Color(0xFFE9D5F5),
  ];

  final Album album;
  final List<PhotoNote> notes;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox.square(dimension: 2.2);
    final tiles = [
      for (final note in notes.take(3))
        Expanded(child: _AlbumCoverPhoto(note: note)),
    ];
    // Stable per Album, and the same on every device.
    final color =
        _colors[album.id.codeUnits.fold(0, (a, b) => a + b) % _colors.length];
    if (tiles.isEmpty) {
      return ColoredBox(
        color: color,
        child: Center(
          child: Text(
            album.icon,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(fontSize: 46),
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: AppColors.ink,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tiles.first,
              if (tiles.length == 2) ...[gap, tiles[1]],
              if (tiles.length == 3) ...[
                gap,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [tiles[1], gap, tiles[2]],
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: 8,
          bottom: 8,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            child: Text(
              album.icon,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 17, height: 1),
            ),
          ),
        ),
      ],
    );
  }
}

class _AlbumCoverPhoto extends ConsumerWidget {
  const _AlbumCoverPhoto({required this.note});

  final PhotoNote note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref
        .watch(libraryPhotoNoteSnapshotProvider(note.id))
        .valueOrNull
        ?.mediaAsset;
    if (media == null) return const ColoredBox(color: AppColors.cream);
    return ColoredBox(
      color: AppColors.cream,
      child: _LocalLibraryImage(
        mediaAsset: media,
        semanticLabel: '',
        cacheWidth: 480,
      ),
    );
  }
}

/// Outlined round badge that stays readable on top of a photo.
class _AlbumCornerIcon extends StatelessWidget {
  const _AlbumCornerIcon({required this.icon, this.color = AppColors.ink});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      );
}

enum _AlbumAction { delete }

class _AlbumSelectionAction extends StatelessWidget {
  const _AlbumSelectionAction({
    required this.selectedCount,
    required this.busy,
    required this.onViewVocabulary,
    required this.onDelete,
  });

  final int selectedCount;
  final bool busy;
  final VoidCallback? onViewVocabulary;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('library-album-selection-action-bar'),
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: StickerButton(
              key: const Key('library-view-selected-album-vocabulary'),
              onPressed: busy ? null : onViewVocabulary,
              surfaceColor: const Color(0xFF52B21A),
              textColor: AppColors.ink,
              icon: busy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.menu_book_rounded, size: 16),
              text: tr('Xem từ vựng ({0} Album)', [selectedCount]),
              fontSize: 12,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
              expand: true,
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
            child: StickerButton(
              key: const Key('library-delete-selected-albums'),
              onPressed: busy ? null : onDelete,
              surfaceColor: Colors.white,
              textColor: AppColors.redText,
              edgeColor: const Color(0xFFE5B5B5),
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 16,
                color: AppColors.redText,
              ),
              text: tr('Xóa Album'),
              fontSize: 13,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
              expand: true,
            ),
          ),
        ),
      ],
    );
  }
}

class _AlbumEmptyState extends StatelessWidget {
  const _AlbumEmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      key: const Key('library-albums-empty'),
      icon: Icons.create_new_folder_outlined,
      title: tr('Chưa có Album nào'),
      message: tr('Tạo thư mục đầu tiên để gom các Photo Note theo chủ đề.'),
      actionLabel: tr('Tạo Album đầu tiên'),
      actionKey: const Key('library-create-album'),
      onAction: onCreate,
    );
  }
}

class _AlbumDetailView extends ConsumerWidget {
  const _AlbumDetailView({
    required this.album,
    required this.onBack,
    required this.onAddPhotos,
    required this.onOpenPhotoNote,
    required this.onRemovePhoto,
  });

  final Album album;
  final VoidCallback onBack;
  final VoidCallback onAddPhotos;
  final ValueChanged<String> onOpenPhotoNote;
  final ValueChanged<PhotoNote> onRemovePhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(libraryAlbumPhotoNotesProvider(album.id));
    final largeText = _usesLargeText(context);
    final back = AppBackButton(
      key: const Key('library-album-detail-back'),
      tooltip: tr('Tất cả Album'),
      onPressed: onBack,
    );
    final title = Column(
      key: const Key('library-album-detail-title'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${album.icon} ${album.name}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.ink,
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
            fontSize: 20,
            height: 1.2,
          ),
        ),
        if (notes.valueOrNull case final items?)
          Text(
            tr('{0} ảnh', [items.length]),
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
    final addPhotos = _LibraryToolbarButton(
      child: StickerButton(
        key: const Key('library-album-add-photos'),
        onPressed: onAddPhotos,
        surfaceColor: AppColors.yellow,
        edgeColor: AppColors.duoOrange,
        text: tr('+ Thêm ảnh'),
        fontSize: 13,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        radius: 14,
        expand: true,
      ),
    );
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 20, 18),
            // Enlarged text gets the full width under the buttons.
            child: largeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [back, const Spacer(), addPhotos]),
                      const SizedBox(height: 14),
                      title,
                    ],
                  )
                : Row(
                    children: [
                      back,
                      const SizedBox(width: 14),
                      Expanded(child: title),
                      const SizedBox(width: 10),
                      addPhotos,
                    ],
                  ),
          ),
        ),
        notes.when(
          loading: () => const SliverToBoxAdapter(
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, __) => SliverToBoxAdapter(
            child: _StateMessage(
              icon: Icons.folder_off_outlined,
              title: tr('Không thể mở Album'),
              message: tr('Danh sách ảnh trong Album chưa tải được.'),
              actionLabel: tr('Thử lại'),
              onAction: () =>
                  ref.invalidate(libraryAlbumPhotoNotesProvider(album.id)),
            ),
          ),
          data: (items) => items.isEmpty
              ? SliverToBoxAdapter(
                  child: _StateMessage(
                    key: const Key('library-album-detail-empty'),
                    icon: Icons.photo_library_outlined,
                    title: tr('Album đang trống'),
                    message: tr('Thêm Photo Note từ Thư viện vào Album này.'),
                    actionLabel: tr('Thêm ảnh'),
                    onAction: onAddPhotos,
                  ),
                )
              : SliverMainAxisGroup(
                  slivers: [
                    SliverLayoutBuilder(
                      builder: (context, constraints) => SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        sliver: SliverGrid(
                          key: const Key('library-album-photo-list'),
                          gridDelegate: _photoNoteGridDelegate(
                            constraints.crossAxisExtent,
                            largeText: _usesLargeText(context),
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final note = items[index];
                              return _PhotoNoteCard(
                                note: note,
                                onTap: () => onOpenPhotoNote(note.id),
                                onRemoveFromAlbum: () => onRemovePhoto(note),
                              );
                            },
                            childCount: items.length,
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 112)),
                  ],
                ),
        ),
      ],
    );
  }
}

class _AlbumAssignmentBanner extends StatelessWidget {
  const _AlbumAssignmentBanner({
    required this.album,
    required this.selectedCount,
    required this.onCancel,
  });

  final Album album;
  final int selectedCount;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('library-album-assignment-banner'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        border: Border.all(color: AppColors.ink, width: 2.2),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.touch_app_outlined, color: AppColors.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr('Chọn ảnh cho {0} {1} • {2} đã chọn',
                  [album.icon, album.name, selectedCount]),
              style: const TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox.square(
            dimension: 48,
            child: StickerButton(
              key: const Key('library-album-assignment-cancel'),
              onPressed: onCancel,
              semanticLabel: tr('Hủy thêm ảnh'),
              icon: const Icon(Icons.close_rounded, size: 22),
              surfaceColor: AppColors.softWhite,
              padding: EdgeInsets.zero,
              radius: 14,
              flat: true,
              expand: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumAssignmentAction extends StatelessWidget {
  const _AlbumAssignmentAction({
    required this.selectedCount,
    required this.busy,
    required this.onConfirm,
  });

  final int selectedCount;
  final bool busy;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: StickerButton(
        key: const Key('library-album-assignment-confirm'),
        onPressed: busy ? null : onConfirm,
        surfaceColor: AppColors.lime,
        textColor: AppColors.ink,
        icon: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Icon(Icons.drive_file_move_outline, size: 20),
        text: selectedCount == 0
            ? tr('Chọn ít nhất 1 ảnh')
            : tr('Thêm {0} ảnh vào Album', [selectedCount]),
        fontSize: 16,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        minHeight: 56,
        radius: 14,
        expand: true,
      ),
    );
  }
}

typedef _NewAlbumDraft = ({String name, String icon});

class _CreateAlbumDialog extends StatefulWidget {
  const _CreateAlbumDialog();

  @override
  State<_CreateAlbumDialog> createState() => _CreateAlbumDialogState();
}

class _CreateAlbumDialogState extends State<_CreateAlbumDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _gridScrollController = ScrollController();
  String _selectedCategory = tr('Gợi ý');
  String _searchQuery = '';
  late String _selectedIcon;

  @override
  void initState() {
    super.initState();
    _selectedIcon = '📁';
    _searchController.addListener(() {
      final query = _searchController.text.trim().toLowerCase();
      if (query != _searchQuery) {
        setState(() {
          _searchQuery = query;
        });
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _gridScrollController.dispose();
    super.dispose();
  }

  Future<void> _openEmojiPicker() async {
    final emoji = await EmojiPickerDialog.show(
      context,
      title: tr('Kho Sticker Album'),
      currentEmoji: _selectedIcon,
      controlKey: 'album-emoji-picker',
    );
    if (emoji != null && emoji.isNotEmpty && mounted) {
      setState(() {
        _selectedIcon = emoji;
      });
    }
  }

  String _normalize(String input) {
    var result = input.toLowerCase();
    const withDia =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const withoutDia =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (var i = 0; i < withDia.length; i++) {
      result = result.replaceAll(withDia[i], withoutDia[i]);
    }
    return result;
  }

  List<EmojiItem> _getFilteredEmojis() {
    if (_searchQuery.isNotEmpty) {
      final normalizedQuery = _normalize(_searchQuery);
      final seen = <String>{};
      final results = <EmojiItem>[];
      for (final item in kAllEmojis) {
        if (seen.contains(item.emoji)) continue;
        final normName = _normalize('${item.name} ${tr(item.name)}');
        final normKeywords = _normalize(item.keywords);
        if (normName.contains(normalizedQuery) ||
            normKeywords.contains(normalizedQuery) ||
            item.emoji == _searchQuery) {
          seen.add(item.emoji);
          results.add(item);
        }
      }
      return results;
    }

    if (_selectedCategory == 'Gợi ý') {
      final items =
          kAllEmojis.where((item) => item.category == 'Gợi ý').toList();
      if (!items.any((i) => i.emoji == _selectedIcon)) {
        items.insert(
          0,
          EmojiItem(
            emoji: _selectedIcon,
            name: tr('Đã chọn'),
            category: 'Gợi ý',
            keywords: '',
          ),
        );
      }
      return items;
    }

    return kAllEmojis
        .where((item) => item.category == _selectedCategory)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _getFilteredEmojis();

    return AlertDialog(
      key: const Key('library-create-album-dialog'),
      backgroundColor: AppColors.softWhite,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.ink, width: 2.8),
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.lavender,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.ink, width: 1.8),
            ),
            child: const Icon(
              Icons.create_new_folder_rounded,
              color: AppColors.ink,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('Tạo Album mới'),
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  tr('Kho sticker sắc màu theo chủ đề'),
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    color: AppColors.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(1.5, 1.5),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Text(
              _selectedIcon,
              style: const TextStyle(fontSize: 22),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('library-album-name-field'),
                controller: _nameController,
                autofocus: true,
                maxLength: 60,
                textInputAction: TextInputAction.done,
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: tr('Tên Album'),
                  hintText: tr('Ví dụ: Đồ ăn quanh mình'),
                  labelStyle: const TextStyle(
                    fontFamily: 'Nunito',
                    fontWeight: FontWeight.w700,
                    color: AppColors.mutedInk,
                  ),
                  hintStyle: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12.5,
                    color: AppColors.mutedInk,
                  ),
                  counterText: '',
                  prefixIcon: const Icon(
                    Icons.drive_file_rename_outline_rounded,
                    size: 20,
                    color: AppColors.mutedInk,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 1.8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 2.2),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Chọn biểu tượng album'),
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  InkWell(
                    key: const Key('library-album-open-emoji-picker'),
                    onTap: _openEmojiPicker,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: AppColors.orangeText,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            tr('Kho Sticker'),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              fontFamily: 'Nunito',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.ink, width: 1.8),
                ),
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: AppColors.mutedInk,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.cancel_rounded,
                                size: 16, color: AppColors.mutedInk),
                            onPressed: () {
                              _searchController.clear();
                            },
                          )
                        : null,
                    hintText: tr('Tìm kiếm: mèo, cờ vn, sách, tim, bơ, sao...'),
                    hintStyle: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 12,
                      color: AppColors.mutedInk,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_searchQuery.isEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          key: const Key('library-album-more-stickers-button'),
                          onTap: _openEmojiPicker,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.softWhite,
                              border:
                                  Border.all(color: AppColors.ink, width: 1.5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.add_rounded,
                                    color: AppColors.ink, size: 14),
                                const SizedBox(width: 2),
                                Text(
                                  tr('Thêm'),
                                  style: const TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      for (final category in kEmojiCategories)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(tr(category)),
                            selected: _selectedCategory == category,
                            selectedColor: AppColors.lime,
                            backgroundColor: Colors.white,
                            checkmarkColor: AppColors.darkGreen,
                            labelStyle: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 11,
                              fontWeight: _selectedCategory == category
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                              color: _selectedCategory == category
                                  ? AppColors.darkGreen
                                  : AppColors.ink,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                color: AppColors.ink,
                                width: _selectedCategory == category ? 2 : 1.5,
                              ),
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() => _selectedCategory = category);
                                if (_gridScrollController.hasClients) {
                                  _gridScrollController.jumpTo(0);
                                }
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: filteredList.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🔍', style: TextStyle(fontSize: 28)),
                              const SizedBox(height: 6),
                              Text(
                                tr('Không tìm thấy sticker nào cho "{0}"',
                                    [_searchQuery]),
                                style: const TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 12.5,
                                  color: AppColors.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) => GridView.builder(
                          controller: _gridScrollController,
                          shrinkWrap: true,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: constraints.maxWidth < 232
                                ? 3
                                : constraints.maxWidth < 340
                                    ? 4
                                    : 5,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1,
                          ),
                          itemCount: filteredList.length,
                          itemBuilder: (context, index) {
                            final item = filteredList[index];
                            final isSelected = item.emoji == _selectedIcon;

                            return Tooltip(
                              message: tr(item.name),
                              child: Material(
                                color: isSelected
                                    ? AppColors.yellow
                                    : Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(
                                    color: AppColors.ink,
                                    width: isSelected ? 2.6 : 1.5,
                                  ),
                                ),
                                child: InkWell(
                                  key: Key('library-album-icon-${item.emoji}'),
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => setState(
                                      () => _selectedIcon = item.emoji),
                                  child: Center(
                                    child: Text(
                                      item.emoji,
                                      style: const TextStyle(fontSize: 22),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      actions: [
        StickerButton(
          onPressed: () => Navigator.of(context).pop(),
          text: tr('Hủy'),
          fontSize: 14,
          minHeight: 48,
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        StickerButton(
          key: const Key('library-create-album-confirm'),
          onPressed: _submit,
          surfaceColor: AppColors.yellow,
          edgeColor: AppColors.duoOrange,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          text: tr('Tạo Album'),
          fontSize: 14,
          minHeight: 48,
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
      ],
    );
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop((name: name, icon: _selectedIcon));
  }
}
