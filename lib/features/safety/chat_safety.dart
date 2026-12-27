import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';
import '../../core/i18n/tr.dart';
import '../settings/presentation/widgets/device_notification_tiles.dart';
import '../settings/presentation/widgets/settings_toggle.dart';

/// Blocking, reporting and the direct message switch. The server enforces all
/// of them; this only asks for them.
class ChatSafetyGateway {
  const ChatSafetyGateway();

  Future<Object?> _call(String name, [Map<String, Object?>? params]) =>
      SupabaseService.client
          .rpc(name, params: params)
          .timeout(const Duration(seconds: 10));

  Future<({bool directMessages, List<({String id, String name})> blocked})>
      load() async {
    final json = (await _call('get_chat_safety'))! as Map;
    return (
      directMessages: json['direct_messages'] == true,
      blocked: [
        for (final line in json['blocked'] as List)
          (id: '${line['id']}', name: '${line['name']}'),
      ],
    );
  }

  Future<void> setDirectMessages(bool on) =>
      _call('set_direct_messages', {'p_on': on});

  Future<void> setBlocked(String userId, bool blocked) =>
      _call('set_user_block', {'p_user': userId, 'p_blocked': blocked});

  Future<void> report(String reason, {String? userId, String? messageId}) =>
      _call('report_chat', {
        'p_reason': reason,
        'p_user': userId,
        'p_message': messageId,
      });

  /// False when the word filter would refuse [text]. True when it cannot be
  /// asked: the server checks again when the message arrives.
  Future<bool> textAllowed(String text) async {
    try {
      final allowed = await SupabaseService.client.rpc('chat_text_allowed',
          params: {'p_text': text}).timeout(const Duration(seconds: 2));
      return allowed != false;
    } catch (_) {
      return true;
    }
  }
}

final chatSafetyProvider =
    Provider<ChatSafetyGateway>((ref) => const ChatSafetyGateway());

void _notice(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(text)));
}

/// Asks for a reason, then sends the report of a message or of an account.
Future<void> reportChat(
  BuildContext context,
  ChatSafetyGateway gateway, {
  String? userId,
  String? messageId,
}) async {
  final reason = await showDialog<String>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: Text(tr('Vì sao bạn báo cáo?')),
      children: [
        for (final (value, label) in [
          ('harassment', tr('Quấy rối hoặc xúc phạm')),
          ('sexual', tr('Nội dung khiêu dâm')),
          ('spam', tr('Quảng cáo hoặc lừa đảo')),
          ('other', tr('Lý do khác')),
        ])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(label),
            ),
          ),
      ],
    ),
  );
  if (reason == null) return;
  try {
    await gateway.report(reason, userId: userId, messageId: messageId);
    if (context.mounted) {
      _notice(context, tr('Đã gửi báo cáo cho quản trị viên.'));
    }
  } catch (_) {
    if (context.mounted) {
      _notice(context, tr('Chưa gửi được báo cáo. Thử lại nhé.'));
    }
  }
}

/// True when the person confirmed and the server blocked the account.
Future<bool> blockUser(
  BuildContext context,
  ChatSafetyGateway gateway,
  String userId,
) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(tr('Chặn người này?')),
      content: Text(tr(
          'Hai bạn sẽ không còn là bạn bè và không nhắn được cho nhau. Bạn có thể bỏ chặn trong Cài đặt.')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(tr('Hủy')),
        ),
        FilledButton(
          key: const Key('confirm-block'),
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(tr('Chặn')),
        ),
      ],
    ),
  );
  if (sure != true) return false;
  try {
    await gateway.setBlocked(userId, true);
    if (context.mounted) _notice(context, tr('Đã chặn.'));
    return true;
  } catch (_) {
    if (context.mounted) _notice(context, tr('Chưa chặn được. Thử lại nhé.'));
    return false;
  }
}

/// The switch for direct messages and the list of blocked accounts. Shows
/// nothing while signed out or when the server cannot be reached.
/// Rows for the settings card: the message switch and the blocked people.
class ChatSafetySettings extends ConsumerStatefulWidget {
  const ChatSafetySettings({super.key, required this.iconBadge});

  final SettingsIconBadgeBuilder iconBadge;

  @override
  ConsumerState<ChatSafetySettings> createState() => _ChatSafetySettingsState();
}

class _ChatSafetySettingsState extends ConsumerState<ChatSafetySettings> {
  bool? _directMessages;
  List<({String id, String name})> _blocked = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final safety = await ref.read(chatSafetyProvider).load();
      if (!mounted) return;
      setState(() {
        _directMessages = safety.directMessages;
        _blocked = safety.blocked;
      });
    } catch (error) {
      debugPrint('Chat safety settings unavailable: $error');
    }
  }

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (_) {
      if (mounted) _notice(context, tr('Chưa lưu được. Thử lại nhé.'));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final on = _directMessages;
    if (on == null) return const SizedBox.shrink();
    final gateway = ref.read(chatSafetyProvider);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            leading: widget.iconBadge(
              icon: Icons.chat_bubble_outline_rounded,
              color: AppColors.mint,
            ),
            title: Text(tr('Nhận tin nhắn riêng'), style: _titleStyle),
            subtitle: Text(
              tr('Tắt thì bạn không gửi và không nhận được tin nhắn riêng.'),
              style: _subtitleStyle,
            ),
            trailing: SettingsToggle(
              key: const Key('direct-messages-switch'),
              value: on,
              semanticLabel: tr('Nhận tin nhắn riêng'),
              onChanged: (value) =>
                  _change(() => gateway.setDirectMessages(value)),
            ),
          ),
          for (final person in _blocked)
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
              leading: widget.iconBadge(
                icon: Icons.block_rounded,
                color: AppColors.coral,
              ),
              title: Text(person.name, style: _titleStyle),
              trailing: TextButton(
                onPressed: () =>
                    _change(() => gateway.setBlocked(person.id, false)),
                child: Text(tr('Bỏ chặn')),
              ),
            ),
          const Divider(height: 1, indent: 56, color: Color(0x241A1A1A)),
        ],
      ),
    );
  }
}

const _titleStyle = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w900,
  color: AppColors.ink,
);

const _subtitleStyle = TextStyle(
  fontSize: 13.5,
  fontWeight: FontWeight.w700,
  color: AppColors.mutedInk,
);
