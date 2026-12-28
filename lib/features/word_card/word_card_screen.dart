import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/share/share_picture.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/popup_page.dart';
import '../../shared/widgets/sticker_button.dart';
import '../chat/presentation/operational_chat_album_image_picker.dart';
import '../library/application/object_area.dart';
import '../library/domain/entities/photo_note_snapshot.dart';
import '../library/presentation/providers/library_provider.dart';
import '../pet_shop/presentation/providers/shop_provider.dart';
import '../pet_shop/presentation/widgets/pet_stage.dart';
import 'word_card.dart';

/// A saved photo, decoded and ready to be drawn on a card.
typedef CardPhoto = ({ui.Image image, List<CardWord> words});

/// The words of a photo with the owner's own corrections applied.
List<CardWord> cardWords(PhotoNoteSnapshot snapshot) => [
      for (final detection in snapshot.detections)
        () {
          final annotation =
              (snapshot.annotationsByDetectionId[detection.id] ?? const [])
                  .where((item) => item.deletedAt == null)
                  .lastOrNull;
          return CardWord(
            word: annotation?.correctedWord ?? detection.wordRaw,
            phonetic: annotation?.correctedPhonetic ?? detection.phonetic,
            meaning: annotation?.correctedMeaningVi ?? detection.meaningVi,
            box: snapshot.objectArea(detection)?.box,
          );
        }(),
    ];

/// Null when the photo is gone or its picture is not on this device.
final cardPhotoProvider = FutureProvider.autoDispose
    .family<CardPhoto?, String>((ref, photoNoteId) async {
  final snapshot =
      await ref.watch(libraryPhotoNoteSnapshotProvider(photoNoteId).future);
  if (snapshot == null || snapshot.detections.isEmpty) return null;
  final bytes = await ref.watch(
    libraryMediaBytesProvider(snapshot.mediaAsset.displayRelativePath).future,
  );
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  ref.onDispose(frame.image.dispose);
  return (image: frame.image, words: cardWords(snapshot));
});

/// Turns a saved photo into a sticker card. Nothing is uploaded: the picture
/// leaves the device only when the owner presses share.
class WordCardScreen extends ConsumerStatefulWidget {
  const WordCardScreen({super.key, this.photoNoteId, this.word});

  final String? photoNoteId;

  /// The word to start with, when the page is opened from that word.
  final String? word;

  @override
  ConsumerState<WordCardScreen> createState() => _WordCardScreenState();
}

class _WordCardScreenState extends ConsumerState<WordCardScreen> {
  final _picture = GlobalKey();
  late String? _photoNoteId = widget.photoNoteId;
  late String? _word = widget.word;
  int _look = 0;
  bool _closeUp = true;

  Future<void> _pick() async {
    final selection = await showChatAlbumImagePicker(context);
    if (selection == null || !mounted) return;
    setState(() {
      _photoNoteId = selection.photoNoteId;
      _word = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final photoNoteId = _photoNoteId;
    final photo =
        photoNoteId == null ? null : ref.watch(cardPhotoProvider(photoNoteId));
    return PopupPage(
      title: tr('Thẻ ảnh'),
      children: [
        if (photo == null)
          _choosePhoto()
        else
          ...photo.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(60),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (_, __) => [_unavailable()],
            data: (value) => value == null ? [_unavailable()] : _editor(value),
          ),
      ],
    );
  }

  Widget _pickButton(String label, {bool primary = true}) => StickerButton(
        key: const Key('word-card-pick'),
        label: label,
        icon: const Icon(Icons.photo_library_rounded, size: 20),
        surfaceColor: primary ? AppColors.duoGreen : AppColors.softWhite,
        minHeight: 50,
        fontSize: 15,
        expand: true,
        onPressed: _pick,
      );

  Widget _choosePhoto() => InkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 170,
              child: PetStage(
                loadout: ref.watch(petLoadoutProvider),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr('Biến ảnh bạn chụp thành thẻ dán xinh: có từ, phiên âm, nghĩa và thú cưng của bạn đứng cạnh.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _pickButton(tr('Chọn ảnh trong album')),
            const SizedBox(height: 12),
            StickerButton(
              key: const Key('word-card-scan'),
              label: tr('Chụp ảnh mới'),
              icon: const Icon(Icons.photo_camera_rounded, size: 20),
              surfaceColor: AppColors.yellow,
              minHeight: 50,
              fontSize: 15,
              expand: true,
              onPressed: () => context.go('/scan'),
            ),
          ],
        ),
      );

  Widget _unavailable() => Column(
        children: [
          InkMessage(
            icon: Icons.image_not_supported_rounded,
            title: tr('Ảnh này chưa mở được hoặc chưa có từ nào.'),
          ),
          _pickButton(tr('Chọn ảnh khác')),
        ],
      );

  List<Widget> _editor(CardPhoto photo) {
    final word = photo.words.firstWhere(
      (item) => item.word == _word,
      orElse: () => photo.words.first,
    );
    return [
      Center(
        child: SizedBox(
          width: 320,
          child: InkCard(
            radius: 22,
            padding: EdgeInsets.zero,
            clip: true,
            elevation: 5,
            child: SharePicture(
              boundary: _picture,
              child: WordCard(
                key: const Key('word-card'),
                photo: photo.image,
                word: word,
                loadout: ref.watch(petLoadoutProvider),
                look: _look,
                closeUp: _closeUp,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      ShareButtons(
        boundary: _picture,
        fileName: 'deery-the-tu-vung.png',
        text:
            word.meaning == null ? word.word : '${word.word}: ${word.meaning}',
      ),
      const SizedBox(height: 6),
      Text(
        tr('Ảnh chỉ rời máy khi bạn bấm chia sẻ.'),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.mutedInk,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 16),
      InkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (photo.words.length > 1) ...[
              _heading(tr('Chọn từ')),
              Wrap(
                spacing: 8,
                runSpacing: 10,
                children: [
                  for (final (index, item) in photo.words.indexed)
                    StickerButton(
                      key: Key('word-card-word-$index'),
                      label: item.word,
                      surfaceColor:
                          item == word ? AppColors.yellow : AppColors.softWhite,
                      minHeight: 44,
                      fontSize: 14,
                      onPressed: () => setState(() => _word = item.word),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            _heading(tr('Màu thẻ')),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var look = 0; look < wordCardLooks.length; look++)
                  Semantics(
                    button: true,
                    selected: look == _look,
                    label: tr('Màu {0}', [look + 1]),
                    child: InkWell(
                      key: Key('word-card-look-$look'),
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _look = look),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: wordCardLooks[look].page,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.ink,
                            width: look == _look ? 4 : 1.8,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (word.box != null) ...[
              const SizedBox(height: 16),
              StickerButton(
                key: const Key('word-card-close-up'),
                label: _closeUp ? tr('Hiện cả ảnh') : tr('Cắt sát món đồ'),
                icon: const Icon(Icons.crop_rounded, size: 20),
                minHeight: 46,
                fontSize: 14,
                expand: true,
                onPressed: () => setState(() => _closeUp = !_closeUp),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      _pickButton(tr('Chọn ảnh khác'), primary: false),
    ];
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
}
