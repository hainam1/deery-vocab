import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../data/feedback_repository.dart';
import 'settings_dialog.dart';

/// A bug report or an idea for the publisher. Returns true once it was sent.
/// The text stays in the box when sending fails, so nothing is typed twice.
class FeedbackDialog extends ConsumerStatefulWidget {
  const FeedbackDialog({super.key});

  @override
  ConsumerState<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends ConsumerState<FeedbackDialog> {
  final _message = TextEditingController();
  FeedbackKind _kind = FeedbackKind.bug;
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.characters.length < feedbackMinLength) {
      setState(() =>
          _error = tr('Hãy viết ít nhất {0} ký tự.', [feedbackMinLength]));
      return;
    }
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      await ref.read(sendFeedbackProvider)(_kind, message);
      if (mounted) Navigator.of(context).pop(true);
    } on FeedbackException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSending,
      child: SettingsDialog(
        title: tr('Góp ý và báo lỗi'),
        icon: Icons.mail_rounded,
        accentColor: AppColors.coral,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _KindButton(
                    key: const Key('feedback-kind-bug'),
                    icon: Icons.bug_report_rounded,
                    label: tr('Báo lỗi'),
                    selected: _kind == FeedbackKind.bug,
                    onTap: _isSending
                        ? null
                        : () => setState(() => _kind = FeedbackKind.bug),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KindButton(
                    key: const Key('feedback-kind-idea'),
                    icon: Icons.lightbulb_rounded,
                    label: tr('Góp ý'),
                    selected: _kind == FeedbackKind.idea,
                    onTap: _isSending
                        ? null
                        : () => setState(() => _kind = FeedbackKind.idea),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('feedback-message'),
              controller: _message,
              enabled: !_isSending,
              minLines: 4,
              maxLines: 8,
              maxLength: feedbackMaxLength,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: settingsInputDecoration(
                label: tr('Nội dung'),
                hint: _kind == FeedbackKind.bug
                    ? tr('Bạn đang làm gì thì gặp lỗi? Màn hình hiện ra sao?')
                    : tr('Bạn muốn app có thêm hoặc đổi điều gì?'),
              ).copyWith(
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintMaxLines: 3,
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr('Gửi kèm tên người dùng, email tài khoản và phiên bản app để nhà phát hành trả lời bạn.'),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          SettingsDialogAction(
            label: tr('Để sau'),
            surfaceColor: AppColors.softWhite,
            onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          ),
          SettingsDialogAction(
            actionKey: const Key('feedback-send'),
            label: _isSending ? tr('Đang gửi...') : tr('Gửi'),
            onPressed: _isSending ? null : _send,
          ),
        ],
      ),
    );
  }
}

class _KindButton extends StatelessWidget {
  const _KindButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(14));
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.yellow : AppColors.softWhite,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: AppColors.ink, width: selected ? 2.6 : 1.6),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: AppColors.ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
