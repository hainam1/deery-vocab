import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';

/// Takes the colour out of something that is shown but not open yet.
class ComingSoonShade extends StatelessWidget {
  const ComingSoonShade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: .78,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            .2126, .7152, .0722, 0, 0, //
            .2126, .7152, .0722, 0, 0, //
            .2126, .7152, .0722, 0, 0, //
            0, 0, 0, 1, 0, //
          ]),
          child: child,
        ),
      );
}

class ComingSoonTag extends StatelessWidget {
  const ComingSoonTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.yellow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 1.6),
        ),
        child: Text(
          tr('Sắp ra mắt'),
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
      );
}
