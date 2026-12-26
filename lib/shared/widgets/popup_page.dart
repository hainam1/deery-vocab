import 'package:flutter/material.dart';

import '../../shared/widgets/app_back_button.dart';
import '../../core/constants/app_colors.dart';
import 'graph_paper_background.dart';

/// The frame of a page that opens in a popup box on wide screens and fills a
/// phone: a close button, a title and one scrolling column.
class PopupPage extends StatelessWidget {
  const PopupPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.onRefresh,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final RefreshCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
    final refresh = onRefresh;
    return GraphPaperScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 16, 8),
              child: Row(
                children: [
                  AppBackButton(key: const Key('popup-page-back')),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
            Expanded(
              child: refresh == null
                  ? list
                  : RefreshIndicator(onRefresh: refresh, child: list),
            ),
          ],
        ),
      ),
    );
  }
}
