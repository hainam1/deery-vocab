import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';

/// Photos to try the scan with. Sources: assets/images/sample_photos_LICENSE.txt
enum SamplePhoto {
  desk('Bàn học'),
  kitchen('Nhà bếp'),
  bedroom('Phòng ngủ');

  const SamplePhoto(this.label);
  final String label;

  String get asset => 'assets/images/sample_$name.jpg';
}

/// For somebody with nothing to photograph, or without a camera.
class SamplePhotoChoice extends StatelessWidget {
  const SamplePhotoChoice({super.key, required this.onChosen});

  /// Null while a scan is running.
  final ValueChanged<SamplePhoto>? onChosen;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Chưa có gì để chụp? Thử với ảnh mẫu:'),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final photo in SamplePhoto.values) ...[
                  if (photo.index > 0) const SizedBox(width: 10),
                  Expanded(child: _photo(photo)),
                ],
              ],
            ),
          ],
        ),
      );

  Widget _photo(SamplePhoto photo) {
    final onChosen = this.onChosen;
    return Semantics(
      button: true,
      child: InkWell(
        key: Key('sample-photo-${photo.name}'),
        borderRadius: BorderRadius.circular(10),
        onTap: onChosen == null ? null : () => onChosen(photo),
        child: Column(
          children: [
            Container(
              height: 76,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.ink, width: 2.2),
              ),
              child: Image.asset(
                photo.asset,
                fit: BoxFit.cover,
                cacheWidth: 400,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr(photo.label),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
