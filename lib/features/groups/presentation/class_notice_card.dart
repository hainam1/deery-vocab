import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../domain/group_models.dart';
import 'group_management_sheet.dart';
import 'groups_provider.dart';
import 'photo_homework_sheet.dart';
import 'task_progress_sheet.dart';

typedef ClassKey = ({GroupOwner owner, String groupId});

/// Everything the teacher told the class, pinned or not.
final classAnnouncementsProvider = FutureProvider.autoDispose
    .family<List<LearningGroupAnnouncement>, ClassKey>((ref, key) async {
  final repository =
      await ref.watch(groupsRepositoryProvider(key.owner).future);
  return repository == null
      ? const []
      : await repository.listAnnouncements(key.groupId);
});

/// The homework of a class, open or over.
final classTasksProvider = FutureProvider.autoDispose
    .family<List<LearningGroupSystemTask>, ClassKey>((ref, key) async {
  final repository =
      await ref.watch(groupsRepositoryProvider(key.owner).future);
  return repository == null
      ? const []
      : await repository.listSystemTasks(key.groupId);
});

/// An announcement or a piece of homework between the messages of a chat.
/// Exactly one of the two is set.
typedef ClassNotice = ({
  DateTime createdAt,
  LearningGroupAnnouncement? announcement,
  LearningGroupSystemTask? task,
});

/// Oldest first, like the messages.
List<ClassNotice> classNotices(
  List<LearningGroupAnnouncement> announcements,
  List<LearningGroupSystemTask> tasks,
) =>
    [
      for (final item in announcements)
        (createdAt: item.createdAt, announcement: item, task: null),
      for (final task in tasks)
        (createdAt: task.createdAt, announcement: null, task: task),
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

/// Opens [task] where the viewer can do something about it.
Future<void> openClassTask(
  BuildContext context, {
  required GroupOwner owner,
  required String groupId,
  required LearningGroupSystemTask task,
}) {
  if (task.isPhoto) {
    return showPhotoHomeworkSheet(context, owner: owner, taskId: task.id);
  }
  if (task.progressStatus == 'owner_view') {
    return showTaskProgressSheet(context,
        owner: owner, task: task, canRemind: !task.isOver);
  }
  return showGroupManagementSheetById(context, owner: owner, groupId: groupId);
}

/// Stands out from the messages: the full width, gold, with a title of its own.
class ClassNoticeCard extends StatelessWidget {
  const ClassNoticeCard({super.key, required this.notice, this.onOpenTask});

  final ClassNotice notice;
  final ValueChanged<LearningGroupSystemTask>? onOpenTask;

  @override
  Widget build(BuildContext context) {
    final task = notice.task;
    final announcement = notice.announcement;
    return Padding(
      key: ValueKey('class-notice-${task?.id ?? announcement!.id}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: AppColors.paleGold,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.ink, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: task == null || onOpenTask == null
              ? null
              : () => onOpenTask!(task),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ColoredBox(
                color: AppColors.yellow,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        task == null
                            ? Icons.campaign_rounded
                            : Icons.assignment_rounded,
                        size: 18,
                        color: AppColors.ink,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          task == null
                              ? tr('Thông báo của giáo viên')
                              : tr('Bài tập mới'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task?.title ?? announcement!.body,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      task == null
                          ? '${announcement!.authorDisplayName} · '
                              '${photoHomeworkDate(notice.createdAt)}'
                          : task.isOver
                              ? tr('Mục tiêu {0} từ · đã kết thúc',
                                  [task.targetWordCount])
                              : tr('Mục tiêu {0} từ · hạn {1}', [
                                  task.targetWordCount,
                                  photoHomeworkDate(task.dueAt),
                                ]),
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
