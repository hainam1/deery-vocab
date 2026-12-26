import '../../../core/i18n/tr.dart';

/// What a person can ask a scan to look for. The names are sent to the server:
/// keep in step with `SCAN_TOPICS` of the function `gemini-vision-scan`.
enum ScanTopic {
  food({'food', 'fruit'}),
  fruit({'fruit', 'food'}),
  body({'body'}),
  clothes({'clothes'}),
  vehicle({'street'}),
  animals({'animals'}),
  nature({'nature'}),
  street({'street'});

  const ScanTopic(this.wordTopics);

  /// The topics that the words of such a scan have in the album.
  final Set<String> wordTopics;

  String get label => switch (this) {
        food => tr('Món ăn'),
        fruit => tr('Rau củ, trái cây'),
        body => tr('Cơ thể'),
        clothes => tr('Trang phục'),
        vehicle => tr('Xe cộ'),
        animals => tr('Con vật'),
        nature => tr('Thiên nhiên'),
        street => tr('Đường phố'),
      };
}
