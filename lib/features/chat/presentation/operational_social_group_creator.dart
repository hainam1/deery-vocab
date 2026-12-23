import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../domain/operational_chat.dart';
import 'operational_chat_provider.dart';
import '../../../core/i18n/tr.dart';

Future<ChatConversation?> showOperationalSocialGroupCreator(
  BuildContext context, {
  required ChatOwner owner,
}) =>
    showDialog<ChatConversation>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _SocialGroupCreator(owner: owner),
    );

class _SocialGroupCreator extends ConsumerStatefulWidget {
  const _SocialGroupCreator({required this.owner});
  final ChatOwner owner;

  @override
  ConsumerState<_SocialGroupCreator> createState() =>
      _SocialGroupCreatorState();
}

class _SocialGroupCreatorState extends ConsumerState<_SocialGroupCreator> {
  final _title = TextEditingController();
  final _search = TextEditingController();
  final _selected = <String>{};
  bool _creating = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_creating ||
        _selected.isEmpty ||
        _selected.length > 19 ||
        ref.read(operationalChatOwnerProvider) != widget.owner) {
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty || title.runes.length > 80) {
      setState(() => _error = tr('Tên nhóm cần từ 1 đến 80 ký tự.'));
      return;
    }
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final runtime =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (runtime == null) throw StateError('Chat unavailable.');
      final conversation = await runtime.createSocialChatGroup(
        title: title,
        memberIds: _selected.toList()..sort(),
      );
      if (!mounted || ref.read(operationalChatOwnerProvider) != widget.owner) {
        return;
      }
      Navigator.of(context).pop(conversation);
    } catch (_) {
      if (mounted) {
        setState(() => _error = tr(
            'Chưa tạo được nhóm. Cần mạng và chỉ được chọn bạn bè đã chấp nhận.'));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  String? _getDisabledReason({
    required bool hasSource,
    required bool hasRuntime,
    required String titleTrimmed,
    required int titleRuneCount,
  }) {
    if (_creating) return tr('Đang tạo nhóm...');
    if (!hasSource) return tr('Cần cấu hình ngôn ngữ trong Cài đặt.');
    if (titleTrimmed.isEmpty) return tr('Nhập tên nhóm để tiếp tục.');
    if (titleRuneCount > 80) return tr('Tên nhóm quá dài (tối đa 80 ký tự).');
    if (_selected.isEmpty) return tr('Chọn ít nhất 1 bạn bè để lập nhóm.');
    if (_selected.length > 19) return tr('Một nhóm có tối đa 20 thành viên.');
    if (!hasRuntime) return tr('Đang kết nối dịch vụ chat...');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(operationalChatOwnerProvider) != widget.owner) {
      return AlertDialog(
        content: Text(tr('Phiên đăng nhập đã thay đổi. Hãy đóng cửa sổ này.')),
      );
    }

    final runtime = ref.watch(operationalChatCoordinatorProvider);
    final source =
        ref.watch(operationalChatSourceProvider(widget.owner)).asData?.value;
    final profiles = ref
            .watch(operationalChatPeerProfilesProvider(widget.owner))
            .asData
            ?.value ??
        const <ChatPeerProfile>[];
    final profileById = {for (final profile in profiles) profile.id: profile};

    final titleTrimmed = _title.text.trim();
    final titleRunes = _title.text.runes.length;
    final hasSource = source != null;
    final hasRuntime = runtime.asData?.value != null;

    final disabledReason = _getDisabledReason(
      hasSource: hasSource,
      hasRuntime: hasRuntime,
      titleTrimmed: titleTrimmed,
      titleRuneCount: titleRunes,
    );

    final canCreate = disabledReason == null;

    final mediaQuery = MediaQuery.of(context);
    final dialogHeight = mediaQuery.size.height * 0.82;
    final dialogWidth =
        mediaQuery.size.width > 500 ? 460.0 : mediaQuery.size.width * 0.92;

    return AlertDialog(
      backgroundColor: AppColors.softWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFF3E322E), width: 2.5),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF3E322E), width: 1.5),
            ),
            child: const Icon(Icons.group_add_outlined,
                color: AppColors.ink, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr('Tạo nhóm chat mới'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Group title input
            TextField(
              key: const Key('social-group-title'),
              controller: _title,
              maxLength: 80,
              enabled: !_creating,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('Tên nhóm'),
                hintText: tr('Ví dụ: Nhóm học từ vựng cuối tuần'),
                counterText: '${_title.text.runes.length}/80',
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF3E322E), width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF3E322E), width: 2),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Selected friends chip row (if any selected)
            if (_selected.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tr('Đã chọn {0}/19 bạn bè', [_selected.length]),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    tr('Tối đa 20 gồm bạn'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF7A6B63),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: _selected.map((id) {
                    final profile = profileById[id];
                    final name = profile?.label ?? _peer(id);
                    return Container(
                      margin: const EdgeInsets.only(right: 6),
                      child: InputChip(
                        avatar: CircleAvatar(
                          backgroundColor: AppColors.yellow,
                          child: Text(
                            name.characters.first.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        label: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        onDeleted: _creating
                            ? null
                            : () => setState(() => _selected.remove(id)),
                        deleteIconColor: AppColors.ink,
                        backgroundColor: AppColors.paleGold,
                        side: const BorderSide(
                            color: Color(0xFF3E322E), width: 1.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Search friends bar
            TextField(
              controller: _search,
              enabled: !_creating,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: tr('Tìm kiếm bạn bè...'),
                prefixIcon: const Icon(Icons.search_rounded,
                    color: Color(0xFF7A6B63), size: 20),
                suffixIcon: _search.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () => setState(() => _search.clear()),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF3E322E), width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Error display
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE6DE),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: const Color(0xFFD32F2F), width: 1.2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: Color(0xFFD32F2F), size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Color(0xFFD32F2F),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            if (_creating)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                  child: LinearProgressIndicator(
                    backgroundColor: AppColors.paleGold,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.mint),
                  ),
                ),
              ),

            // Friends list
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: const Color(0xFF3E322E), width: 1.5),
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  clipBehavior: Clip.antiAlias,
                  child: ref
                      .watch(operationalChatFriendsProvider(widget.owner))
                      .when(
                        skipLoadingOnRefresh: false,
                        skipLoadingOnReload: false,
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (_, stack) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.wifi_off_rounded,
                                    size: 32, color: Color(0xFF7A6B63)),
                                const SizedBox(height: 6),
                                Text(
                                  tr('Không tải được danh sách bạn bè.'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13),
                                ),
                                const SizedBox(height: 8),
                                FilledButton.tonal(
                                  onPressed: () => ref.invalidate(
                                      operationalChatFriendsProvider(
                                          widget.owner)),
                                  child: Text(tr('Thử lại')),
                                ),
                              ],
                            ),
                          ),
                        ),
                        data: (ids) {
                          if (ids.isEmpty) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  tr('Chưa có bạn đã chấp nhận.'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF7A6B63),
                                  ),
                                ),
                              ),
                            );
                          }

                          // Filter by search query
                          final query = _search.text.trim().toLowerCase();
                          final filteredIds = ids.where((id) {
                            if (query.isEmpty) return true;
                            final profile = profileById[id];
                            final label =
                                (profile?.label ?? _peer(id)).toLowerCase();
                            final username =
                                (profile?.username ?? '').toLowerCase();
                            return label.contains(query) ||
                                username.contains(query);
                          }).toList();

                          if (filteredIds.isEmpty) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  tr('Không tìm thấy bạn bè phù hợp.'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF7A6B63),
                                  ),
                                ),
                              ),
                            );
                          }

                          return ListView.separated(
                            itemCount: filteredIds.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              thickness: 1,
                              color: Color(0xFFF3EFE6),
                            ),
                            itemBuilder: (context, index) {
                              final id = filteredIds[index];
                              final selected = _selected.contains(id);
                              final profile = profileById[id];
                              final label = profile?.label ?? _peer(id);

                              return CheckboxListTile(
                                key: ValueKey('social-group-member-$id'),
                                value: selected,
                                activeColor: AppColors.duoGreen,
                                checkColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 2),
                                secondary: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: const Color(0xFF3E322E),
                                        width: 1.2),
                                    color: AppColors.paleGold,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: (profile?.avatarUrl
                                              .trim()
                                              .isNotEmpty ??
                                          false)
                                      ? Image.network(
                                          profile!.avatarUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Center(
                                            child: Text(
                                              label.characters.first
                                                  .toUpperCase(),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Text(
                                            label.characters.first
                                                .toUpperCase(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                ),
                                title: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: AppColors.ink,
                                  ),
                                ),
                                subtitle:
                                    profile?.username.trim().isNotEmpty == true
                                        ? Text(
                                            '@${profile!.username}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.mutedInk,
                                            ),
                                          )
                                        : null,
                                onChanged: !_creating
                                    ? (checked) {
                                        setState(() {
                                          _error = null;
                                          if (checked == true) {
                                            if (_selected.length < 19) {
                                              _selected.add(id);
                                            } else {
                                              _error = tr(
                                                  'Một nhóm có tối đa 20 thành viên.');
                                            }
                                          } else {
                                            _selected.remove(id);
                                          }
                                        });
                                      }
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: disabledReason != null && !_creating
                  ? Text(
                      disabledReason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7A6B63),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _creating ? null : () => Navigator.of(context).pop(),
              child: Text(tr('Đóng'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: const Key('social-group-create'),
              onPressed: canCreate ? _create : null,
              icon: const Icon(Icons.group_add_outlined, size: 20),
              label: Text(
                tr('Tạo nhóm'),
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mint,
                foregroundColor: AppColors.ink,
                disabledBackgroundColor: const Color(0xFFE2DDD3),
                disabledForegroundColor: const Color(0xFF999083),
                side: const BorderSide(color: Color(0xFF3E322E), width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

String _peer(String id) => tr('Bạn · {0}', [id.substring(id.length - 8)]);
