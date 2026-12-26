import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/services/server_error_message.dart';
import '../../shared/widgets/app_user_avatar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/popup_page.dart';
import '../../shared/widgets/sticker_button.dart';
import '../../shared/widgets/top_notification.dart';
import '../ai_scan/data/services/scan_image_picker.dart';
import '../ai_scan/data/services/scan_image_compressor.dart';
import '../ai_scan/presentation/providers/scan_provider.dart';
import '../ai_scan/presentation/widgets/camera_capture_view.dart';
import '../chat/domain/operational_chat.dart';
import '../chat/presentation/operational_chat_album_image_picker.dart';
import 'daily_hunt.dart';

const _titleStyle = TextStyle(
  color: AppColors.ink,
  fontSize: 18,
  fontWeight: FontWeight.w900,
);
const _bodyStyle = TextStyle(
  color: AppColors.ink,
  fontSize: 15,
  fontWeight: FontWeight.w700,
);

/// Everybody looks for the same thing; friends' photos open after your own.
class DailyHuntScreen extends ConsumerStatefulWidget {
  const DailyHuntScreen({super.key});

  @override
  ConsumerState<DailyHuntScreen> createState() => _DailyHuntScreenState();
}

class _DailyHuntScreenState extends ConsumerState<DailyHuntScreen> {
  final _word = TextEditingController();
  final _meaning = TextEditingController();
  bool _yesterday = false;
  bool _busy = false;
  Uint8List? _photo;
  List<OperationalChatImageLabel> _labels = const [];

  @override
  void dispose() {
    _word.dispose();
    _meaning.dispose();
    super.dispose();
  }

  DailyHuntController get _controller =>
      ref.read(dailyHuntProvider(_yesterday).notifier);

  Future<bool> _run(Future<void> Function() action, {String? done}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    String message;
    var worked = false;
    try {
      await action();
      worked = true;
      message = done ?? '';
    } on ScanImagePickerException catch (error) {
      message = error.message;
    } on ScanImagePreparationException catch (error) {
      message = error.message;
    } catch (error) {
      message = serverErrorMessage(error);
    }
    if (!mounted) return worked;
    setState(() => _busy = false);
    if (message.isNotEmpty) {
      showTopNotification(context, SnackBar(content: Text(message)));
    }
    return worked;
  }

  Future<void> _takePhoto() => _run(() async {
        final Uint8List? bytes;
        if (kIsWeb) {
          final image =
              await Navigator.of(context, rootNavigator: true).push<XFile>(
            MaterialPageRoute(
              fullscreenDialog: true,
              builder: (_) => const CameraCaptureView(),
            ),
          );
          bytes = await image?.readAsBytes();
        } else {
          final picked = await ref
              .read(scanImagePickerProvider)
              .pick(ScanImageSource.camera);
          bytes = picked?.bytes;
        }
        if (bytes != null) await _use(bytes);
      });

  Future<void> _chooseFromAlbum() => _run(() async {
        final selection = await showChatAlbumImagePicker(context);
        if (selection == null) return;
        await _use(selection.previewBytes, labels: selection.labels);
      });

  /// Compressing also drops where and when the photo was taken.
  Future<void> _use(
    Uint8List bytes, {
    List<OperationalChatImageLabel> labels = const [],
  }) async {
    final photo = await ref.read(scanImageCompressorProvider).compress(bytes);
    if (!mounted) return;
    setState(() {
      _photo = photo;
      _labels = labels;
      if (labels.isNotEmpty) {
        _word.text = labels.first.word;
        _meaning.text = labels.first.meaning;
      }
    });
  }

  Future<void> _post() async {
    final posted = await _run(
      () => _controller.post(
        _photo!,
        _word.text.trim(),
        _meaning.text.trim().isEmpty ? null : _meaning.text.trim(),
      ),
      done: tr('Đã đăng cho bạn bè xem. Bạn nhận 5 xu vàng.'),
    );
    if (posted && mounted) _discard();
  }

  void _discard() => setState(() {
        _photo = null;
        _labels = const [];
        _word.clear();
        _meaning.clear();
      });

  Future<void> _withdraw(HuntPost post) async {
    final confirmed = await confirmDialog(
      context,
      title: tr('Gỡ ảnh này?'),
      message: tr(
          'Ảnh bị xóa khỏi máy chủ ngay. Ảnh của bạn bè cũng đóng lại đến khi bạn đăng ảnh khác.'),
      confirmLabel: tr('Gỡ ảnh'),
      destructive: true,
    );
    if (confirmed && mounted) await _run(() => _controller.withdraw(post));
  }

  Future<void> _report(HuntPost post) async {
    final confirmed = await confirmDialog(
      context,
      title: tr('Báo cáo ảnh này?'),
      message: tr(
          'Bạn sẽ không thấy ảnh này nữa. Nếu nhiều người báo cáo, ảnh bị ẩn với tất cả. {0} không biết ai đã báo cáo.',
          [post.name]),
      confirmLabel: tr('Báo cáo'),
      destructive: true,
    );
    if (confirmed && mounted) await _run(() => _controller.report(post));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(dailyHuntProvider(_yesterday));
    return PopupPage(
      title: tr('Săn từ mỗi ngày'),
      onRefresh: () async => ref.refresh(dailyHuntProvider(_yesterday).future),
      children: [
        Row(
          children: [
            Expanded(child: _dayButton(tr('Hôm nay'), false)),
            const SizedBox(width: 10),
            Expanded(child: _dayButton(tr('Hôm qua'), true)),
          ],
        ),
        const SizedBox(height: 14),
        ...state.when(
          skipLoadingOnRefresh: true,
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(60),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (error, _) => [
            InkMessage(
              icon: Icons.cloud_off_rounded,
              title: serverErrorMessage(error),
              action: StickerButton(
                label: tr('Thử lại'),
                surfaceColor: AppColors.yellow,
                minHeight: 48,
                fontSize: 15,
                onPressed: () => ref.invalidate(dailyHuntProvider(_yesterday)),
              ),
            ),
          ],
          data: _day,
        ),
      ],
    );
  }

  Widget _dayButton(String label, bool yesterday) => StickerButton(
        key: Key(yesterday ? 'hunt-yesterday' : 'hunt-today'),
        label: label,
        surfaceColor:
            _yesterday == yesterday ? AppColors.yellow : AppColors.softWhite,
        minHeight: 44,
        fontSize: 15,
        expand: true,
        onPressed: () => setState(() => _yesterday = yesterday),
      );

  List<Widget> _day(HuntDay day) {
    final mine = day.mine;
    final photo = _photo;
    return [
      InkCard(
        color: AppColors.mint,
        child: Column(
          children: [
            Text(
              day.isToday ? tr('Hôm nay hãy chụp') : tr('Hôm qua cả nhà chụp'),
              style: _bodyStyle,
            ),
            const SizedBox(height: 4),
            Text(
              Localizations.localeOf(context).languageCode == 'en'
                  ? day.promptEn
                  : day.prompt,
              key: const Key('hunt-prompt'),
              textAlign: TextAlign.center,
              style: _titleStyle.copyWith(fontSize: 26, height: 1.2),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (mine != null)
        _postCard(mine, isMine: true)
      else if (!day.isToday)
        InkMessage(
          icon: Icons.lock_rounded,
          title: tr('Hôm qua bạn chưa đăng nên không xem được ảnh bạn bè.'),
        )
      else if (photo != null)
        _draft(photo)
      else
        _choose(),
      const SizedBox(height: 18),
      if (mine == null && day.isToday)
        _locked(day.friendsPosted)
      else if (mine != null) ...[
        Text(
          day.posts.isEmpty
              ? tr('Chưa có bạn nào đăng. Rủ bạn bè săn cùng nhé!')
              : tr('Bạn bè săn được gì?'),
          textAlign: TextAlign.center,
          style: _titleStyle,
        ),
        const SizedBox(height: 12),
        for (final post in day.posts) ...[
          _postCard(post),
          const SizedBox(height: 14),
        ],
      ],
    ];
  }

  Widget _choose() => InkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StickerButton(
              key: const Key('hunt-camera'),
              label: tr('Chụp ảnh'),
              icon: const Icon(Icons.photo_camera_rounded, size: 22),
              surfaceColor: AppColors.duoGreen,
              minHeight: 54,
              fontSize: 17,
              expand: true,
              onPressed: _busy ? null : _takePhoto,
            ),
            const SizedBox(height: 10),
            StickerButton(
              key: const Key('hunt-album'),
              label: tr('Chọn từ album'),
              icon: const Icon(Icons.photo_library_rounded, size: 20),
              minHeight: 50,
              fontSize: 15,
              expand: true,
              onPressed: _busy ? null : _chooseFromAlbum,
            ),
          ],
        ),
      );

  Widget _draft(Uint8List photo) => InkCard(
        key: const Key('hunt-draft'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _frame(Image.memory(photo, fit: BoxFit.contain)),
            if (_labels.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final label in _labels)
                    StickerButton(
                      label: label.word,
                      surfaceColor: label.word == _word.text
                          ? AppColors.yellow
                          : AppColors.softWhite,
                      minHeight: 40,
                      fontSize: 13,
                      onPressed: () => setState(() {
                        _word.text = label.word;
                        _meaning.text = label.meaning;
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              key: const Key('hunt-word'),
              controller: _word,
              maxLength: 40,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('Từ cho ảnh này'),
                hintText: 'red cup',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('hunt-meaning'),
              controller: _meaning,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: tr('Nghĩa (không bắt buộc)'),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr('Chỉ bạn bè đã đăng ảnh hôm nay mới xem được, trong 2 ngày. Nhớ đừng để lộ mặt người khác hay địa chỉ nhé.'),
              style: _bodyStyle.copyWith(
                fontSize: 13,
                color: AppColors.mutedInk,
              ),
            ),
            const SizedBox(height: 12),
            StickerButton(
              key: const Key('hunt-post'),
              label: _busy ? tr('Đang đăng...') : tr('Đăng cho bạn bè'),
              surfaceColor: AppColors.duoGreen,
              minHeight: 52,
              fontSize: 16,
              expand: true,
              onPressed: _busy || _word.text.trim().isEmpty ? null : _post,
            ),
            const SizedBox(height: 10),
            StickerButton(
              key: const Key('hunt-discard'),
              label: tr('Chọn ảnh khác'),
              minHeight: 46,
              fontSize: 14,
              expand: true,
              onPressed: _busy ? null : _discard,
            ),
          ],
        ),
      );

  Widget _locked(int friendsPosted) => InkMessage(
        icon: Icons.lock_rounded,
        title: friendsPosted == 0
            ? tr('Chưa bạn nào đăng. Bạn mở hàng nhé!')
            : tr('{0} bạn đã đăng. Đăng ảnh của bạn để mở khóa!',
                [friendsPosted]),
      );

  Widget _frame(Widget picture) => Container(
        height: 300,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.paleGold,
          borderRadius: BorderRadius.circular(18),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink, width: 2.2),
        ),
        child: picture,
      );

  Widget _postCard(HuntPost post, {bool isMine = false}) => InkCard(
        key: Key('hunt-post-${post.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppUserAvatar(avatarUrl: post.avatarUrl, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isMine ? tr('Ảnh của bạn') : post.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _titleStyle.copyWith(fontSize: 16),
                  ),
                ),
                IconButton(
                  key: Key('hunt-${isMine ? 'withdraw' : 'report'}-${post.id}'),
                  tooltip: isMine ? tr('Gỡ ảnh') : tr('Báo cáo'),
                  onPressed: _busy
                      ? null
                      : () => isMine ? _withdraw(post) : _report(post),
                  icon: Icon(
                    isMine ? Icons.delete_outline_rounded : Icons.flag_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _frame(_HuntPhoto(post: post)),
            const SizedBox(height: 10),
            Text(
              post.word,
              textAlign: TextAlign.center,
              style: _titleStyle.copyWith(fontSize: 22),
            ),
            if (post.meaning case final meaning?)
              Text(meaning, textAlign: TextAlign.center, style: _bodyStyle),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final sticker in HuntSticker.values)
                  if (!isMine || post.reactions.containsKey(sticker))
                    _sticker(post, sticker, enabled: !isMine),
              ],
            ),
          ],
        ),
      );

  Widget _sticker(HuntPost post, HuntSticker sticker, {required bool enabled}) {
    final total = post.reactions[sticker] ?? 0;
    final chosen = post.myReaction == sticker;
    return Semantics(
      button: enabled,
      selected: chosen,
      label: tr(sticker.label),
      child: InkWell(
        key: Key('hunt-sticker-${post.id}-${sticker.name}'),
        borderRadius: BorderRadius.circular(999),
        onTap: enabled && !_busy
            ? () => _run(() => _controller.react(post, sticker))
            : null,
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: chosen ? AppColors.yellow : AppColors.softWhite,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.ink, width: chosen ? 2.6 : 1.6),
          ),
          child: Text(
            total == 0 ? sticker.emoji : '${sticker.emoji} $total',
            textAlign: TextAlign.center,
            style: _titleStyle.copyWith(fontSize: 18),
          ),
        ),
      ),
    );
  }
}

class _HuntPhoto extends ConsumerWidget {
  const _HuntPhoto({required this.post});

  final HuntPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(huntPhotoProvider(post.objectPath)).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
              child: StickerButton(
                label: tr('Tải lại ảnh'),
                minHeight: 44,
                fontSize: 14,
                onPressed: () =>
                    ref.invalidate(huntPhotoProvider(post.objectPath)),
              ),
            ),
            data: (bytes) => Image.memory(
              bytes,
              fit: BoxFit.contain,
              semanticLabel: post.word,
              gaplessPlayback: true,
            ),
          );
}
