import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/deery_pictures.dart';

/// The app name and the Deery picture above or beside the sign-in form.
class AuthHeroCard extends StatelessWidget {
  const AuthHeroCard({
    super.key,
    this.showText = true,
    this.pictureHeight = 210,
  });

  final bool showText;
  final double pictureHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('auth-hero-box'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ink, width: 2.8),
        boxShadow: const [
          BoxShadow(color: AppColors.ink, offset: Offset(4, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showText) ...[
              const SizedBox(height: 18),
              const Text(
                'Deery Vocab',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  tr('Học tiếng cùng Deery, đi khắp thế giới'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mutedInk,
                    fontFamily: 'Nunito',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const ColoredBox(
                color: AppColors.ink,
                child: SizedBox(width: double.infinity, height: 2.8),
              ),
            ],
            SizedBox(
              key: const Key('auth-hero-picture'),
              width: double.infinity,
              height: pictureHeight,
              child: const DeeryWorldPicture(),
            ),
          ],
        ),
      ),
    );
  }
}
