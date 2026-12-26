import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/word_audio/word_audio_service.dart';
import 'top_notification.dart';

/// A small loudspeaker that reads one word aloud.
class WordAudioButton extends ConsumerStatefulWidget {
  const WordAudioButton({
    super.key,
    required this.word,
    required this.languageCode,
  });

  final String word;
  final String languageCode;

  @override
  ConsumerState<WordAudioButton> createState() => _WordAudioButtonState();
}

class _WordAudioButtonState extends ConsumerState<WordAudioButton> {
  bool _loading = false;

  Future<void> _speak() async {
    setState(() => _loading = true);
    try {
      await ref
          .read(wordAudioProvider)
          .speak(widget.word, languageCode: widget.languageCode);
    } catch (_) {
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(
            content: Text(
              tr('Chưa đọc được từ này. Hãy kiểm tra mạng rồi thử lại.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr('Nghe từ {0}', [widget.word]),
        onPressed: _loading ? null : _speak,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.yellow,
          disabledBackgroundColor: AppColors.yellow,
          foregroundColor: AppColors.ink,
          disabledForegroundColor: AppColors.mutedInk,
          side: const BorderSide(color: AppColors.ink, width: 2),
          fixedSize: const Size.square(44),
        ),
        icon: const Icon(Icons.volume_up_rounded, size: 22),
      );
}
