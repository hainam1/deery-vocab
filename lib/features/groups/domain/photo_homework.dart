import '../../../core/i18n/tr.dart';
import 'group_models.dart';

/// The topics a teacher can choose from. The server holds the words of each
/// (`private.photo_topic_words`); in a free one every word counts.
const photoTopics = [
  'kitchen',
  'food',
  'fruit',
  'school',
  'living',
  'bedroom',
  'bathroom',
  'clothes',
  'electronics',
  'street',
  'animals',
  'nature',
  'sport',
  'tools',
  'body',
  'free',
];

String photoTopicLabel(String topic) => switch (topic) {
      'kitchen' => tr('Nhà bếp'),
      'food' => tr('Đồ ăn, đồ uống'),
      'fruit' => tr('Rau củ, trái cây'),
      'school' => tr('Đồ dùng học tập'),
      'living' => tr('Phòng khách'),
      'bedroom' => tr('Phòng ngủ'),
      'bathroom' => tr('Phòng tắm'),
      'clothes' => tr('Quần áo, phụ kiện'),
      'electronics' => tr('Đồ điện tử'),
      'street' => tr('Đường phố, xe cộ'),
      'animals' => tr('Con vật'),
      'nature' => tr('Cây cối, thiên nhiên'),
      'sport' => tr('Thể thao, đồ chơi'),
      'tools' => tr('Dụng cụ, dọn dẹp'),
      'body' => tr('Cơ thể'),
      'free' => tr('Tự do, từ nào cũng tính'),
      _ => topic,
    };

/// A homework done by sending photos in the class chat, with what each student
/// has sent so far. A student gets only the own row.
final class PhotoHomework {
  PhotoHomework({
    required String id,
    required this.topic,
    required this.targetWordCount,
    required DateTime dueAt,
    required this.isOpen,
    required this.isOwner,
    required this.students,
  })  : id = requireGroupUuid(id, 'id'),
        dueAt = dueAt.toUtc() {
    if (topic.isEmpty || targetWordCount < 1) {
      throw const GroupDataException('Invalid photo homework.');
    }
  }

  factory PhotoHomework.fromRemote(Map<String, dynamic> row) => PhotoHomework(
        id: row['task_id'] as String,
        topic: row['topic'] as String,
        targetWordCount: row['target_word_count'] as int,
        dueAt: DateTime.parse(row['due_at'] as String),
        isOpen: row['open'] as bool,
        isOwner: row['is_owner'] as bool,
        students: [
          for (final student in row['students'] as List)
            PhotoHomeworkStudent.fromRemote(student as Map<String, dynamic>),
        ],
      );

  final String id;
  final String topic;
  final int targetWordCount;
  final DateTime dueAt;

  /// Photos still count.
  final bool isOpen;
  final bool isOwner;
  final List<PhotoHomeworkStudent> students;

  bool isDone(PhotoHomeworkStudent student) =>
      student.wordCount >= targetWordCount;
  int missing(PhotoHomeworkStudent student) =>
      isDone(student) ? 0 : targetWordCount - student.wordCount;

  /// Who is short comes first, the furthest behind at the top.
  List<PhotoHomeworkStudent> get byNeed => [...students]..sort((a, b) {
      if (isDone(a) != isDone(b)) return isDone(a) ? 1 : -1;
      final words = a.wordCount.compareTo(b.wordCount);
      return words != 0 ? words : a.displayName.compareTo(b.displayName);
    });
}

final class PhotoHomeworkStudent {
  PhotoHomeworkStudent({
    required String userId,
    required this.displayName,
    required this.wordCount,
    required this.words,
  }) : userId = requireGroupUuid(userId, 'userId');

  factory PhotoHomeworkStudent.fromRemote(Map<String, dynamic> row) =>
      PhotoHomeworkStudent(
        userId: row['user_id'] as String,
        displayName: row['display_name'] as String,
        wordCount: row['word_count'] as int,
        words: [
          for (final word in row['words'] as List)
            PhotoHomeworkWord.fromRemote(word as Map<String, dynamic>),
        ],
      );

  final String userId;
  final String displayName;
  final int wordCount;
  final List<PhotoHomeworkWord> words;
}

final class PhotoHomeworkWord {
  const PhotoHomeworkWord({
    required this.key,
    required this.word,
    required this.meaning,
    required this.counted,
  });

  factory PhotoHomeworkWord.fromRemote(Map<String, dynamic> row) =>
      PhotoHomeworkWord(
        key: row['key'] as String,
        word: row['word'] as String,
        meaning: row['meaning'] as String,
        counted: row['counted'] as bool,
      );

  /// What the server calls this word when the teacher decides about it.
  final String key;
  final String word;
  final String meaning;
  final bool counted;
}
