import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/tr.dart';
import '../domain/group_models.dart';
import '../domain/group_teaching.dart';
import '../domain/groups_repository.dart';
import 'groups_provider.dart';

/// Who used the app last, for the teacher of the class.
final groupActivityProvider = FutureProvider.autoDispose
    .family<List<LearningGroupActivity>, ({GroupOwner owner, String groupId})>(
        (ref, key) async {
  final repository =
      await ref.watch(groupsRepositoryProvider(key.owner).future);
  return repository == null
      ? const []
      : await repository.listActivity(key.groupId);
});

/// Who is done with one piece of homework, for the teacher of the class.
final groupTaskProgressProvider = FutureProvider.autoDispose.family<
    List<LearningGroupTaskProgress>,
    ({GroupOwner owner, String taskId})>((ref, key) async {
  final repository =
      await ref.watch(groupsRepositoryProvider(key.owner).future);
  if (repository == null) {
    throw GroupException(
      GroupFailureKind.unavailable,
      tr('Chưa kết nối được dịch vụ lớp học.'),
    );
  }
  return repository.getTaskProgress(key.taskId);
});

/// Runs [action] with the repository of [owner] held open until it is done:
/// outside the class screens nothing else keeps it.
Future<T> withGroupsRepository<T>(
  WidgetRef ref,
  GroupOwner owner,
  Future<T> Function(GroupsRepository repository) action,
) async {
  final hold = ref.listenManual(groupsRepositoryProvider(owner), (_, __) {});
  try {
    final repository = await ref.read(groupsRepositoryProvider(owner).future);
    if (repository == null) {
      throw GroupException(
        GroupFailureKind.unavailable,
        tr('Chưa kết nối được dịch vụ lớp học.'),
      );
    }
    return await action(repository);
  } finally {
    hold.close();
  }
}
