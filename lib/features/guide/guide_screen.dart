import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../shared/widgets/app_back_button.dart';
import '../../shared/widgets/graph_paper_background.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import '../pet_shop/presentation/widgets/shop_shelves.dart' show ShopChips;
import 'guide_pages.dart';

/// What every part of the app does, one page for each page of the menu.
class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key, this.initialPage = GuidePage.home});

  final GuidePage initialPage;

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  late GuidePage _page = widget.initialPage;

  void _open(GuidePage page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    final next = GuidePage.values.elementAtOrNull(_page.index + 1);
    return GraphPaperScaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 16, 8),
                  child: Row(
                    children: [
                      const AppBackButton(key: Key('guide-back')),
                      Expanded(
                        child: Text(
                          tr('Hướng dẫn'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: ShopChips<GuidePage>(
                    options: {
                      for (final page in GuidePage.values) page: page.label,
                    },
                    value: _page,
                    onChanged: _open,
                    keyOf: (page) => Key('guide-tab-${page.name}'),
                  ),
                ),
                Expanded(
                  child: ListView(
                    // Every page starts at its top.
                    key: ValueKey(_page),
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                    children: [
                      Text(
                        _page.summary,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          height: 1.35,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (final item in _page.items) ...[
                        _GuideRow(item),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 4),
                      if (next != null)
                        StickerButton(
                          key: const Key('guide-next'),
                          label: tr('Tiếp theo: {0}', [next.label]),
                          surfaceColor: AppColors.duoGreen,
                          minHeight: 52,
                          fontSize: 16,
                          expand: true,
                          onPressed: () => _open(next),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideRow extends StatelessWidget {
  const _GuideRow(this.item);

  final GuideItem item;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                child: Icon(item.icon, size: 24, color: AppColors.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.text,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
