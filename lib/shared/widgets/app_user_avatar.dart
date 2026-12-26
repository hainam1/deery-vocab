import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../features/pet_shop/presentation/art/pet_avatar.dart';
import '../motion/still_picture.dart';

/// The picture of a person: the pet they chose, the photo of their Google or
/// Facebook account, or the capybara of the app when there is neither.
class AppUserAvatar extends StatelessWidget {
  const AppUserAvatar({
    super.key,
    required this.avatarUrl,
    required this.size,
    this.backgroundColor = AppColors.paleGold,
    this.borderColor = AppColors.ink,
    this.borderWidth = 2,
    this.borderRadius,
  });

  final String? avatarUrl;
  final double size;
  final Color backgroundColor;
  final Color borderColor;
  final double borderWidth;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final petId = petIdOfAvatar(avatarUrl);
    final url = _validAvatarUrl(avatarUrl);
    final radius = borderRadius ?? BorderRadius.circular(size / 2);
    const defaultAvatar = StillPicture(
      subject: 'pet_capy',
      child: CustomPaint(
        key: Key('default-user-avatar'),
        painter: PetAvatarPainter('pet_capy'),
        size: Size.infinite,
      ),
    );

    return Semantics(
      image: true,
      label: url == null && petId == null
          ? tr('Chưa có ảnh đại diện')
          : tr('Ảnh đại diện người dùng'),
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: radius,
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: borderWidth == 0
              ? null
              : Border.all(color: borderColor, width: borderWidth),
        ),
        child: petId != null
            ? StillPicture(
                subject: petId,
                child: CustomPaint(
                  painter: PetAvatarPainter(petId),
                  size: Size.infinite,
                ),
              )
            : url == null
                ? defaultAvatar
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => defaultAvatar,
                  ),
      ),
    );
  }
}

String? _validAvatarUrl(String? value) {
  final normalized = value?.trim() ?? '';
  if (normalized.isEmpty) return null;
  final uri = Uri.tryParse(normalized);
  if (uri == null ||
      !uri.hasAuthority ||
      !{'http', 'https'}.contains(uri.scheme)) {
    return null;
  }
  return uri.toString();
}
