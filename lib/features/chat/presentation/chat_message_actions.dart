import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/services/gemini_vision_service.dart';
import '../../ai_scan/data/datasources/scan_result_local_datasource.dart';
import '../../ai_scan/data/services/scan_image_picker.dart';
import '../../ai_scan/data/services/scan_image_storage.dart';
import '../../ai_scan/presentation/providers/scan_provider.dart';
import '../../safety/chat_safety.dart';
import '../../library/presentation/providers/library_provider.dart';
import '../domain/operational_chat.dart';
import 'operational_chat_album_image_message.dart';
import 'operational_chat_provider.dart';

enum _Action { save, pin, unpin, report, block }

bool canSaveChatPhoto(ChatOwner owner, OperationalChatMessage message) =>
    message.senderId != owner.userId &&
    message.sendStatus == ChatSendStatus.sent &&
    message.albumImage?.available == true;

Future<void> _saveReceivedPhoto(WidgetRef ref, ChatOwner owner,
    OperationalChatMessage message, String? albumId) async {
  if (!canSaveChatPhoto(owner, message) ||
      ref.read(operationalChatOwnerProvider) != owner) {
    throw StateError('Photo unavailable');
  }
  final image = message.albumImage!;
  final storage = ref.read(scanImageStorageProvider);
  final store = ref.read(scanResultStoreProvider);
  final compressor = ref.read(scanImageCompressorProvider);
  final started = DateTime.now().toUtc();
  // Download through Chat's access check even if an old preview is in memory.
  final runtime = ref.read(operationalChatCoordinatorProvider).asData?.value;
  if (runtime == null || runtime.store.owner != owner) {
    throw StateError('Chat unavailable');
  }
  final original = await runtime.downloadAlbumImage(image);
  if (original.lengthInBytes != image.byteSize) {
    throw const FormatException('Incomplete image');
  }
  final bytes = image.mimeType == 'image/jpeg' || isWebpImage(original)
      ? original
      : await compressor.compress(original);
  if (!ref.context.mounted || ref.read(operationalChatOwnerProvider) != owner) {
    throw StateError('Chat account changed');
  }
  final path = await storage.saveImage(bytes);
  try {
    if (!ref.context.mounted ||
        ref.read(operationalChatOwnerProvider) != owner) {
      throw StateError('Chat account changed');
    }
    await store.save(ScanSaveRequest(
      localPath: path,
      imageBytes: bytes,
      result: GeminiVisionResult(detectedVocabulary: chatPhotoWords(image)),
      requestId: createScanRequestId(),
      captureSource: ScanImageSource.gallery,
      templateId: 'standard',
      startedAt: started,
      completedAt: DateTime.now().toUtc(),
      chatRecipientId: owner.userId,
      albumId: albumId,
    ));
  } catch (_) {
    await storage.delete(path);
    rethrow;
  }
}

Future<void> showChatMessageActions(BuildContext context, WidgetRef ref,
    ChatOwner owner, OperationalChatMessage message,
    {required bool allowPin, bool preview = false}) async {
  final key = (owner, message.conversationId);
  final state = ref.read(chatPinsProvider(key)).valueOrNull;
  final canSave = canSaveChatPhoto(owner, message);
  final canPin = allowPin &&
      state?.canPin == true &&
      (message.albumImage?.available ?? true);
  final pinned =
      state?.pins.any((pin) => pin.message.id == message.id) ?? false;
  final canReport = message.senderId != owner.userId && message.sentAt != null;
  if (!canSave && !canPin && !canReport && !preview) return;
  final action = await showModalBottomSheet<_Action>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (preview)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: message.albumImage == null
                  ? SelectableText(message.rawText)
                  : OperationalChatAlbumImageMessage(
                      owner: owner, message: message),
            ),
          if (canSave)
            ListTile(
              leading: const Icon(Icons.add_photo_alternate_outlined),
              title: Text(tr('Lưu vào album')),
              onTap: () => Navigator.pop(sheet, _Action.save),
            ),
          if (canPin)
            ListTile(
              leading: Icon(
                  pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
              title: Text(pinned ? tr('Bỏ ghim') : tr('Ghim tin nhắn')),
              onTap: () =>
                  Navigator.pop(sheet, pinned ? _Action.unpin : _Action.pin),
            ),
          if (canReport) ...[
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr('Báo cáo tin nhắn')),
              onTap: () => Navigator.pop(sheet, _Action.report),
            ),
            ListTile(
              leading: const Icon(Icons.block_rounded),
              title: Text(tr('Chặn người gửi')),
              onTap: () => Navigator.pop(sheet, _Action.block),
            ),
          ],
        ]),
      ),
    ),
  );
  if (action == null ||
      !context.mounted ||
      ref.read(operationalChatOwnerProvider) != owner) {
    return;
  }
  if (action == _Action.report) {
    await reportChat(context, ref.read(chatSafetyProvider),
        messageId: message.id);
    return;
  }
  if (action == _Action.block) {
    await blockUser(context, ref.read(chatSafetyProvider), message.senderId);
    return;
  }
  String notice;
  try {
    if (action == _Action.save) {
      final albums = await ref.read(albumRepositoryProvider.future);
      if (!context.mounted || ref.read(operationalChatOwnerProvider) != owner) {
        return;
      }
      final choices = await albums.watchAlbums(userId: owner.userId).first;
      if (!context.mounted || ref.read(operationalChatOwnerProvider) != owner) {
        return;
      }
      String? albumId;
      if (choices.isNotEmpty) {
        final chosen = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder: (sheet) => ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr('Tất cả ảnh')),
                onTap: () => Navigator.pop(sheet, ''),
              ),
              for (final album in choices)
                ListTile(
                  leading: Text(album.icon),
                  title: Text(album.name),
                  onTap: () => Navigator.pop(sheet, album.id),
                ),
            ],
          ),
        );
        if (chosen == null || !context.mounted) return;
        albumId = chosen.isEmpty ? null : chosen;
      }
      await _saveReceivedPhoto(ref, owner, message, albumId);
      notice = tr('Đã lưu vào album');
    } else {
      final runtime =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (runtime == null || runtime.store.owner != owner) {
        throw StateError('Chat unavailable');
      }
      await runtime.remote
          .setPin(message.conversationId, message.id, action == _Action.pin);
      if (!context.mounted) return;
      ref.invalidate(chatPinsProvider(key));
      return;
    }
  } catch (_) {
    notice = action == _Action.save
        ? tr('Không lưu được ảnh. Thử lại nhé.')
        : tr('Không cập nhật được ghim. Thử lại nhé.');
  }
  if (context.mounted && ref.read(operationalChatOwnerProvider) == owner) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(notice)));
  }
}
