import 'group_models.dart';
import 'group_teaching.dart';
import 'photo_homework.dart';

abstract interface class GroupsRemoteGateway {
  Stream<GroupRemoteSignal> get signals;
  Future<GroupCapabilities> getCapabilities();
  Future<List<LearningGroupSummary>> listGroups();
  Future<String> createGroup({
    required String title,
    required String description,
    required String requestId,
  });
  Future<String> requestJoin({
    required String inviteToken,
    required String requestId,
  });
  Future<List<LearningGroupMember>> listMembers(String groupId);
  Future<List<LearningGroupAnnouncement>> listAnnouncements(String groupId);
  Future<LearningGroupInviteStatus> getInviteStatus(String groupId);
  Future<List<LearningGroupModerationEvent>> listModerationEvents(
    String groupId, {
    int limit = 100,
  });
  Future<List<LearningGroupSystemTask>> listSystemTasks(String groupId);
  Future<bool> getVocabularySharing(String groupId);
  Future<void> setVocabularySharing({
    required String groupId,
    required bool enabled,
  });
  Future<String> createSystemTask({
    required String groupId,
    required String title,
    required int targetWordCount,
    required DateTime dueAt,
    required String requestId,
  });
  Future<void> closeSystemTask({
    required String groupId,
    required String taskId,
    required String requestId,
  });
  Future<List<LearningGroupStudentOverview>> listLearningOverview(
    String groupId,
  );
  Future<List<LearningGroupHardWord>> listHardWords(String groupId);
  Future<void> createReview({
    required String groupId,
    required String title,
    required String language,
    required List<String> words,
    required DateTime dueAt,
    required String requestId,
  });
  Future<void> createPhotoTask({
    required String groupId,
    required String title,
    required String topic,
    required int targetWordCount,
    required DateTime dueAt,
    required String requestId,
  });
  Future<PhotoHomework> getPhotoTask(String taskId);
  Future<void> markPhotoWord({
    required String taskId,
    required String studentUserId,
    required String wordKey,
    required bool counted,
  });

  /// How many students are still short and got a notice.
  Future<int> remindPhotoTask(String taskId);
  Future<void> setTaskDeadline({
    required String taskId,
    required DateTime dueAt,
  });
  Future<List<LearningGroupSharedVocabulary>> listStudentVocabulary({
    required String groupId,
    required String studentUserId,
    int limit = 200,
  });
  Future<void> respondJoin({
    required String groupId,
    required String studentUserId,
    required bool approve,
    required String requestId,
  });
  Future<void> setMemberMute({
    required String groupId,
    required String studentUserId,
    required bool muted,
    required String requestId,
  });
  Future<void> removeMember({
    required String groupId,
    required String studentUserId,
    required String requestId,
  });

  /// Lets in friends of the teacher and people who asked to join. Tells how
  /// many were not in the class yet.
  Future<int> addMembers({
    required String groupId,
    required List<String> userIds,
  });

  /// Takes homework, chat and results with it.
  Future<void> deleteGroup(String groupId);

  /// The students, the one who used the app last first.
  Future<List<LearningGroupActivity>> listActivity(String groupId);
  Future<List<LearningGroupTaskProgress>> getTaskProgress(String taskId);

  /// How many students have not finished and got a notice.
  Future<int> remindTask(String taskId);

  /// Those of [words] that have a card to learn from.
  Future<Set<String>> findWordsWithCard({
    required String language,
    required List<String> words,
  });

  /// The class that belongs to a chat group of friends. Without [create] null
  /// means that there is none yet.
  Future<String?> openClassOfChatGroup(
    String conversationId, {
    required bool create,
  });
  Future<void> updateGroup({
    required String groupId,
    required String title,
    required String description,
    required String requestId,
  });

  /// Leaves a class, or takes back a request that still waits.
  Future<void> leaveGroup({
    required String groupId,
    required String requestId,
  });
  Future<void> archiveGroup({
    required String groupId,
    required String requestId,
  });
  Future<void> restoreGroup({
    required String groupId,
    required String requestId,
  });
  Future<LearningGroupInviteSecret> rotateInvite({
    required String groupId,
    required DateTime expiresAt,
    required String requestId,
  });

  /// The code that works now; null when it cannot be read, like the ones older
  /// app versions made.
  Future<LearningGroupInviteSecret?> getInvite(String groupId);
  Future<void> revokeInvite({
    required String groupId,
    required String requestId,
  });
  Future<void> createAnnouncement({
    required String groupId,
    required String body,
    required String requestId,
  });
  Future<void> setAnnouncementPinned({
    required String groupId,
    required String announcementId,
    required bool pinned,
    required String requestId,
  });
  Future<void> deleteAnnouncement({
    required String groupId,
    required String announcementId,
    required String requestId,
  });
  Future<String> getGroupConversationId(String groupId);
  Future<void> dispose();
}

abstract interface class GroupsRepository {
  Stream<GroupRemoteSignal> get remoteSignals;
  Stream<List<LearningGroupSummary>> watchCached();
  Future<List<LearningGroupSummary>> readCached();
  Future<DateTime?> refreshedAt();
  Future<GroupCapabilities> getCapabilities();
  Future<void> refresh();
  Future<String> createGroup({
    required String title,
    required String description,
    required String requestId,
  });
  Future<String> requestJoin({
    required String inviteToken,
    required String requestId,
  });
  Future<List<LearningGroupMember>> listMembers(String groupId);
  Future<List<LearningGroupAnnouncement>> listAnnouncements(String groupId);
  Future<LearningGroupDetails> loadDetails(
    String groupId, {
    required bool includeManagement,
  });
  Future<List<LearningGroupSystemTask>> listSystemTasks(String groupId);
  Future<bool> getVocabularySharing(String groupId);
  Future<void> setVocabularySharing({
    required String groupId,
    required bool enabled,
  });
  Future<String> createSystemTask({
    required String groupId,
    required String title,
    required int targetWordCount,
    required DateTime dueAt,
    required String requestId,
  });
  Future<void> closeSystemTask({
    required String groupId,
    required String taskId,
    required String requestId,
  });
  Future<List<LearningGroupStudentOverview>> listLearningOverview(
    String groupId,
  );
  Future<List<LearningGroupHardWord>> listHardWords(String groupId);
  Future<void> createReview({
    required String groupId,
    required String title,
    required String language,
    required List<String> words,
    required DateTime dueAt,
    required String requestId,
  });
  Future<void> createPhotoTask({
    required String groupId,
    required String title,
    required String topic,
    required int targetWordCount,
    required DateTime dueAt,
    required String requestId,
  });
  Future<PhotoHomework> getPhotoTask(String taskId);
  Future<void> markPhotoWord({
    required String taskId,
    required String studentUserId,
    required String wordKey,
    required bool counted,
  });

  /// How many students are still short and got a notice.
  Future<int> remindPhotoTask(String taskId);
  Future<void> setTaskDeadline({
    required String taskId,
    required DateTime dueAt,
  });
  Future<List<LearningGroupSharedVocabulary>> listStudentVocabulary({
    required String groupId,
    required String studentUserId,
    int limit = 200,
  });
  Future<void> respondJoin({
    required String groupId,
    required String studentUserId,
    required bool approve,
    required String requestId,
  });
  Future<void> setMemberMute({
    required String groupId,
    required String studentUserId,
    required bool muted,
    required String requestId,
  });
  Future<void> removeMember({
    required String groupId,
    required String studentUserId,
    required String requestId,
  });

  /// Lets in friends of the teacher and people who asked to join. Tells how
  /// many were not in the class yet.
  Future<int> addMembers({
    required String groupId,
    required List<String> userIds,
  });

  /// Takes homework, chat and results with it.
  Future<void> deleteGroup(String groupId);

  /// The students, the one who used the app last first.
  Future<List<LearningGroupActivity>> listActivity(String groupId);
  Future<List<LearningGroupTaskProgress>> getTaskProgress(String taskId);

  /// How many students have not finished and got a notice.
  Future<int> remindTask(String taskId);

  /// Those of [words] that have a card to learn from.
  Future<Set<String>> findWordsWithCard({
    required String language,
    required List<String> words,
  });

  /// The class that belongs to a chat group of friends. Without [create] null
  /// means that there is none yet.
  Future<String?> openClassOfChatGroup(
    String conversationId, {
    required bool create,
  });
  Future<void> updateGroup({
    required String groupId,
    required String title,
    required String description,
    required String requestId,
  });

  /// Leaves a class, or takes back a request that still waits.
  Future<void> leaveGroup({
    required String groupId,
    required String requestId,
  });
  Future<void> archiveGroup({
    required String groupId,
    required String requestId,
  });
  Future<void> restoreGroup({
    required String groupId,
    required String requestId,
  });
  Future<LearningGroupInviteSecret> rotateInvite({
    required String groupId,
    required DateTime expiresAt,
    required String requestId,
  });

  /// The code that works now; null when it cannot be read, like the ones older
  /// app versions made.
  Future<LearningGroupInviteSecret?> getInvite(String groupId);
  Future<void> revokeInvite({
    required String groupId,
    required String requestId,
  });
  Future<void> createAnnouncement({
    required String groupId,
    required String body,
    required String requestId,
  });
  Future<void> setAnnouncementPinned({
    required String groupId,
    required String announcementId,
    required bool pinned,
    required String requestId,
  });
  Future<void> deleteAnnouncement({
    required String groupId,
    required String announcementId,
    required String requestId,
  });
  Future<String> getGroupConversationId(String groupId);
  Future<void> dispose();
}
