import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../domain/group_models.dart';
import 'group_teaching_provider.dart';

/// Who is done with [task] and who is not, and a reminder for the others.
Future<void> showTaskProgressSheet(
  BuildContext context, {
  required GroupOwner owner,
  required LearningGroupSystemTask task,
  required bool canRemind,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.softWhite,
      builder: (_) => FractionallySizedBox(
        heightFactor: .88,
        child: _TaskProgressSheet(
          owner: owner,
          task: task,
          canRemind: canRemind,
        ),
      ),
    );

class _TaskProgressSheet extends ConsumerStatefulWidget {
  const _TaskProgressSheet({
    required this.owner,
    required this.task,
    required this.canRemind,
  });

  final GroupOwner owner;
  final LearningGroupSystemTask task;
  final bool canRemind;

  @override
  ConsumerState<_TaskProgressSheet> createState() => _TaskProgressSheetState();
}

class _TaskProgressSheetState extends ConsumerState<_TaskProgressSheet> {
  bool _busy = false;

  /// The answer to the reminder. A snackbar would open below the sheet.
  String? _message;

  Future<void> _remind() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String message;
    try {
      final count = await withGroupsRepository(ref, widget.owner,
          (repository) => repository.remindTask(widget.task.id));
      message = tr('Đã nhắc {0} bạn chưa xong.', [count]);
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

  @override
  Widget build(BuildContext context) {
    final key = (owner: widget.owner, taskId: widget.task.id);
    final progress = ref.watch(groupTaskProgressProvider(key));
    final students = progress.valueOrNull;
    final left = students?.where((student) => !student.isDone).length ?? 0;
    return Scaffold(
      backgroundColor: AppColors.softWhite,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.softWhite,
        title: Text(
          widget.task.title,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('task-progress-refresh'),
              tooltip: tr('Tải lại'),
              onPressed: progress.isLoading
                  ? null
                  : () => ref.invalidate(groupTaskProgressProvider(key)),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('task-progress-close'),
              tooltip: tr('Đóng'),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
      body: students == null
          ? Center(
              child: progress.hasError
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        switch (progress.error) {
                          GroupException(:final message) => message,
                          _ => tr('Chưa tải được tiến độ học tập.'),
                        },
                        textAlign: TextAlign.center,
                      ),
                    )
                  : const CircularProgressIndicator(),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Text(
                  tr('{0} bạn đã xong · {1} bạn chưa xong',
                      [students.length - left, left]),
                  key: const Key('task-progress-summary'),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: const Key('task-progress-message'),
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
                if (widget.canRemind && left > 0) ...[
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: FilledButton.icon(
                      key: const Key('task-progress-remind'),
                      onPressed: _busy ? null : _remind,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: Text(tr('Nhắc {0} bạn chưa xong', [left])),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (students.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      tr('Chưa có học viên đang hoạt động.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final student in students)
                  Card(
                    key: ValueKey('task-progress-${student.userId}'),
                    color: AppColors.softWhite,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppColors.ink),
                    ),
                    child: ListTile(
                      leading: Icon(
                        student.isDone
                            ? Icons.check_circle_rounded
                            : Icons.pending_outlined,
                        color: student.isDone
                            ? AppColors.greenText
                            : AppColors.redText,
                      ),
                      title: Text(
                        student.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        student.isDone
                            ? tr('Đã xong')
                            : student.learnedWordCount == null
                                ? tr(
                                    'Chưa bật chia sẻ kết quả học, nên chưa đếm được.')
                                : widget.task.isReview
                                    ? tr('Chưa ôn')
                                    : tr('Đã học {0}/{1} từ', [
                                        student.learnedWordCount,
                                        widget.task.targetWordCount,
                                      ]),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
