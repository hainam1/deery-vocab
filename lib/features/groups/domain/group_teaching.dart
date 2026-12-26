import 'group_models.dart';

/// When a student used the app last, for the teacher. The server tells whole
/// days, never a time.
final class LearningGroupActivity {
  const LearningGroupActivity({
    required this.userId,
    this.isOnline = false,
    this.isIdle = false,
    this.daysAgo,
  });

  factory LearningGroupActivity.fromRemote(Map<String, dynamic> row) {
    final presence = row['presence'];
    final days = row['days_ago'];
    if (!const [null, 'online', 'idle'].contains(presence) ||
        days is! int? ||
        days != null && days < 0) {
      throw const GroupDataException('Invalid activity response.');
    }
    return LearningGroupActivity(
      userId: requireGroupUuid(row['student_user_id'] as String, 'userId'),
      isOnline: presence == 'online',
      isIdle: presence == 'idle',
      daysAgo: days,
    );
  }

  final String userId;
  final bool isOnline;

  /// The app is open, but nobody touches it.
  final bool isIdle;

  /// Null: not seen since the app keeps count.
  final int? daysAgo;

  /// Not seen for [awayDays] or longer.
  bool get isAway => (daysAgo ?? awayDays) >= awayDays;

  static const awayDays = 7;
}

/// How far one student is with one piece of homework.
final class LearningGroupTaskProgress {
  const LearningGroupTaskProgress({
    required this.userId,
    required this.displayName,
    required this.learnedWordCount,
    required this.isDone,
  });

  factory LearningGroupTaskProgress.fromRemote(Map<String, dynamic> row) {
    final words = row['learned_word_count'];
    final done = row['is_done'];
    if (words is! int? || done is! bool) {
      throw const GroupDataException('Invalid task progress response.');
    }
    return LearningGroupTaskProgress(
      userId: requireGroupUuid(row['student_user_id'] as String, 'userId'),
      displayName: (row['display_name'] as String).trim(),
      learnedWordCount: words,
      isDone: done,
    );
  }

  final String userId;
  final String displayName;

  /// Null: the student does not share learning results with the teacher.
  final int? learnedWordCount;
  final bool isDone;
}
