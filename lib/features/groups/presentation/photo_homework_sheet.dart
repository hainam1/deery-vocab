import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../domain/group_models.dart';
import '../domain/photo_homework.dart';
import 'groups_provider.dart';

final photoHomeworkProvider = FutureProvider.autoDispose
    .family<PhotoHomework, ({GroupOwner owner, String taskId})>(
        (ref, key) async {
  final repository =
      await ref.watch(groupsRepositoryProvider(key.owner).future);
  if (repository == null) {
    throw GroupException(
      GroupFailureKind.unavailable,
      tr('Chưa kết nối được dịch vụ lớp học.'),
    );
  }
  return repository.getPhotoTask(key.taskId);
});

/// The teacher sees who has enough words and who is short; a student sees the
/// own words. [onOpenChat] is null when the chat is already behind the sheet.
Future<void> showPhotoHomeworkSheet(
  BuildContext context, {
  required GroupOwner owner,
  required String taskId,
  VoidCallback? onOpenChat,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.softWhite,
      builder: (_) => FractionallySizedBox(
        heightFactor: .88,
        child: PhotoHomeworkSheet(
          owner: owner,
          taskId: taskId,
          onOpenChat: onOpenChat,
        ),
      ),
    );

class PhotoHomeworkSheet extends ConsumerStatefulWidget {
  const PhotoHomeworkSheet({
    super.key,
    required this.owner,
    required this.taskId,
    this.onOpenChat,
  });

  final GroupOwner owner;
  final String taskId;
  final VoidCallback? onOpenChat;

  @override
  ConsumerState<PhotoHomeworkSheet> createState() => _PhotoHomeworkSheetState();
}

class _PhotoHomeworkSheetState extends ConsumerState<PhotoHomeworkSheet> {
  bool _busy = false;

  /// The answer to the last thing the teacher did. A snackbar would open below
  /// the sheet, where nobody sees it.
  String? _message;

  ({GroupOwner owner, String taskId}) get _key =>
      (owner: widget.owner, taskId: widget.taskId);

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      message = await action();
    } on GroupException catch (error) {
      message = error.message;
    } catch (_) {
      message = tr('Không thể cập nhật tiến độ lúc này.');
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<void> _mark(PhotoHomeworkStudent student, PhotoHomeworkWord word) =>
      _run(() async {
        final repository =
            await ref.read(groupsRepositoryProvider(widget.owner).future);
        await repository?.markPhotoWord(
          taskId: widget.taskId,
          studentUserId: student.userId,
          wordKey: word.key,
          counted: !word.counted,
        );
        ref.invalidate(photoHomeworkProvider(_key));
        await ref.read(photoHomeworkProvider(_key).future);
        return null;
      });

  Future<void> _remind() => _run(() async {
        final repository =
            await ref.read(groupsRepositoryProvider(widget.owner).future);
        final count = await repository?.remindPhotoTask(widget.taskId) ?? 0;
        return tr('Đã nhắc {0} bạn gửi thêm ảnh.', [count]);
      });

  @override
  Widget build(BuildContext context) {
    // Keeps the provider's repository alive while the sheet is open.
    ref.watch(groupsRepositoryProvider(widget.owner));
    final homework = ref.watch(photoHomeworkProvider(_key));
    final value = homework.valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.softWhite,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.softWhite,
        title: Text(
          value == null ? tr('Bài tập chụp ảnh') : photoTopicLabel(value.topic),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('photo-homework-refresh'),
              tooltip: tr('Tải lại'),
              onPressed: homework.isLoading
                  ? null
                  : () => ref.invalidate(photoHomeworkProvider(_key)),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('photo-homework-close'),
              tooltip: tr('Đóng'),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
      body: value != null
          ? _body(value)
          : homework.hasError
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      switch (homework.error) {
                        GroupException(:final message) => message,
                        _ => tr('Chưa tải được tiến độ học tập.'),
                      },
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _body(PhotoHomework homework) {
    final done = homework.students.where(homework.isDone).length;
    final short = homework.students.length - done;
    return ListView(
      key: const Key('photo-homework-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Text(
          homework.isOpen
              ? tr('Mục tiêu {0} từ · hạn {1}', [
                  homework.targetWordCount,
                  photoHomeworkDate(homework.dueAt),
                ])
              : tr('Mục tiêu {0} từ · đã kết thúc', [homework.targetWordCount]),
        ),
        const SizedBox(height: 4),
        Text(
          homework.isOwner
              ? tr(
                  'App tự đếm từ trong ảnh các bạn gửi vào chat lớp. Bấm vào tên để xem từ, bấm vào một từ để tính thêm hoặc bỏ ra.')
              : tr(
                  'App tự đếm từ trong ảnh bạn gửi vào chat lớp. Mỗi từ tính một lần. Giáo viên có thể tính thêm từ app bỏ sót.'),
          style: const TextStyle(color: AppColors.mutedInk),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('photo-homework-message'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3FF),
                border: Border.all(color: AppColors.ink),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(_message!),
            ),
          ),
        ],
        if (homework.isOwner) ...[
          const SizedBox(height: 12),
          Text(
            tr('{0} bạn đủ · {1} bạn thiếu', [done, short]),
            key: const Key('photo-homework-summary'),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          if (homework.isOpen && short > 0) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: FilledButton.icon(
                key: const Key('photo-homework-remind'),
                onPressed: _busy ? null : _remind,
                icon: const Icon(Icons.notifications_active_outlined),
                label: Text(tr('Nhắc {0} bạn còn thiếu', [short])),
              ),
            ),
          ],
        ],
        const SizedBox(height: 12),
        if (homework.students.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              tr('Chưa có học viên đang hoạt động.'),
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final student in homework.byNeed) _student(homework, student),
        if (!homework.isOwner && homework.isOpen && widget.onOpenChat != null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: FilledButton.icon(
              key: const Key('photo-homework-open-chat'),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onOpenChat!();
              },
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(tr('Gửi ảnh trong chat lớp')),
            ),
          ),
      ],
    );
  }

  Widget _student(PhotoHomework homework, PhotoHomeworkStudent student) {
    final done = homework.isDone(student);
    final color = done ? AppColors.greenText : AppColors.redText;
    final score = '${student.wordCount}/${homework.targetWordCount}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: AppColors.softWhite,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.ink, width: 2),
      ),
      child: ExpansionTile(
        key: Key('photo-homework-student-${student.userId}'),
        initiallyExpanded: !homework.isOwner,
        shape: const Border(),
        leading: Icon(
          done ? Icons.check_circle_rounded : Icons.pending_outlined,
          color: color,
        ),
        title: Text(
          student.displayName,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          done
              ? tr('Đủ · {0} từ', [score])
              : tr('Thiếu {0} từ · {1}', [homework.missing(student), score]),
          style: TextStyle(color: color, fontWeight: FontWeight.w800),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (student.words.isEmpty)
            Text(tr('Chưa gửi ảnh nào có từ.'))
          else ...[
            _words(homework, student, counted: true),
            _words(homework, student, counted: false),
          ],
        ],
      ),
    );
  }

  Widget _words(
    PhotoHomework homework,
    PhotoHomeworkStudent student, {
    required bool counted,
  }) {
    final words = [
      for (final word in student.words)
        if (word.counted == counted) word,
    ];
    if (words.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            counted
                ? tr('Đã tính ({0})', [words.length])
                : tr('Chưa tính, app thấy không thuộc chủ đề ({0})',
                    [words.length]),
            style: const TextStyle(color: AppColors.mutedInk),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final word in words) _word(homework, student, word),
            ],
          ),
        ],
      ),
    );
  }

  Widget _word(
    PhotoHomework homework,
    PhotoHomeworkStudent student,
    PhotoHomeworkWord word,
  ) {
    final key = Key('photo-homework-word-${student.userId}-${word.key}');
    const green = Color(0xFFDDF7D0);
    final label = Text(
      word.meaning.isEmpty ? word.word : '${word.word} · ${word.meaning}',
      style: const TextStyle(color: AppColors.ink),
    );
    // A student only reads. A disabled FilterChip would fade the words.
    if (!homework.isOwner) {
      return Chip(
        key: key,
        avatar: word.counted
            ? const Icon(Icons.check_rounded, size: 18, color: AppColors.ink)
            : null,
        backgroundColor: word.counted ? green : AppColors.softWhite,
        label: label,
      );
    }
    return FilterChip(
      key: key,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      selected: word.counted,
      selectedColor: green,
      backgroundColor: AppColors.softWhite,
      label: label,
      onSelected: (_) => _busy ? null : _mark(student, word),
    );
  }
}

String photoHomeworkDate(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)} '
      '${two(local.day)}/${two(local.month)}';
}
