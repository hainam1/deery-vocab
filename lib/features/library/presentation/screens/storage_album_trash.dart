part of 'storage_album_screen.dart';

class LibraryTrashScreen extends ConsumerWidget {
  const LibraryTrashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(libraryTrashPhotoNotesProvider);
    return GraphPaperScaffold(
      appBar: AppBar(title: Text(tr('Thùng rác'))),
      body: SafeArea(
        child: notes.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => _StateMessage(
            key: const Key('library-trash-error'),
            icon: Icons.delete_outline_rounded,
            title: tr('Không thể đọc thùng rác'),
            message: tr('Dữ liệu local chưa đọc được. Hãy thử lại.'),
            actionLabel: tr('Thử lại'),
            onAction: () => ref.invalidate(libraryTrashPhotoNotesProvider),
          ),
          data: (items) => items.isEmpty
              ? _StateMessage(
                  key: const Key('library-trash-empty'),
                  icon: Icons.delete_sweep_outlined,
                  title: tr('Thùng rác đang trống'),
                  message: tr(
                      'Bài đã chuyển vào đây có thể khôi phục trong 30 ngày.'),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Card(
                        margin: EdgeInsets.zero,
                        color: const Color(0xFFFFF3D6),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            tr('Bài trong thùng rác được giữ 30 ngày. Xóa vĩnh viễn có thể cần chờ đồng bộ cloud khi thiết bị có mạng.'),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => GridView.builder(
                          key: const Key('library-trash-list'),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          gridDelegate: _trashGridDelegate(
                            constraints.maxWidth,
                            MediaQuery.textScalerOf(context),
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final note = items[index];
                            return _TrashPhotoNoteCard(
                              note: note,
                              onRestore: () =>
                                  _restorePhotoNote(context, ref, note),
                              onDelete: () =>
                                  _requestPermanentDelete(context, ref, note),
                            );
                          },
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

Future<void> _restorePhotoNote(
  BuildContext context,
  WidgetRef ref,
  PhotoNote note,
) async {
  final confirmed = await _showLibraryConfirmation(
    context: context,
    title: tr('Khôi phục ảnh?'),
    message: tr('Bài và ảnh sẽ được khôi phục về danh sách Thư viện của bạn.'),
    confirmLabel: tr('Khôi phục'),
    confirmKey: const Key('library-restore-confirm-action'),
    confirmColor: AppColors.duoGreen,
  );
  if (!confirmed || !context.mounted) return;

  try {
    final repository = await ref.read(libraryRepositoryProvider.future);
    await repository.restorePhotoNotes(
      userId: note.userId,
      photoNoteIds: [note.id],
      restoredAt: DateTime.now().toUtc(),
    );
    _invalidateLibraryProviders(ref, note.id);
    if (context.mounted) {
      showTopNotification(
        context,
        SnackBar(content: Text(tr('Đã khôi phục bài vào Thư viện.'))),
      );
    }
  } catch (_) {
    if (context.mounted) {
      showTopNotification(
        context,
        SnackBar(content: Text(tr('Không thể khôi phục bài.'))),
      );
    }
  }
}

Future<void> _requestPermanentDelete(
  BuildContext context,
  WidgetRef ref,
  PhotoNote note,
) async {
  final confirmed = await _showLibraryConfirmation(
    context: context,
    title: tr('Yêu cầu xóa vĩnh viễn?'),
    message: tr(
        'Bài, ảnh và dữ liệu nguồn sẽ bị xóa khỏi thiết bị và không thể khôi phục. Nếu đã sao lưu, bản cloud cũng được đưa vào hàng chờ xóa kể cả khi Cloud Backup đang tắt.'),
    confirmLabel: tr('Xóa vĩnh viễn'),
    confirmKey: const Key('library-permanent-delete-confirm-action'),
    confirmColor: _libraryDangerColor,
  );
  if (!confirmed || !context.mounted) return;

  try {
    final repository = await ref.read(libraryRepositoryProvider.future);
    await repository.requestPermanentDeletion(
      userId: note.userId,
      photoNoteIds: [note.id],
      requestedAt: DateTime.now().toUtc(),
    );
    final deletionService =
        await ref.read(libraryPhotoNoteDeletionServiceProvider.future);
    await deletionService?.maintain(
      userId: note.userId,
      now: DateTime.now().toUtc(),
    );
    _invalidateLibraryProviders(ref, note.id);
    if (context.mounted) {
      showTopNotification(
        context,
        SnackBar(
          content: Text(
            tr('Đã xóa khỏi thiết bị. Nếu có bản cloud, app sẽ tiếp tục xóa khi có mạng.'),
          ),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      showTopNotification(
        context,
        SnackBar(content: Text(tr('Không thể tạo yêu cầu xóa.'))),
      );
    }
  }
}

const _trashActionButtonSize = 48.0;

class _TrashPhotoNoteCard extends ConsumerWidget {
  const _TrashPhotoNoteCard({
    required this.note,
    required this.onRestore,
    required this.onDelete,
  });

  final PhotoNote note;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deletedAt = note.deletedAt!;
    final purgeAt = deletedAt.add(const Duration(days: 30));
    final daysLeft = purgeAt.difference(DateTime.now().toUtc()).inDays + 1;
    final snapshot = ref.watch(libraryPhotoNoteSnapshotProvider(note.id));
    return Container(
      key: Key('library-trash-note-${note.id}'),
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink, width: 2.2),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(0, 4)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ColoredBox(
                      color: const Color(0xFFF6F3EE),
                      child: snapshot.when(
                        loading: () => const _ImagePlaceholder(isLoading: true),
                        error: (_, __) => Center(
                          child: Text(
                            note.emoji ?? '📝',
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                        data: (value) => value == null
                            ? Center(
                                child: Text(
                                  note.emoji ?? '📝',
                                  style: const TextStyle(fontSize: 24),
                                ),
                              )
                            : _LocalLibraryImage(
                                mediaAsset: value.mediaAsset,
                                semanticLabel:
                                    tr('Ảnh đã xóa {0}', [note.title]),
                                cacheWidth: 640,
                              ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 6,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.2,
                      child: InkTag(
                        key: Key('library-trash-days-left-${note.id}'),
                        icon: Icons.schedule_rounded,
                        color: const Color(0xFFFFD9CF),
                        label: daysLeft > 0
                            ? tr('Còn {0} ngày', [daysLeft])
                            : tr('Đã hết hạn'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(17),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  key: Key('library-trash-deleted-at-${note.id}'),
                  tr('Đã xóa {0}', [_formatDate(deletedAt)]),
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _TrashActionButton(
              buttonKey: Key('library-trash-restore-${note.id}'),
              onPressed: onRestore,
              label: tr('Khôi phục'),
              icon: Icons.restore_rounded,
              surfaceColor: const Color(0xFFEAF9DF),
              edgeColor: const Color(0xFFB7DFA3),
            ),
            const SizedBox(height: 8),
            _TrashActionButton(
              buttonKey: Key('library-trash-delete-${note.id}'),
              onPressed: onDelete,
              label: tr('Xóa vĩnh viễn'),
              icon: Icons.delete_forever_rounded,
              surfaceColor: const Color(0xFFFFECEB),
              edgeColor: const Color(0xFFE5B5B5),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrashActionButton extends StatelessWidget {
  const _TrashActionButton({
    required this.buttonKey,
    required this.onPressed,
    required this.label,
    required this.icon,
    required this.surfaceColor,
    required this.edgeColor,
  });

  final Key buttonKey;
  final VoidCallback onPressed;
  final String label;
  final IconData icon;
  final Color surfaceColor;
  final Color edgeColor;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: _trashActionButtonSize,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: StickerButton(
            key: buttonKey,
            onPressed: onPressed,
            text: label,
            surfaceColor: surfaceColor,
            textColor: AppColors.ink,
            edgeColor: edgeColor,
            icon: Icon(icon, size: 18, color: AppColors.ink),
            fontSize: 13,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            radius: 12,
            flat: true,
            expand: true,
          ),
        ),
      );
}
