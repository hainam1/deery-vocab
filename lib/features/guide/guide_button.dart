import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/tr.dart';
import '../../shared/widgets/sticker_button.dart';
import 'guide_pages.dart';

/// The question mark in the top bar of a page. Opens the guide at that page.
class GuideButton extends StatelessWidget {
  const GuideButton(this.page, {super.key});

  final GuidePage page;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr('Hướng dẫn'),
        excludeFromSemantics: true,
        child: SizedBox.square(
          dimension: 48,
          child: StickerButton(
            key: const Key('open-guide'),
            onPressed: () => context.push('/guide?page=${page.name}'),
            semanticLabel: tr('Hướng dẫn'),
            icon: const Icon(Icons.question_mark_rounded, size: 24),
            radius: 14,
            padding: EdgeInsets.zero,
            expand: true,
          ),
        ),
      );
}
