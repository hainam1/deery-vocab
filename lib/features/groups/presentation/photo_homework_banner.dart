import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../domain/group_models.dart';
import '../domain/photo_homework.dart';
import 'groups_provider.dart';
import 'photo_homework_sheet.dart';

/// The open photo homework of a class, unfinished ones first.
final openPhotoHomeworkProvider = FutureProvider.autoDispose.family<
    List<LearningGroupSystemTask>,
    ({GroupOwner owner, String groupId})>((ref, key) async {
  final repository =
      await ref.watch(groupsRepositoryProvider(key.owner).future);
  if (repository == null) return const [];
  final now = DateTime.now();
  final tasks = [
    for (final task in await repository.listSystemTasks(key.groupId))
      if (task.isPhoto && task.status == 'active' && task.dueAt.isAfter(now))
        task,
  ];
  return [
    ...tasks.where((task) => task.progressStatus != 'completed'),
    ...tasks.where((task) => task.progressStatus == 'completed'),
  ];
});

/// Above the messages of a class chat: how far the homework is. Shows nothing
/// without homework, and nothing while it cannot be loaded.
class PhotoHomeworkBanner extends ConsumerStatefulWidget {
  const PhotoHomeworkBanner({
    super.key,
    required this.owner,
    required this.groupId,
    required this.photoCount,
  });

  final GroupOwner owner;
  final String groupId;

  /// The photos of the chat that have reached the server. Another number means
  /// another count of words.
  final int photoCount;

  @override
  ConsumerState<PhotoHomeworkBanner> createState() =>
      _PhotoHomeworkBannerState();
}

class _PhotoHomeworkBannerState extends ConsumerState<PhotoHomeworkBanner> {
  ({GroupOwner owner, String groupId}) get _key =>
      (owner: widget.owner, groupId: widget.groupId);

  @override
  void didUpdateWidget(PhotoHomeworkBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoCount == widget.photoCount) return;
    // A provider must not change while widgets are being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(openPhotoHomeworkProvider(_key));
    });
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(openPhotoHomeworkProvider(_key)).valueOrNull ??
        const <LearningGroupSystemTask>[];
    if (tasks.isEmpty) return const SizedBox.shrink();
    // Two lines leave room for the messages; the class page has all of them.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final task in tasks.take(2)) _line(task)],
    );
  }

  Widget _line(LearningGroupSystemTask task) {
    final done = task.progressStatus == 'completed';
    final topic = photoTopicLabel(task.photoTopic!);
    return Material(
      color: done ? const Color(0xFFDDF7D0) : AppColors.paleGold,
      shape: const Border(
        bottom: BorderSide(color: AppColors.ink, width: 1.5),
      ),
      child: InkWell(
        key: Key('photo-homework-banner-${task.id}'),
        onTap: () async {
          await showPhotoHomeworkSheet(
            context,
            owner: widget.owner,
            taskId: task.id,
          );
          if (mounted) ref.invalidate(openPhotoHomeworkProvider(_key));
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Icon(
                  done
                      ? Icons.check_circle_rounded
                      : Icons.photo_camera_outlined,
                  size: 20,
                  color: AppColors.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    switch (task.progressStatus) {
                      'owner_view' => tr('{0}: {1}/{2} bạn đã đủ {3} từ', [
                          topic,
                          task.completedStudentCount,
                          task.assignedStudentCount,
                          task.targetWordCount,
                        ]),
                      'completed' => tr('{0}: bạn đã đủ, {1}/{2} từ', [
                          topic,
                          task.learnedWordCount,
                          task.targetWordCount,
                        ]),
                      _ => tr('{0}: {1}/{2} từ, còn thiếu {3} · hạn {4}', [
                          topic,
                          task.learnedWordCount,
                          task.targetWordCount,
                          task.targetWordCount - task.learnedWordCount,
                          photoHomeworkDate(task.dueAt),
                        ]),
                    },
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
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
