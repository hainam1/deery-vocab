import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';

/// Asks before something that cannot be undone with one tap.
Future<bool> confirmGroupAction(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('Hủy')),
          ),
          FilledButton(
            key: const Key('group-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Asks before something that can never be undone: the button works only after
/// a tick.
Future<bool> confirmGroupDeletion(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
}) async {
  var understood = false;
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (_, setState) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(text),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    key: const Key('group-delete-understood'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: understood,
                    title: Text(tr('Tôi hiểu là không khôi phục được.')),
                    onChanged: (value) =>
                        setState(() => understood = value ?? false),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(tr('Hủy')),
              ),
              FilledButton(
                key: const Key('group-delete-confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.redText,
                  foregroundColor: Colors.white,
                ),
                onPressed: understood
                    ? () => Navigator.of(dialogContext).pop(true)
                    : null,
                child: Text(action),
              ),
            ],
          ),
        ),
      ) ??
      false;
}

typedef GroupText = ({String title, String description});

/// The name and description of a new class, or of one that is being changed.
Future<GroupText?> askGroupText(
  BuildContext context, {
  required String heading,
  required String action,
  String? note,
  GroupText initial = (title: '', description: ''),
}) =>
    showDialog<GroupText>(
      context: context,
      builder: (_) => _GroupTextDialog(
        heading: heading,
        action: action,
        note: note,
        initial: initial,
      ),
    );

class _GroupTextDialog extends StatefulWidget {
  const _GroupTextDialog({
    required this.heading,
    required this.action,
    required this.note,
    required this.initial,
  });

  final String heading;
  final String action;
  final String? note;
  final GroupText initial;

  @override
  State<_GroupTextDialog> createState() => _GroupTextDialogState();
}

class _GroupTextDialogState extends State<_GroupTextDialog> {
  late final _title = TextEditingController(text: widget.initial.title);
  late final _description =
      TextEditingController(text: widget.initial.description);
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = tr('Nhập tên lớp.'));
      return;
    }
    Navigator.of(context)
        .pop((title: title, description: _description.text.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.heading),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.note case final note?) ...[
                Text(note),
                const SizedBox(height: 8),
              ],
              TextField(
                key: const Key('group-title-input'),
                controller: _title,
                maxLength: 80,
                autofocus: true,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  labelText: tr('Tên lớp'),
                  errorText: _error,
                ),
              ),
              TextField(
                key: const Key('group-description-input'),
                controller: _description,
                maxLength: 500,
                maxLines: 3,
                decoration:
                    InputDecoration(labelText: tr('Mô tả (không bắt buộc)')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('Hủy')),
          ),
          FilledButton(
            key: const Key('group-create-submit'),
            onPressed: _submit,
            child: Text(widget.action),
          ),
        ],
      );
}
