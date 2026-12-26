import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../chat/domain/operational_chat.dart';
import '../../chat/presentation/operational_chat_provider.dart';
import '../domain/group_models.dart';
import 'group_teaching_provider.dart';
import 'class_notice_card.dart';
import 'group_management_sheet.dart';
import 'groups_provider.dart';
import 'photo_homework_sheet.dart';

typedef _Pin = ({
  DateTime createdAt,
  String title,
  LearningGroupSystemTask? task,
  OperationalChatMessage? message,
});

/// Pinned messages in any chat and the active homework and notices of a class.
class PhotoHomeworkBanner extends ConsumerStatefulWidget {
  const PhotoHomeworkBanner({
    super.key,
    required this.owner,
    required this.groupId,
    required this.photoCount,
    required this.messages,
    required this.onMessage,
  });

  final GroupOwner owner;
  final String? groupId;
  final List<ChatPin> messages;
  final ValueChanged<OperationalChatMessage> onMessage;

  /// The photos of the chat that have reached the server. Another number means
  /// another count of words.
  final int photoCount;

  @override
  ConsumerState<PhotoHomeworkBanner> createState() =>
      _PhotoHomeworkBannerState();
}

class _PhotoHomeworkBannerState extends ConsumerState<PhotoHomeworkBanner> {
  ({GroupOwner owner, String groupId}) get _key =>
      (owner: widget.owner, groupId: widget.groupId!);

  Timer? _refresh;
  StreamSubscription<GroupRemoteSignal>? _signals;
  bool _expanded = false;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.groupId == null) return;
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) => _reload());
    // A new announcement shows at once. Homework has no signal of its own.
    ref.listenManual(groupsRepositoryProvider(widget.owner), (_, next) {
      _signals?.cancel();
      _signals = next.valueOrNull?.remoteSignals.listen((signal) {
        if (signal == GroupRemoteSignal.changed && mounted) _reload();
      });
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _refresh?.cancel();
    _signals?.cancel();
    super.dispose();
  }

  void _reload() {
    if (_expanded) {
      for (final task in ref.read(classTasksProvider(_key)).valueOrNull ??
          const <LearningGroupSystemTask>[]) {
        if (task.progressStatus == 'owner_view' && !task.isOver) {
          ref.invalidate(groupTaskProgressProvider(
              (owner: widget.owner, taskId: task.id)));
        }
      }
    }
    ref.invalidate(classTasksProvider(_key));
    ref.invalidate(classAnnouncementsProvider(_key));
  }

  @override
  void didUpdateWidget(PhotoHomeworkBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.groupId == null || oldWidget.photoCount == widget.photoCount) {
      return;
    }
    // A provider must not change while widgets are being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.groupId != null) {
        ref.invalidate(classTasksProvider(_key));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.groupId != null;
    final tasks =
        group ? ref.watch(classTasksProvider(_key)).valueOrNull : null;
    final announcements =
        group ? ref.watch(classAnnouncementsProvider(_key)).valueOrNull : null;
    final pins = <_Pin>[
      for (final task in tasks ?? const <LearningGroupSystemTask>[])
        if (!task.isOver)
          (
            createdAt: task.createdAt,
            title: task.title,
            task: task,
            message: null
          ),
      for (final item in announcements ?? const <LearningGroupAnnouncement>[])
        if (item.isPinned)
          (
            createdAt: item.createdAt,
            title: item.body,
            task: null,
            message: null
          ),
      for (final pin in widget.messages)
        (
          createdAt: pin.pinnedAt,
          title: pin.message.albumImage == null
              ? pin.message.rawText
              : tr('Ảnh từ Album'),
          task: null,
          message: pin.message
        ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (pins.isEmpty) return const SizedBox.shrink();
    final expanded = _expanded;
    return Material(
      color: AppColors.paleGold,
      shape: const Border(bottom: BorderSide(color: AppColors.ink, width: 2)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (expanded)
            Expanded(
                child: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(tr('Đã ghim ({0})', [pins.length]),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w900)),
            ))
          else
            Expanded(child: _row(pins.first)),
          TextButton.icon(
            onPressed: () => setState(() => _expanded = !expanded),
            style: TextButton.styleFrom(foregroundColor: AppColors.ink),
            icon: Icon(
                expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 18),
            label:
                Text(expanded ? tr('Thu gọn') : tr('{0} ghim', [pins.length])),
          ),
        ]),
        if (expanded)
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: (MediaQuery.sizeOf(context).height -
                        MediaQuery.viewInsetsOf(context).bottom) *
                    .32),
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: ListView.separated(
                controller: _scroll,
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: pins.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, index) => _row(pins[index], details: true),
              ),
            ),
          ),
      ]),
    );
  }

  Future<void> _open(_Pin pin) async {
    if (_expanded) setState(() => _expanded = false);
    if (pin.message case final message?) {
      widget.onMessage(message);
      return;
    }
    final groupId = widget.groupId!;
    if (pin.task case final task?) {
      await openClassTask(context,
          owner: widget.owner, groupId: groupId, task: task);
    } else {
      await showGroupManagementSheetById(context,
          owner: widget.owner, groupId: groupId);
    }
    if (mounted) _reload();
  }

  String _progress(LearningGroupSystemTask task) {
    final due = photoHomeworkDate(task.dueAt);
    if (task.progressStatus == 'owner_view') {
      return tr('{0}/{1} đã xong · hạn {2}', [
        task.completedStudentCount,
        task.assignedStudentCount,
        due,
      ]);
    }
    if (task.progressStatus == 'completed') {
      return tr('Đã xong · hạn {0}', [due]);
    }
    if (task.progressStatus == 'sharing_off') {
      return tr('Mục tiêu {0} từ · hạn {1}', [task.targetWordCount, due]);
    }
    return tr('{0}/{1} từ · hạn {2}', [
      task.learnedWordCount,
      task.targetWordCount,
      due,
    ]);
  }

  Widget _row(_Pin pin, {bool details = false}) {
    final task = pin.task;
    final done = task?.progressStatus == 'completed' ||
        (task != null &&
            task.progressStatus == 'owner_view' &&
            task.assignedStudentCount > 0 &&
            task.assignedStudentCount == task.completedStudentCount);
    final teacher = task?.progressStatus == 'owner_view';
    return InkWell(
      key: task != null && task.isPhoto
          ? Key('photo-homework-banner-${task.id}')
          : null,
      onTap: () => _open(pin),
      onLongPress:
          pin.message == null ? null : () => widget.onMessage(pin.message!),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: done ? AppColors.mint : AppColors.yellow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.ink, width: 1.5),
                ),
                child: Icon(done ? Icons.check_rounded : Icons.push_pin_rounded,
                    semanticLabel: done ? tr('Đã hoàn thành') : null,
                    size: 17,
                    color: AppColors.ink),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (task == null)
                      Text(
                          pin.message == null
                              ? tr('Thông báo của giáo viên')
                              : tr('Tin nhắn đã ghim'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.orangeText,
                              fontSize: 11,
                              fontWeight: FontWeight.w900)),
                    Text(pin.title,
                        maxLines: !details ? 1 : null,
                        overflow: !details ? TextOverflow.ellipsis : null,
                        style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w900)),
                    if (task != null)
                      Text(_progress(task),
                          maxLines: !details ? 1 : null,
                          overflow: !details ? TextOverflow.ellipsis : null,
                          style: const TextStyle(
                              color: AppColors.mutedInk,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    if (details && task != null && task.isReview)
                      Text(task.reviewWords.join(', '),
                          style: const TextStyle(fontSize: 12)),
                    if (details && pin.message?.albumImage != null)
                      _PinPhoto(
                          owner: widget.owner, image: pin.message!.albumImage!),
                    if (details && teacher && task != null)
                      _PinStudents(owner: widget.owner, task: task),
                  ],
                ),
              ),
              if (details) const Icon(Icons.chevron_right_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinPhoto extends ConsumerWidget {
  const _PinPhoto({required this.owner, required this.image});
  final GroupOwner owner;
  final OperationalChatAlbumImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer =
        ChatOwner(projectRef: owner.projectRef, userId: owner.userId);
    final bytes =
        ref.watch(operationalChatAlbumImageBytesProvider((viewer, image)));
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: bytes.when(
          data: (data) => Image.memory(data,
              height: 84,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.broken_image_outlined)),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  }
}

class _PinStudents extends ConsumerWidget {
  const _PinStudents({required this.owner, required this.task});

  final GroupOwner owner;
  final LearningGroupSystemTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (owner: owner, taskId: task.id);
    final progress = ref.watch(groupTaskProgressProvider(key));
    return progress.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, __) => TextButton(
        onPressed: () => ref.invalidate(groupTaskProgressProvider(key)),
        child: Text(tr('Thử lại')),
      ),
      data: (learners) => Wrap(spacing: 10, runSpacing: 3, children: [
        for (final student in learners)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                student.isDone
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked,
                semanticLabel: student.isDone
                    ? tr('Đã hoàn thành')
                    : tr('Chưa hoàn thành'),
                key: ValueKey('pin-progress-${task.id}-${student.userId}'),
                color:
                    student.isDone ? AppColors.greenText : AppColors.mutedInk,
                size: 15),
            const SizedBox(width: 3),
            Flexible(
                child: Text(student.displayName,
                    style: const TextStyle(fontSize: 12))),
          ]),
      ]),
    );
  }
}
