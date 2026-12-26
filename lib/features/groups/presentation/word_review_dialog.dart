import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../shared/widgets/ink_select.dart';
import '../domain/group_models.dart';
import 'homework_deadline.dart';

typedef WordReview = ({
  String title,
  String language,
  List<String> words,
  DateTime dueAt,
});

/// The words a teacher typed or pasted, each once.
List<String> splitReviewWords(String text) {
  final words = <String, String>{};
  for (final part in text.split(RegExp(r'[,;\n、，；]'))) {
    final word = part.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (word.isNotEmpty) words.putIfAbsent(word.toLowerCase(), () => word);
  }
  return words.values.toList();
}

/// Homework from the teacher's own words. [withCard] tells which words have a
/// card, so nobody gets a review that cannot be opened.
Future<WordReview?> askWordReview(
  BuildContext context, {
  required Future<Set<String>> Function(String language, List<String> words)
      withCard,
}) =>
    showDialog<WordReview>(
      context: context,
      builder: (_) => _WordReviewDialog(withCard: withCard),
    );

class _WordReviewDialog extends StatefulWidget {
  const _WordReviewDialog({required this.withCard});

  final Future<Set<String>> Function(String language, List<String> words)
      withCard;

  @override
  State<_WordReviewDialog> createState() => _WordReviewDialogState();
}

class _WordReviewDialogState extends State<_WordReviewDialog> {
  static const _maxWords = 10;
  static const _languages = [
    'en', 'vi', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru', //
  ];

  final _title = TextEditingController(text: tr('Ôn từ trong bài'));
  final _words = TextEditingController();
  var _language = 'en';
  var _dueAt = homeworkDeadlineIn(3);
  bool _checking = false;
  String? _titleError;
  String? _wordsError;

  @override
  void dispose() {
    _title.dispose();
    _words.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    final words = splitReviewWords(_words.text);
    setState(() {
      _titleError = title.isEmpty ? tr('Nhập tên bài.') : null;
      _wordsError = words.isEmpty
          ? tr('Nhập ít nhất một từ.')
          : words.length > _maxWords
              ? tr('Mỗi bài có tối đa {0} từ. Bạn đang nhập {1} từ.',
                  [_maxWords, words.length])
              : null;
    });
    if (_titleError != null || _wordsError != null) return;
    setState(() => _checking = true);
    String? error;
    try {
      final known = await widget.withCard(_language, words);
      final missing = [
        for (final word in words)
          if (!known.contains(word)) word,
      ];
      if (missing.isNotEmpty) {
        error = tr('Chưa có thẻ ôn cho: {0}. Hãy bỏ hoặc sửa lại.',
            [missing.join(', ')]);
      }
    } on GroupException catch (failure) {
      error = failure.message;
    } catch (_) {
      error = tr('Chưa kết nối được dịch vụ lớp học.');
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _checking = false;
        _wordsError = error;
      });
      return;
    }
    Navigator.of(context).pop((
      title: title,
      language: _language,
      words: words,
      dueAt: _dueAt,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Ôn từ bạn chọn')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('word-review-title'),
                controller: _title,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: tr('Tên bài'),
                  errorText: _titleError,
                ),
              ),
              const SizedBox(height: 8),
              InkSelectField<String>(
                fieldKey: const Key('word-review-language'),
                label: tr('Ngôn ngữ của từ'),
                value: _language,
                options: languageOptions(_languages),
                onChanged: (value) => setState(() => _language = value),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('word-review-words'),
                controller: _words,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: tr('Các từ cần ôn'),
                  hintText: 'apple, chair, window',
                  helperText: tr(
                      'Tối đa 10 từ, cách nhau bằng dấu phẩy hoặc xuống dòng.'),
                  helperMaxLines: 2,
                  errorText: _wordsError,
                  errorMaxLines: 4,
                ),
              ),
              const SizedBox(height: 12),
              HomeworkDeadlineField(
                initial: _dueAt,
                onChanged: (value) => _dueAt = value,
              ),
              if (_checking) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(color: AppColors.duoGreen),
              ],
            ],
          ),
        ),
        actions: [
          SizedBox(
            height: 48,
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr('Hủy')),
            ),
          ),
          SizedBox(
            height: 48,
            child: FilledButton(
              key: const Key('word-review-submit'),
              onPressed: _checking ? null : _submit,
              child: Text(tr('Giao cho cả lớp')),
            ),
          ),
        ],
      );
}
